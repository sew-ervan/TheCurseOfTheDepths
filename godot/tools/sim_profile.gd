extends RefCounted
## Profils FIXES des simulations d'équilibrage. Sans eux, les outils lisaient la progression réelle de la
## machine (forge, déblocages, relique de départ tirée au hasard) : deux mesures du même code différaient.
const NAMES := ["débutant", "intermédiaire", "expert"]

static func apply(gd, level: int) -> void:
	gd.unlocks = {}                       # la relique de départ aléatoire et le critique bonus faussent tout
	gd.forge_extra_relics = 0
	gd.start_tier = 0
	gd.max_loop = [0, 3, 7][level]
	gd.forge_tier = level
	gd.clear_loadout()
	gd.run_omen = {}
	gd.meta_upgrades = {"health": 0, "damage": 0, "armor": 0, "speed": 0, "guard": 0}
	for k in gd.meta_upgrades:
		gd.meta_upgrades[k] = [0, 4, 10][level]
	for w in gd.weapon_mastery:
		gd.weapon_mastery[w] = [0, 2, 5][level]
		gd.weapon_rune[w] = "power" if level == 2 else ""
