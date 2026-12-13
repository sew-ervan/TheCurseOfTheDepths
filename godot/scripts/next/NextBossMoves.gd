extends RefCounted
## GESTES DE BOSS du NEXT Mode : un geste propre à CHAQUE attaque de CHAQUE boss (poses-clés).
## L'attaque jouée est annoncée par la simulation (Boss.act, hôte -> clients) ; rien ici n'agit sur
## le combat. Une pose : [instant 0..1, { canaux }]. Canaux : L/R bras (rotation), l/r coudes (flexion),
## w poignet droit (x > 0 = l'arme se couche vers l'avant ; sans lui, un bâton reste droit),
## T buste, H tête, P déplacement du corps, B bascule du corps, W envergure des ailes.
## Repères : bras x < 0 = levé devant (-1,5 horizontal, -2,9 au-dessus de la tête) ; L z < 0 et
## R z > 0 = écartés ; buste x > 0 = penché en avant, y > 0 = tourné à gauche ; P z > 0 = en avant.
## Champs : dur (s), hit (instant de l'effet), fx (effet), spin (tours sur lui-même), orbit (anneaux).
## Attaques : spread éventail visé · ring anneau/spirale · charge ruée · dash repositionnement ·
## summon invocation · sig mécanique signature (zones qui détonent ~1 s plus tard : le geste FRAPPE à
## cet instant) · sig0..sig3 échos du Créateur.

static func V(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)

static func get_move(w: int, act: String) -> Dictionary:
	match w:
		0: return _goblin(act)
		1: return _lich(act)
		2: return _demon(act)
		3: return _golem(act)
		4: return _aetherax(act)
		5: return _creator(act)
		6: return _shadow(act)
	return _reflection(act)

## ROI GOBELIN — brutal et vulgaire : lance à la volée, toupie à la massue, tambour sur le ventre.
static func _goblin(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.75, "hit": 0.34, "fx": "swing", "keys": [
			[0.18, {"R": V(-2.7, 0, 0.5), "r": -1.2, "T": V(-0.25, 0.6, 0), "L": V(-1.2, 0, -0.5)}],
			[0.36, {"R": V(-0.5, -0.5, 0), "r": -0.1, "T": V(0.45, -0.7, 0), "P": V(0, 0, 0.35)}],
			[0.6, {"R": V(0.1, -0.5, 0), "T": V(0.35, -0.5, 0), "P": V(0, 0, 0.25)}]]}
		"ring": return {"dur": 0.95, "hit": 0.3, "fx": "wave", "spin": 2.0, "keys": [
			[0.15, {"R": V(-1.4, 0, 1.3), "r": -0.05, "L": V(-0.5, 0, -1.4), "T": V(0.25), "P": V(0, 0.1, 0)}],
			[0.75, {"R": V(-1.5, 0, 1.5), "r": 0.0, "L": V(-0.5, 0, -1.5), "T": V(0.1), "P": V(0, 0.15, 0)}]]}
		"charge": return {"dur": 0.8, "hit": 0.1, "fx": "dust", "keys": [
			[0.15, {"T": V(0.75), "H": V(-0.5), "R": V(-2.3, 0, 0.5), "r": -0.8, "L": V(-0.9, 0, -0.6), "P": V(0, -0.12, 0.2)}],
			[0.75, {"T": V(0.85), "H": V(-0.6), "R": V(-2.5, 0, 0.4), "r": -0.9, "L": V(-1.0, 0, -0.6), "P": V(0, -0.1, 0.4)}]]}
		"dash": return {"dur": 0.55, "hit": 0.8, "fx": "dust", "keys": [
			[0.35, {"P": V(0, 0.9, 0), "L": V(-1.4, 0, -1.0), "R": V(-1.4, 0, 1.0), "T": V(0.2)}],
			[0.8, {"P": V(0, -0.2, 0), "T": V(0.4), "L": V(0.3, 0, -0.6), "R": V(0.3, 0, 0.6)}]]}
		"summon": return {"dur": 1.1, "hit": 0.35, "fx": "roar", "keys": [
			[0.2, {"H": V(-0.6), "T": V(-0.3), "L": V(-2.2, 0.6, 0.2), "l": -1.6}],
			[0.75, {"H": V(-0.7), "T": V(-0.35), "L": V(-2.3, 0.6, 0.2), "l": -1.7, "R": V(-2.8, 0, 0.3)}]]}
	return {"dur": 1.5, "hit": 0.66, "fx": "slam", "keys": [            # tambour sur le ventre, puis écrasement
		[0.1, {"L": V(-1.2, 0.9, 0.4), "R": V(-1.2, -0.9, -0.4), "l": -1.5, "r": -1.5}],
		[0.17, {"L": V(-0.9, 0, -0.9), "R": V(-0.9, 0, 0.9), "H": V(-0.3)}],
		[0.25, {"L": V(-1.2, 0.9, 0.4), "R": V(-1.2, -0.9, -0.4), "l": -1.5, "r": -1.5}],
		[0.32, {"L": V(-0.9, 0, -0.9), "R": V(-0.9, 0, 0.9), "H": V(-0.3)}],
		[0.54, {"L": V(-2.9, 0.2, -0.1), "R": V(-3.1, -0.1, 0.1), "T": V(-0.45), "P": V(0, 0.5, 0)}],
		[0.66, {"L": V(-0.7, 0.3, -0.1), "R": V(-0.7, 0, 0.1), "w": 0.9, "T": V(0.75), "P": V(0, -0.15, 0.4)}],
		[0.82, {"L": V(-0.6, 0.2, 0), "R": V(-0.6), "w": 0.8, "T": V(0.65), "P": V(0, -0.12, 0.3)}]]}

