extends RefCounted
## ARSENAL : armes et boucliers trouvables (raretés, statistiques, conditions d'apparition).
## Source unique lue par le joueur, le butin, la forge, l'inventaire et les deux rendus.

const RARITY := [
	{"fr": "Commune", "en": "Common", "col": Color(0.82, 0.82, 0.86)},
	{"fr": "Rare", "en": "Rare", "col": Color(0.4, 0.68, 1.0)},
	{"fr": "Épique", "en": "Epic", "col": Color(0.74, 0.45, 1.0)},
	{"fr": "Légendaire", "en": "Legendary", "col": Color(1.0, 0.72, 0.25)},
	{"fr": "Maudite", "en": "Cursed", "col": Color(1.0, 0.28, 0.4)},
]

## `ng` : boucle NG+ minimale ; `world` : monde minimal (0-6) quand on est PILE dans cette boucle
## (jamais dès le début) ; `melee` : frappe de mêlée (sinon tir). `reach`/`area` : portée du coup.
const WEAPONS := {
	0: {"rar": 0},
	1: {"rar": 1, "ng": 0}, 2: {"rar": 1, "ng": 0}, 3: {"rar": 1, "ng": 0}, 4: {"rar": 1, "ng": 0},
	5: {"fr": "Faucheuse d'âmes", "en": "Soul Reaper", "rar": 2, "ng": 1, "world": 1, "melee": true,
		"dmg": 1.35, "cd": 1.15, "reach": 46.0, "area": 92.0, "leech": 2,
		"dfr": "Large fauche : +35 % de dégâts, rend 2 PV par coup (4 avec l'Amulette Vampirique).",
		"den": "Wide reap: +35% damage, heals 2 HP per swing (4 with the Vampiric Amulet)."},
	6: {"fr": "Marteau du Séisme", "en": "Quake Hammer", "rar": 2, "ng": 1, "world": 3, "melee": true,
		"dmg": 1.95, "cd": 1.6, "reach": 50.0, "area": 128.0, "stagger": true,
		"dfr": "Coup lourd et lent qui ébranle tout autour. +10 % par relique d'Armure (max 3).",
		"den": "Slow, heavy blow that shakes everything around. +10% per Armor relic (max 3)."},
	7: {"fr": "Arc du Néant", "en": "Void Bow", "rar": 3, "ng": 2, "world": 1,
		"dmg": 0.85, "cd": 0.6, "col": Color(0.72, 0.4, 1.0),
		"dfr": "Trois flèches du vide qui transpercent tout.", "den": "Three void arrows that pierce everything."},
	8: {"fr": "Sceptre stellaire", "en": "Star Scepter", "rar": 3, "ng": 2, "world": 3,
		"dmg": 0.7, "cd": 0.75, "col": Color(1.0, 0.9, 0.5),
		"dfr": "Éventail d'étoiles qui ricochent. Une étoile de plus par Œil Multiple (max 3).",
		"den": "Fan of ricocheting stars. One more star per Multi-Eye (max 3)."},
	9: {"fr": "Lame de la Malédiction", "en": "Blade of the Curse", "rar": 4, "ng": 3, "world": 1, "melee": true,
		"dmg": 1.7, "cd": 1.0, "reach": 44.0, "area": 84.0, "wave": true, "col": Color(1.0, 0.25, 0.4),
		"dfr": "Chaque coup lâche une onde maudite perçante. +15 % avec le Rempart maudit.",
		"den": "Every swing looses a piercing cursed wave. +15% with the Cursed Bulwark."},
}

