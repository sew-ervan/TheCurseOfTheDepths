extends RefCounted
## Contenu d'un coffre : UN SEUL tirage pour le solo (World) et les deux modes coop (CoopChests),
## afin que les chances ne puissent pas diverger d'un mode à l'autre.

const RELIC := 45      # % : relique passive
const GEAR := 27       # % : arme ou bouclier pas encore possédé (une relique si tout est possédé)
const ITEM := 18       # % : objet actif ; le reste : un peu de soin

## Sprite de coffre : le PNG contient 2 images (fermé | ouvert) ; on affiche la fermée.
static func sprite(pos: Vector2, rare: bool = false) -> Sprite2D:
	var spr := Sprite2D.new()
	# Coffre dessiné : bois (commun) ou couvercle doré (rare).
	spr.texture = load("res://assets/textures/chest_gold.png" if rare else "res://assets/textures/chest.png")
	spr.hframes = 2
	spr.frame = 0                   # 0 = fermé, 1 = ouvert
	spr.position = pos
	spr.scale = Vector2(2.6, 2.6)
	return spr

## Tire le contenu POUR ce joueur et le lui donne. Renvoie {kind, id} :
## kind = "relic" | "weapon" | "shield" | "item" | "heal".
static func give(player: Node, rare: bool) -> Dictionary:
	GameData.meta_add("chests_opened")                      # succès exploration
	player.add_gold(randi_range(10, 30))
	if rare:
		GameData.meta_add("gold_chests_opened")
		player.add_gold(randi_range(10, 20))              # coffre rare : butin un peu meilleur
	var r := randi() % 100
	if r < RELIC:
		return _relic(player)
	if r < RELIC + GEAR:
		var g := gear(player)
		return _relic(player) if g.is_empty() else g
	if r < RELIC + GEAR + ITEM:
		var it: int = [player.ActiveItem.MEDKIT, player.ActiveItem.SHIELD, player.ActiveItem.OVERDRIVE, player.ActiveItem.BLINK][randi() % 4]
		player.set_active_item(it)
		return {"kind": "item", "id": it}
	if not player.is_downed:                 # à terre (coop) : le soin ne remplace pas une réanimation
		player.heal(20)
	return {"kind": "heal", "id": 0}

static func _relic(player: Node) -> Dictionary:
	var id: String = GameData.random_relic(player.relics, player.capped_relics())
	player.grant_relic(id)
	return {"kind": "relic", "id": id}

## Pièce d'équipement PAS ENCORE possédée, tirée selon la boucle et le monde (cf. Arsenal).
## Vide si le joueur a déjà tout.
static func gear(player: Node) -> Dictionary:
	var g: Dictionary = player.ARS.pick(player.ARS.pool(player.weapons, player.shields, GameData.ngplus_tier(), GameData.current_world()))
	if g.is_empty():
		return {}
	if g.kind == "weapon":
		player.set_weapon_type(int(g.id))
	else:
		player.obtain_shield(int(g.id))
	GameData.play_sfx("sfx_powerup", -2.0)
	return {"kind": g.kind, "id": int(g.id)}

## Phrase affichée au joueur (FR/EN).
static func text(loot: Dictionary) -> String:
	var ars := preload("res://scripts/Arsenal.gd")
	match loot.kind:
		"relic":
			return GameData.L("chest_relic") + GameData.relic_name(loot.id)
		"weapon":
			return "%s (%s · %s)  —  %s" % [GameData.L("chest_weapon"), GameData.weapon_name(loot.id), GameData.rarity_name(ars.rarity(loot.id)),
				GameData.L("weapon_hint") % GameData.prompt_key("weapon_next")]
		"shield":
			return "%s%s (%s)  —  %s" % [GameData.L("chest_shield"), GameData.shield_name(loot.id), GameData.rarity_name(ars.rarity(loot.id, true)), GameData.prompt_key("block")]
		"item":
			return GameData.L("chest_item")
	return GameData.L("chest_gold_heal")