## ROI LICHE — cérémonieux : bâton pointé, moulinet, morts tirés du sol à deux mains.
static func _lich(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.8, "hit": 0.3, "fx": "cast", "keys": [
			[0.16, {"R": V(-0.4, 0, 0.9), "r": -1.5, "w": 1.1, "T": V(-0.1, 0.45, 0), "L": V(-0.8, 0, -0.4)}],
			[0.32, {"R": V(-1.6, -0.2, 0), "r": 0.0, "w": 2.6, "T": V(0.2, -0.4, 0), "L": V(0.5, 0, -0.6), "P": V(0, 0, 0.25)}],
			[0.65, {"R": V(-1.5, -0.1, 0), "r": 0.0, "w": 2.4, "T": V(0.15, -0.3, 0), "L": V(0.4, 0, -0.5), "P": V(0, 0, 0.15)}]]}
		"ring": return {"dur": 1.0, "hit": 0.3, "fx": "cast", "spin": 1.0, "keys": [
			[0.25, {"R": V(-3.0, 0, 0.2), "r": -0.1, "L": V(-0.9, 0, -1.3), "H": V(-0.35), "P": V(0, 0.4, 0)}],
			[0.75, {"R": V(-3.0, 0, 0.3), "r": -0.1, "L": V(-0.9, 0, -1.4), "H": V(-0.35), "P": V(0, 0.5, 0)}]]}
		"charge", "dash": return {"dur": 0.6, "hit": 0.1, "fx": "cast", "keys": [
			[0.4, {"B": V(0.75), "L": V(0.9, 0, -0.4), "R": V(0.9, 0, 0.4), "w": 0.0, "H": V(-0.5), "P": V(0, 0.2, 0.3)}]]}
		"summon": return _raise(1.2)
	return {"dur": 1.45, "hit": 0.68, "fx": "cast", "keys": [           # champs nécrotiques : les mains montent, puis écrasent
		[0.2, {"L": V(-0.6, 0, -0.5), "R": V(-0.6, 0, 0.5), "T": V(0.5), "P": V(0, -0.2, 0)}],
		[0.52, {"L": V(-2.7, 0, -0.5), "R": V(-2.7, 0, 0.5), "T": V(-0.3), "H": V(-0.4), "P": V(0, 0.6, 0)}],
		[0.68, {"L": V(-0.9, 0.3, 0), "R": V(-0.9, -0.3, 0), "l": -0.1, "r": -0.1, "w": 1.1, "T": V(0.6), "H": V(0.3), "P": V(0, -0.1, 0.2)}],
		[0.85, {"L": V(-0.8, 0.2, 0), "R": V(-0.8, -0.2, 0), "w": 0.9, "T": V(0.5), "P": V(0, -0.05, 0.1)}]]}

