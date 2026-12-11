extends SceneTree
## Test de PARITÉ des passifs : vérifie que la résolution d'un coup de mêlée (Player.attack)
## intègre bien tous les passifs/reliques CÔTÉ PROPRIÉTAIRE, dans les champs swing_dmg/swing_crit.
## Comme le solo (Room) et l'hôte coop (SharedWorld/CoopWorld) lisent ces MÊMES champs, prouver
## qu'ils sont corrects prouve la parité solo/coop sans avoir besoin de deux machines.
func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	var fails := 0
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	p.crit_chance = 0                 # crit déterministe (0 %) hors passifs

	# Helper : relance un coup propre (reset de la fenêtre d'attaque).
	var swing := func(cls: int, hp: int, mhp: int) -> Array:
		p.player_class = cls
		p.max_health = mhp; p.health = hp
		p._attack_t = 0.0; p.is_attacking = false; p._shadow_ready = false; p._shadow_t = 0.0
		p.damage = 20.0
		p.attack(p.global_position + Vector2(100, 0))
		return [p.swing_dmg, p.swing_crit]

	# 1) Berserker « Rage » : coup plus fort à bas PV qu'à PV pleins.
	var berserk_full = swing.call(gd.PlayerClass.BERSERKER, 100, 100)
	var berserk_low = swing.call(gd.PlayerClass.BERSERKER, 10, 100)
	var rage_ok: bool = berserk_full[0] == 20 and berserk_low[0] > berserk_full[0]
	print("[Rage] PV plein dmg=%d | PV bas dmg=%d -> %s" % [berserk_full[0], berserk_low[0], rage_ok])
	if not rage_ok: fails += 1

	# 2) Assassin « Frappe de l'ombre » (après dash) : critique garanti + GameData.SHADOW_MULT.
	p.player_class = gd.PlayerClass.ASSASSIN
	p.max_health = 70; p.health = 70; p.damage = 20.0
	p._attack_t = 0.0; p.is_attacking = false
	p._shadow_ready = true; p._shadow_t = 0.7      # fenêtre ouverte par un dash
	p.attack(p.global_position + Vector2(100, 0))
	var shadow_ok: bool = p.swing_crit and p.swing_dmg == int(20.0 * gd.SHADOW_MULT)
	print("[Ombre] crit=%s dmg=%d (attendu true / %d) -> %s" % [p.swing_crit, p.swing_dmg, int(20.0 * gd.SHADOW_MULT), shadow_ok])
	if not shadow_ok: fails += 1
	# La fenêtre est consommée : le coup suivant n'est plus garanti critique.
	p._attack_t = 0.0; p.is_attacking = false
	p.attack(p.global_position + Vector2(100, 0))
	var consumed_ok: bool = not p.swing_crit and p.swing_dmg == 20
	print("[Ombre consommée] coup suivant crit=%s dmg=%d -> %s" % [p.swing_crit, p.swing_dmg, consumed_ok])
	if not consumed_ok: fails += 1

	# 3) Reliques : une relique de dégâts augmente swing_dmg. (En coop, l'hôte lit swing_dmg
	#    synchronisé par le propriétaire -> le bug de sous-dégâts pour un joueur distant ayant
	#    ramassé une relique est corrigé.)
	p.player_class = gd.PlayerClass.KNIGHT
	p.max_health = 185; p.health = 185; p.damage = 22.0; p.relics = []
	p._attack_t = 0.0; p.is_attacking = false
	p.attack(p.global_position + Vector2(100, 0))
	var base_dmg: int = p.swing_dmg
	p.grant_relic("damage")            # +8 dégâts
	p._attack_t = 0.0; p.is_attacking = false
	p.attack(p.global_position + Vector2(100, 0))
	var relic_ok: bool = p.swing_dmg == base_dmg + 8
	print("[Relique dégâts] avant=%d après=%d (attendu +8) -> %s" % [base_dmg, p.swing_dmg, relic_ok])
	if not relic_ok: fails += 1

	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	quit()
