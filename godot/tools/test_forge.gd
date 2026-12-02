extends SceneTree
## Phase 2 — Économie du forgeron étendu : transactions ATOMIQUES, bornes, gating par palier,
## effets de combat (maîtrise/rune), recettes. ⚠️ Appelle save_meta() : le meta.cfg réel est
## sauvegardé/restauré par le script shell qui lance ce test.
var _fails := 0
var gd

func _initialize() -> void:
	await process_frame
	print("=== TEST forgeron étendu ===")
	gd = get_root().get_node_or_null("GameData")
	if gd == null:
		_fail("GameData introuvable"); _done(); return
	# État de test connu.
	gd.meta_gold = 1000; gd.meta_shards = 20; gd.forge_tier = 0; gd.forge_extra_relics = 0
	for wt in gd.WEAPON_IDS:
		gd.weapon_mastery[wt] = 0; gd.weapon_rune[wt] = ""
	gd.meta_stats["bosses_beaten"] = 0

	# 1. Maîtrise : achat atomique + montée de niveau.
	var g0: int = gd.meta_gold; var s0: int = gd.meta_shards
	var c = gd.weapon_mastery_cost(0)
	_check("maîtrise achetable au tier 0", gd.can_master_weapon(0))
	_check("buy_weapon_mastery réussit", gd.buy_weapon_mastery(0))
	_check("niveau arme 0 == 1", gd.weapon_mastery_level(0) == 1)
	_check("or déduit atomiquement", gd.meta_gold == g0 - int(c["gold"]))
	_check("éclats déduits atomiquement", gd.meta_shards == s0 - int(c["shards"]))

	# 2. Plafond par palier (tier 0 -> cap 2).
	gd.buy_weapon_mastery(0)
	_check("niveau arme 0 == 2 (cap tier0)", gd.weapon_mastery_level(0) == 2)
	_check("maîtrise plafonnée au tier 0", not gd.can_master_weapon(0))
	var gBefore: int = gd.meta_gold
	_check("achat au plafond échoue", not gd.buy_weapon_mastery(0))
	_check("aucune déduction si échec", gd.meta_gold == gBefore)

	# 3. Insuffisant : pas de déduction (atomicité autour de l'achat échoué précis).
	gd.meta_gold = 0
	var sPre: int = gd.meta_shards
	_check("sans or : non achetable", not gd.can_master_weapon(1))
	_check("buy échoue sans or", not gd.buy_weapon_mastery(1))
	_check("éclats intacts après échec", gd.meta_shards == sPre)

	# 4. Multiplicateurs de combat (arme 0 au niveau 2).
	_check("dmg_mult arme0 niv2 ~1.16", absf(gd.weapon_dmg_mult(0) - 1.16) < 0.001)
	_check("crit_bonus arme0 niv2 == 4", gd.weapon_crit_bonus(0) == 4)
	_check("cooldown_mult arme0 niv2 ~0.90", absf(gd.weapon_cooldown_mult(0) - 0.90) < 0.001)

	# 5. Reforge : bloquée au tier 0, OK au tier 1, rune toujours différente.
	gd.meta_gold = 1000; gd.meta_shards = 20
	gd.forge_tier = 0
	_check("reforge bloquée au tier 0", not gd.can_reforge(1))
	_check("reforge_weapon retourne '' au tier 0", gd.reforge_weapon(1) == "")
	gd.forge_tier = 1
	var rc = gd.reforge_cost(1)
	var g1: int = gd.meta_gold; var s1: int = gd.meta_shards
	var r1: String = gd.reforge_weapon(1)
	_check("reforge pose une rune valide", r1 in gd.RUNE_IDS)
	_check("reforge déduit or+éclats", gd.meta_gold == g1 - int(rc["gold"]) and gd.meta_shards == s1 - int(rc["shards"]))
	var r2: String = gd.reforge_weapon(1)
	_check("reforge donne une rune différente", r2 != r1 and r2 in gd.RUNE_IDS)

	# 6. Effet de rune (power) sur le multiplicateur de dégâts.
	gd.weapon_mastery[2] = 0; gd.weapon_rune[2] = "power"
	_check("rune power : +12% dégâts", absf(gd.weapon_dmg_mult(2) - 1.12) < 0.001)
	gd.weapon_rune[2] = "keen"
	_check("rune keen : +8% crit", gd.weapon_crit_bonus(2) == 8)

	# 7. Paliers de forge : condition boss réelle + coût.
	gd.forge_tier = 0; gd.meta_gold = 1000; gd.meta_shards = 20
	gd.meta_stats["bosses_beaten"] = 0
	_check("palier bloqué sans boss", not gd.can_upgrade_forge())
	gd.meta_stats["bosses_beaten"] = 1
	_check("palier 1 dispo après 1 boss", gd.can_upgrade_forge())
	var tc = gd.forge_tier_cost(); var g2: int = gd.meta_gold; var s2: int = gd.meta_shards
	_check("upgrade_forge réussit", gd.upgrade_forge())
	_check("forge_tier == 1", gd.forge_tier == 1)
	_check("palier déduit or+éclats", gd.meta_gold == g2 - int(tc["gold"]) and gd.meta_shards == s2 - int(tc["shards"]))

	# 8. Recettes.
	gd.meta_gold = 2000; gd.meta_shards = 40
	gd.forge_tier = 1
	var ge: int = gd.meta_gold
	_check("recette exchange dispo au tier 1", gd.can_craft("exchange"))
	_check("craft exchange réussit", gd.craft_recipe("exchange"))
	_check("exchange : +260 or net (-0 or, -5 éclats, +260)", gd.meta_gold == ge + 260)
	gd.forge_tier = 2
	for wt in gd.WEAPON_IDS:
		gd.weapon_mastery[wt] = 0
	_check("temper_all réussit au tier 2", gd.craft_recipe("temper_all"))
	var all_up := true
	for wt in gd.WEAPON_IDS:
		if gd.weapon_mastery_level(wt) != 1: all_up = false
	_check("temper_all : +1 maîtrise à toutes les armes", all_up)
	gd.forge_tier = 3; gd.meta_gold = 5000; gd.meta_shards = 60; gd.forge_extra_relics = 0
	_check("relic_pact craft 1", gd.craft_recipe("relic_pact"))
	gd.craft_recipe("relic_pact")
	_check("relic_pact : extra_relics == 2 (cap)", gd.forge_extra_relics == 2)
	_check("relic_pact plafonné (3e craft échoue)", not gd.can_craft("relic_pact"))

	# 9. Éclats de boss.
	var sh: int = gd.meta_shards
	gd.award_boss_shards(false)
	_check("boss normal : +2 éclats", gd.meta_shards == sh + 2)
	gd.award_boss_shards(true)
	_check("boss sans dégât : +3 éclats", gd.meta_shards == sh + 2 + 3)
	_done()

func _check(label: String, ok: bool) -> void:
	if ok: print("  [OK]  %s" % label)
	else: _fail(label)
func _fail(label: String) -> void:
	print("  [FAIL] %s" % label); _fails += 1
func _done() -> void:
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()