## Invocation : deux mains qui tirent quelque chose hors du sol.
static func _raise(dur: float, w := 0.0) -> Dictionary:
	var m := {"dur": dur, "hit": 0.45, "fx": "cast", "keys": [
		[0.2, {"L": V(-0.5, 0, -0.3), "R": V(-0.5, 0, 0.3), "l": -0.9, "r": -0.9, "T": V(0.6), "H": V(0.3), "P": V(0, -0.15, 0)}],
		[0.55, {"L": V(-1.9, 0, -0.9), "R": V(-1.9, 0, 0.9), "l": -0.9, "r": -0.9, "T": V(-0.25), "H": V(-0.5), "P": V(0, 0.3, 0)}],
		[0.8, {"L": V(-2.0, 0, -1.0), "R": V(-2.0, 0, 1.0), "T": V(-0.25), "H": V(-0.5), "P": V(0, 0.3, 0)}]]}
	if w != 0.0:            # arme longue : dressée au lieu de basculer dans le dos
		m["keys"][1][1]["w"] = w
		m["keys"][2][1]["w"] = w
	return m

## REINE DÉMONIAQUE — féline et aérienne : estoc du trident, pirouette ailes ouvertes, piqué.
static func _demon(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.75, "hit": 0.34, "fx": "swing", "keys": [
			[0.2, {"R": V(0.7, 0, 0.3), "r": -1.7, "w": 0.9, "T": V(0, -0.9, 0), "L": V(-1.4, 0.2, 0), "W": -0.3}],
			[0.36, {"R": V(-1.55, 0, 0), "r": 0.0, "w": 1.3, "T": V(0.3, 0.6, 0), "L": V(0.7, 0, -0.6), "P": V(0, 0, 0.7), "W": 0.6}],
			[0.6, {"R": V(-1.5, 0, 0), "r": 0.0, "w": 1.2, "T": V(0.25, 0.5, 0), "L": V(0.6, 0, -0.5), "P": V(0, 0, 0.5), "W": 0.4}]]}
		"ring": return {"dur": 1.0, "hit": 0.28, "fx": "wave", "spin": 1.5, "keys": [
			[0.25, {"R": V(-1.5, 0, 1.2), "L": V(-1.5, 0, -1.2), "r": 0.0, "l": 0.0, "P": V(0, 0.7, 0), "H": V(-0.3), "W": 0.8}],
			[0.75, {"R": V(-1.5, 0, 1.4), "L": V(-1.5, 0, -1.4), "r": 0.0, "l": 0.0, "P": V(0, 0.8, 0), "H": V(-0.3), "W": 0.8}]]}
		"charge": return {"dur": 0.85, "hit": 0.15, "fx": "dust", "keys": [
			[0.15, {"B": V(0.9), "R": V(-2.4, 0, 0), "r": 0.0, "w": 1.55, "L": V(0.8, 0, -0.4), "H": V(-0.7), "W": -0.7, "P": V(0, 0.4, 0.3)}],
			[0.75, {"B": V(1.0), "R": V(-2.5, 0, 0), "r": 0.0, "w": 1.55, "L": V(0.9, 0, -0.4), "H": V(-0.8), "W": -0.8, "P": V(0, 0.2, 0.5)}]]}
		"dash": return {"dur": 0.6, "hit": 0.75, "fx": "dust", "spin": 1.0, "keys": [
			[0.4, {"P": V(0, 1.1, 0), "W": 0.9, "L": V(-0.4, 0, -1.3), "R": V(-0.4, 0, 1.3)}]]}
		"summon": return _raise(1.1, 1.5)
	return {"dur": 1.5, "hit": 0.68, "fx": "slam", "keys": [             # sceau infernal : s'élève, trident planté
		[0.3, {"P": V(0, 1.2, 0), "W": 0.9, "R": V(-2.8, 0, 0.2), "w": 1.9, "L": V(-1.2, 0, -1.2), "H": V(-0.4), "T": V(-0.3)}],
		[0.55, {"P": V(0, 1.5, 0), "W": 1.0, "R": V(-3.0, 0, 0.1), "w": 2.2, "L": V(-2.6, 0, -0.3), "H": V(-0.5), "T": V(-0.4)}],
		[0.68, {"P": V(0, -0.15, 0.2), "W": -0.4, "R": V(-0.9, 0, 0), "w": 1.4, "L": V(-0.9, 0.3, 0), "T": V(0.8), "H": V(-0.3)}],
		[0.85, {"P": V(0, -0.15, 0.2), "W": 0.2, "R": V(-0.85, 0, 0), "w": 1.3, "L": V(-0.8, 0.2, 0), "T": V(0.65), "H": V(-0.3)}]]}