## `block` : part des dégâts arrêtée ; `guard` : endurance ; `arc` : demi-angle couvert (degrés) ;
## `slow` : vitesse en garde. Bonus : `armor`, `heal` (parade parfaite), `reflect` (parade parfaite).
const SHIELDS := {
	1: {"fr": "Écu du garde", "en": "Guard's Shield", "rar": 0, "ng": 0, "world": 9, "block": 0.65, "guard": 60.0, "arc": 75.0, "slow": 0.55,
		"armor": 0, "col": Color(0.25, 0.4, 0.72), "dfr": "L'écu fidèle du Guerrier.", "den": "The Warrior's trusty shield."},
	2: {"fr": "Bouclier de fer noir", "en": "Black Iron Shield", "rar": 1, "ng": 0, "world": 1, "block": 0.75, "guard": 80.0, "arc": 78.0, "slow": 0.5,
		"armor": 2, "col": Color(0.24, 0.24, 0.3), "dfr": "Lourd et solide. +2 Armure.", "den": "Heavy and sturdy. +2 Armor."},
	3: {"fr": "Égide sacrée", "en": "Holy Aegis", "rar": 2, "ng": 0, "world": 3, "block": 0.75, "guard": 85.0, "arc": 80.0, "slow": 0.6,
		"armor": 2, "heal": 6, "col": Color(0.95, 0.85, 0.55), "dfr": "Parade parfaite : rend 6 PV.", "den": "Perfect parry: heals 6 HP."},
	4: {"fr": "Pavois des Profondeurs", "en": "Pavise of the Depths", "rar": 2, "ng": 0, "world": 4, "block": 0.88, "guard": 120.0, "arc": 95.0, "slow": 0.38,
		"armor": 4, "col": Color(0.2, 0.42, 0.4), "dfr": "Un mur : très large, mais ralentit beaucoup.", "den": "A wall: very wide, but slows you a lot."},
	5: {"fr": "Miroir du Néant", "en": "Void Mirror", "rar": 3, "ng": 1, "world": 2, "block": 0.8, "guard": 100.0, "arc": 80.0, "slow": 0.6,
		"armor": 3, "reflect": true, "col": Color(0.6, 0.4, 0.95), "dfr": "Parade parfaite : renvoie l'attaque.", "den": "Perfect parry: throws the attack back."},
	6: {"fr": "Rempart maudit", "en": "Cursed Bulwark", "rar": 4, "ng": 2, "world": 2, "block": 0.9, "guard": 130.0, "arc": 90.0, "slow": 0.6,
		"armor": 6, "heal": 4, "reflect": true, "col": Color(0.6, 0.08, 0.16), "dfr": "Renvoie, soigne, encaisse. S'accorde à la Lame de la Malédiction.", "den": "Reflects, heals, endures. Bound to the Blade of the Curse."},
}

static func wpn(id: int) -> Dictionary:
	return WEAPONS.get(id, {})

static func is_melee(id: int) -> bool:
	return bool(wpn(id).get("melee", false))

static func rarity(id: int, shield := false) -> int:
	return int((SHIELDS if shield else WEAPONS).get(id, {}).get("rar", 0))

## Peut apparaître dans le butin de la boucle `ng`, monde `world` ?
static func eligible(d: Dictionary, ng: int, world: int) -> bool:
	var need := int(d.get("ng", 0))
	return ng > need or (ng == need and world >= int(d.get("world", 0)))

## Butin d'équipement possible : [{kind, id, w(poids)}], sans ce que le joueur possède déjà.
## Les pièces les plus rares pèsent moins, mais de plus en plus à chaque boucle.
static func pool(weapons: Array, shields: Array, ng: int, world: int) -> Array:
	var out := []
	for id in WEAPONS:
		if id > 0 and not id in weapons and eligible(WEAPONS[id], ng, world):
			out.append({"kind": "weapon", "id": id, "w": _weight(WEAPONS[id], ng)})
	for id in SHIELDS:
		if not id in shields and eligible(SHIELDS[id], ng, world):
			out.append({"kind": "shield", "id": id, "w": _weight(SHIELDS[id], ng) * 0.7})
	return out

static func _weight(d: Dictionary, ng: int) -> float:
	return 1.0 / (1.0 + 0.8 * int(d.get("rar", 0))) * (1.0 + 0.9 * ng * int(d.get("rar", 0)) / 4.0)

static func pick(p: Array) -> Dictionary:
	var tot := 0.0
	for e in p:
		tot += float(e.w)
	var r := randf() * tot
	for e in p:
		r -= float(e.w)
		if r <= 0.0:
			return e
	return p.back() if not p.is_empty() else {}