## ROI GOLEM — tellurique : jet de roc, poings entrechoqués, bélier d'épaule, double marteau-pilon.
static func _golem(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.95, "hit": 0.36, "fx": "dust", "keys": [
			[0.12, {"R": V(0.3, 0, 0.1), "T": V(0.55, -0.3, 0), "P": V(0, -0.15, 0)}],
			[0.26, {"R": V(-3.0, 0, 0.3), "r": -0.7, "T": V(-0.3, 0.5, 0)}],
			[0.4, {"R": V(-1.0, -0.3, 0), "r": 0.0, "T": V(0.5, -0.6, 0), "P": V(0, 0, 0.3)}],
			[0.65, {"R": V(-0.6, -0.3, 0), "T": V(0.4, -0.4, 0)}]]}
		"ring": return {"dur": 0.9, "hit": 0.3, "fx": "wave", "keys": [
			[0.16, {"L": V(-1.4, 0, -1.2), "R": V(-1.4, 0, 1.2), "T": V(-0.15)}],
			[0.3, {"L": V(-1.5, -0.5, 0.45), "R": V(-1.5, 0.5, -0.45), "T": V(0.2), "P": V(0, -0.05, 0.1)}],
			[0.5, {"L": V(-1.4, -0.4, 0.3), "R": V(-1.4, 0.4, -0.3), "T": V(0.15)}]]}
		"charge": return {"dur": 0.85, "hit": 0.12, "fx": "dust", "keys": [
			[0.15, {"T": V(0.65, 0.8, 0), "H": V(-0.3, -0.7, 0), "R": V(-1.1, -0.6, -0.2), "r": -1.3, "L": V(0.6, 0, -0.5), "P": V(0, -0.1, 0.3)}],
			[0.78, {"T": V(0.75, 0.9, 0), "H": V(-0.3, -0.8, 0), "R": V(-1.2, -0.6, -0.2), "r": -1.4, "L": V(0.7, 0, -0.5), "P": V(0, -0.1, 0.5)}]]}
		"dash": return {"dur": 0.6, "hit": 0.8, "fx": "slam", "keys": [
			[0.4, {"P": V(0, 1.0, 0), "L": V(-1.0, 0, -0.9), "R": V(-1.0, 0, 0.9)}],
			[0.8, {"P": V(0, -0.25, 0), "T": V(0.45)}]]}
		"summon": return {"dur": 1.0, "hit": 0.4, "fx": "roar", "keys": [
			[0.4, {"T": V(-0.35), "H": V(-0.5), "L": V(-0.8, 0, -1.3), "R": V(-0.8, 0, 1.3)}],
			[0.8, {"T": V(-0.35), "H": V(-0.5), "L": V(-0.8, 0, -1.4), "R": V(-0.8, 0, 1.4)}]]}
	return {"dur": 1.6, "hit": 0.69, "fx": "quake", "keys": [            # secousse sismique
		[0.25, {"L": V(-2.2, 0, -0.5), "R": V(-2.2, 0, 0.5), "T": V(-0.2), "P": V(0, 0.1, 0)}],
		[0.56, {"L": V(-3.1, 0, -0.15), "R": V(-3.1, 0, 0.15), "T": V(-0.45), "H": V(-0.4), "P": V(0, 0.9, 0)}],
		[0.69, {"L": V(-0.7, 0.2, 0), "R": V(-0.7, -0.2, 0), "l": 0.0, "r": 0.0, "T": V(0.85), "H": V(-0.3), "P": V(0, -0.3, 0.3)}],
		[0.88, {"L": V(-0.65, 0.2, 0), "R": V(-0.65, -0.2, 0), "T": V(0.75), "P": V(0, -0.25, 0.25)}]]}

## AETHERAX — serpentin : fouet de la gueule, enroulement, morsure, gyroscope emballé.
static func _aetherax(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.75, "hit": 0.32, "fx": "cast", "keys": [
			[0.18, {"T": V(-0.45, 0.35, 0), "H": V(-0.5), "L": V(0.4, 0, -0.5), "R": V(0.4, 0, 0.5)}],
			[0.34, {"T": V(0.55, -0.2, 0), "H": V(0.35), "L": V(-0.9, 0.3, -0.2), "R": V(-0.9, -0.3, 0.2), "P": V(0, 0, 0.4)}],
			[0.6, {"T": V(0.4, -0.15, 0), "H": V(0.2), "L": V(-0.7, 0.2, -0.2), "R": V(-0.7, -0.2, 0.2), "P": V(0, 0, 0.25)}]]}
		"ring": return {"dur": 1.0, "hit": 0.3, "fx": "wave", "spin": 1.0, "orbit": 8.0, "keys": [
			[0.3, {"L": V(-0.6, 0, -0.9), "R": V(-0.6, 0, 0.9), "T": V(-0.2), "H": V(-0.5), "P": V(0, 0.4, 0)}],
			[0.75, {"L": V(-0.6, 0, -1.0), "R": V(-0.6, 0, 1.0), "T": V(-0.2), "H": V(-0.5), "P": V(0, 0.4, 0)}]]}
		"charge": return {"dur": 0.8, "hit": 0.5, "fx": "swing", "keys": [
			[0.2, {"T": V(-0.6), "H": V(-0.3), "P": V(0, 0, -0.4)}],
			[0.5, {"T": V(1.0), "H": V(-0.5), "P": V(0, 0, 0.9), "L": V(0.6, 0, -0.4), "R": V(0.6, 0, 0.4)}],
			[0.75, {"T": V(0.8), "H": V(-0.4), "P": V(0, 0, 0.6)}]]}
		"dash": return {"dur": 0.6, "hit": 0.1, "fx": "cast", "spin": 1.0, "orbit": 6.0, "keys": [
			[0.45, {"P": V(0, -0.5, 0), "T": V(0.4)}]]}
		"summon": return {"dur": 1.1, "hit": 0.45, "fx": "cast", "orbit": 10.0, "keys": [
			[0.4, {"L": V(-1.5, 0, -0.4), "R": V(-1.5, 0, 0.4), "H": V(-0.8), "T": V(-0.25), "P": V(0, 0.3, 0)}],
			[0.8, {"L": V(-1.6, 0, -0.5), "R": V(-1.6, 0, 0.5), "H": V(-0.8), "T": V(-0.25), "P": V(0, 0.3, 0)}]]}
	return {"dur": 1.5, "hit": 0.66, "fx": "wave", "orbit": 14.0, "keys": [   # convergence : s'ouvre, puis referme l'univers
		[0.45, {"L": V(-0.7, 0, -1.3), "R": V(-0.7, 0, 1.3), "T": V(-0.4), "H": V(-0.6), "P": V(0, 0.8, 0)}],
		[0.56, {"L": V(-0.7, 0, -1.4), "R": V(-0.7, 0, 1.4), "T": V(-0.45), "H": V(-0.6), "P": V(0, 0.9, 0)}],
		[0.67, {"L": V(-1.4, 0.5, 0.5), "R": V(-1.4, -0.5, -0.5), "T": V(0.5), "H": V(0.3), "P": V(0, -0.1, 0.2)}],
		[0.85, {"L": V(-1.2, 0.4, 0.4), "R": V(-1.2, -0.4, -0.4), "T": V(0.35), "P": V(0, 0, 0.1)}]]}

## LE CRÉATEUR — solennel : geste de doigt, bras en croix, monde brandi ; imite les autres boss.
static func _creator(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.8, "hit": 0.32, "fx": "cast", "keys": [
			[0.18, {"R": V(-0.6, 0.5, -0.2), "r": -1.6, "T": V(0, 0.3, 0), "L": V(-0.7, 0, -0.2)}],
			[0.34, {"R": V(-1.55, -0.4, 0.2), "r": 0.0, "T": V(0.05, -0.3, 0), "H": V(0.15), "W": 0.3}],
			[0.7, {"R": V(-1.55, -0.3, 0.2), "r": 0.0, "T": V(0.05, -0.2, 0), "H": V(0.15), "W": 0.2}]]}
		"ring": return {"dur": 1.1, "hit": 0.3, "fx": "wave", "orbit": 8.0, "keys": [
			[0.28, {"L": V(-0.2, 0, -1.5), "R": V(-0.2, 0, 1.5), "l": 0.0, "r": 0.0, "H": V(-0.4), "P": V(0, 0.5, 0), "W": 0.7}],
			[0.8, {"L": V(-0.2, 0, -1.55), "R": V(-0.2, 0, 1.55), "l": 0.0, "r": 0.0, "H": V(-0.4), "P": V(0, 0.6, 0), "W": 0.7}]]}
		"charge", "dash": return {"dur": 0.7, "hit": 0.1, "fx": "cast", "keys": [
			[0.35, {"B": V(0.5), "L": V(0.5, 0, -0.5), "R": V(0.5, 0, 0.5), "W": -0.6, "P": V(0, 0.4, 0.2)}]]}
		"summon": return {"dur": 1.2, "hit": 0.45, "fx": "cast", "keys": [
			[0.4, {"L": V(-2.8, 0, -0.2), "l": -0.1, "R": V(-0.9, 0, 0.9), "H": V(-0.5, 0.3, 0), "W": 0.4}],
			[0.8, {"L": V(-2.9, 0, -0.2), "l": -0.1, "R": V(-0.9, 0, 0.9), "H": V(-0.5, 0.3, 0), "W": 0.4}]]}
		"sig0": return _goblin("sig")
		"sig1": return _lich("sig")
		"sig2": return _demon("sig")
	return _golem("sig")

## L'OMBRE — prédatrice : griffade, éclosion, ramper, gouffre entre les griffes.
static func _shadow(act: String) -> Dictionary:
	match act:
		"spread": return {"dur": 0.7, "hit": 0.36, "fx": "swing", "keys": [
			[0.2, {"R": V(-2.4, 0.6, 0.6), "L": V(0.3, 0, -0.5), "T": V(-0.15, 0.6, 0)}],
			[0.38, {"R": V(-0.9, -1.0, -0.2), "r": 0.0, "L": V(0.6, 0, -0.7), "T": V(0.45, -0.7, 0), "P": V(0, 0, 0.6)}],
			[0.6, {"R": V(-0.5, -1.0, -0.2), "L": V(0.5, 0, -0.6), "T": V(0.35, -0.5, 0), "P": V(0, 0, 0.4)}]]}
		"ring": return {"dur": 0.95, "hit": 0.32, "fx": "wave", "orbit": 10.0, "keys": [
			[0.2, {"L": V(-1.2, 0.9, 0.5), "R": V(-1.2, -0.9, -0.5), "l": -1.4, "r": -1.4, "T": V(0.6), "H": V(0.5), "P": V(0, -0.2, 0)}],
			[0.36, {"L": V(-0.7, 0, -1.7), "R": V(-0.7, 0, 1.7), "l": 0.0, "r": 0.0, "T": V(-0.4), "H": V(-0.6), "P": V(0, 0.4, 0)}],
			[0.7, {"L": V(-0.7, 0, -1.6), "R": V(-0.7, 0, 1.6), "l": 0.0, "r": 0.0, "T": V(-0.35), "H": V(-0.5), "P": V(0, 0.4, 0)}]]}
		"charge": return {"dur": 0.8, "hit": 0.6, "fx": "swing", "keys": [
			[0.2, {"B": V(0.6), "P": V(0, -0.5, 0.2), "L": V(-2.0, 0, -0.5), "R": V(-2.0, 0, 0.5), "H": V(-0.7)}],
			[0.5, {"B": V(0.7), "P": V(0, -0.5, 0.4), "L": V(-2.8, 0, -0.3), "R": V(-2.8, 0, 0.3), "H": V(-0.8)}],
			[0.65, {"B": V(0.5), "P": V(0, -0.3, 0.6), "L": V(-0.7, 0.8, 0), "R": V(-0.7, -0.8, 0), "H": V(-0.5)}]]}
		"dash": return {"dur": 0.6, "hit": 0.1, "fx": "cast", "keys": [
			[0.4, {"P": V(0, -1.3, 0), "L": V(-2.9, 0, -0.2), "R": V(-2.9, 0, 0.2)}]]}
		"summon": return _raise(1.1)
	return {"dur": 1.5, "hit": 0.66, "fx": "quake", "orbit": 12.0, "keys": [   # le gouffre : comprime la nuit, puis la lâche
		[0.2, {"L": V(-1.5, 0, -0.9), "R": V(-1.5, 0, 0.9), "T": V(-0.2), "P": V(0, 0.3, 0)}],
		[0.54, {"L": V(-1.6, -0.5, 0.35), "R": V(-1.6, 0.5, -0.35), "l": -0.6, "r": -0.6, "T": V(0.25), "H": V(0.4), "P": V(0, 0.7, 0)}],
		[0.67, {"L": V(-0.5, 0.6, -0.4), "R": V(-0.5, -0.6, 0.4), "l": 0.0, "r": 0.0, "T": V(0.45), "H": V(-0.4), "P": V(0, -0.3, 0.3)}],
		[0.86, {"L": V(-0.5, 0.5, -0.4), "R": V(-0.5, -0.5, 0.4), "T": V(0.35), "H": V(-0.3), "P": V(0, -0.2, 0.2)}]]}

## LE REFLET — tes propres gestes, déformés : frappe, volte, ruée, main tendue vers le sol.
static func _reflection(act: String) -> Dictionary:
	match act:
		"spread": return {"style": true}                  # il attaque comme le héros de TA classe
		"ring": return {"dur": 0.7, "hit": 0.3, "fx": "wave", "spin": 2.0, "keys": [
			[0.25, {"L": V(-1.4, 0, -1.3), "R": V(-1.4, 0, 1.3), "r": 0.0}],
			[0.75, {"L": V(-1.4, 0, -1.3), "R": V(-1.4, 0, 1.3), "r": 0.0}]]}
		"charge", "dash": return {"dur": 0.6, "hit": 0.1, "fx": "dust", "keys": [
			[0.3, {"B": V(0.7), "R": V(0.8, 0, 0.4), "L": V(-1.2, 0, 0), "H": V(-0.5)}],
			[0.8, {"B": V(0.6), "R": V(-1.4, 0, 0), "H": V(-0.5)}]]}
		"summon": return _raise(1.0)
	return {"dur": 1.4, "hit": 0.65, "fx": "slam", "keys": [
		[0.45, {"L": V(-2.9, 0, -0.3), "R": V(-2.9, 0, 0.3), "T": V(-0.3), "H": V(-0.4), "P": V(0, 0.4, 0)}],
		[0.66, {"L": V(-0.6, 0.3, 0), "R": V(-0.6, -0.3, 0), "T": V(0.8), "P": V(0, -0.2, 0.15)}],
		[0.85, {"L": V(-0.6, 0.3, 0), "R": V(-0.6, -0.3, 0), "T": V(0.7), "P": V(0, -0.2, 0.1)}]]}
