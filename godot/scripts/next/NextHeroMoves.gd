extends RefCounted
## ATTAQUES DES HÉROS du NEXT Mode : un enchaînement de trois coups par famille d'arme, et un geste
## de tir par arme. Mêmes poses-clés que NextBossMoves ([instant 0..1, { canaux }]), avec en plus :
## w / k poignets droit / gauche (bascule de l'arme), E / F jambe gauche / droite (hanche, genou).
## Un geste est joué UNE fois par vrai coup et dure toute sa recharge : armement bref, impact tôt
## (le coup de la simulation part tout de suite), puis longue retombée lisible.
## fx : slash (arc de lame : tilt, mirror, size) · smash (arc + onde au sol) · stab · muzzle · cast.
## Repères : bras x < 0 levé devant ; y > 0 vers le côté droit du modèle (+X) ; poignet 1,5 = arme
## dans le prolongement du bras tendu.

static func V(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)

## Fin de geste : l'élan emporte un peu la pose, puis le corps se détend. Jamais de pose figée après l'impact.
static func _after(end: Dictionary, t0: float, over := 1.1, t1 := 0.68) -> Array:
	return [[t0, end], [t0 + (t1 - t0) * 0.3, _mul(end, over)], [t1, _mul(end, 0.6)]]

static func _mul(p: Dictionary, k: float) -> Dictionary:
	var q := {}
	for c in p:
		q[c] = p[c] * (k if not c in ["w", "k"] else lerpf(1.0, k, 0.5))
	return q

## Coup de taille horizontal : `s` = 1 de la droite vers la gauche, -1 en revers. `wr` : bascule de poignet
## ajoutée pour une arme dressée dans la main (bâton), qui doit se coucher vers la cible.
static func _cut(s: float, reach := 1.0, two := false, hit := 0.24, wr := 0.0) -> Array:
	var wind := {"R": V(-1.25, 1.35 * s, 0.1), "r": -1.0, "w": 0.7, "T": V(-0.08, 0.75 * s, 0), "L": V(-0.5, 0, -0.5),
		"H": V(0, -0.5 * s, 0), "P": V(0, -0.02, -0.12), "E": Vector2(0.1, 0.25), "F": Vector2(-0.1, 0.3)}
	var mid := {"R": V(-1.5, 0.0, 0), "r": -0.1, "w": 1.5, "T": V(0.18, -0.1 * s, 0), "L": V(0.3, 0, -0.7),
		"H": V(0), "P": V(0, -0.07, 0.24 * reach), "E": Vector2(-0.75, 0.7), "F": Vector2(0.6, 0.15)}
	var end := {"R": V(-1.35, -1.25 * s, 0), "r": -0.3, "w": 1.5, "T": V(0.22, -0.85 * s, 0), "L": V(0.6, 0, -0.5),
		"H": V(0.05, 0.6 * s, 0), "P": V(0, -0.08, 0.28 * reach), "E": Vector2(-0.8, 0.75), "F": Vector2(0.65, 0.15)}
	if two:
		wind["L"] = V(-1.2, 1.5 * s, 0)
		mid["L"] = V(-1.45, 0.5, 0)
		end["L"] = V(-1.3, -0.8 * s, 0)
	for q in [wind, mid, end]:
		q["w"] += wr
	return [[hit * 0.55, wind], [hit, mid]] + _after(end, hit + 0.1)

## Coup vertical, deux mains, jusqu'au sol.
static func _chop(hit := 0.28, jump := 0.15) -> Array:
	var up := {"R": V(-2.9, -0.15, 0.1), "r": -0.9, "w": 0.2, "L": V(-2.7, 0.35, -0.1), "l": -0.8, "T": V(-0.4), "H": V(0.3),
		"P": V(0, jump, -0.05), "E": Vector2(-0.35, 0.9), "F": Vector2(0.25, 0.7)}
	var down := {"R": V(-0.85, -0.2, 0), "r": -0.05, "w": 1.1, "L": V(-0.8, 0.45, 0), "l": -0.1, "T": V(0.65), "H": V(-0.35),
		"P": V(0, -0.16, 0.34), "E": Vector2(-0.95, 0.95), "F": Vector2(0.75, 0.4)}
	return [[hit * 0.62, up], [hit, down]] + _after(down, hit + 0.07, 1.06, 0.7)

## Estoc d'une main (`s` = 1 main droite, -1 main gauche).
static func _stab(s: float, hit := 0.22) -> Array:
	var a := "R" if s > 0.0 else "L"
	var b := "L" if s > 0.0 else "R"
	var ea := "r" if s > 0.0 else "l"
	var eb := "l" if s > 0.0 else "r"
	var wa := "w" if s > 0.0 else "k"
	return [
		[hit * 0.5, {a: V(0.7, 0, 0.35 * s), ea: -2.0, wa: 1.1, b: V(-1.1, 0.3 * s, 0), eb: -0.8, "T": V(0, 0.65 * s, 0), "P": V(0, -0.06, -0.15)}],
		[hit, {a: V(-1.5, -0.25 * s, 0), ea: 0.0, wa: 1.5, b: V(0.5, 0, -0.4 * s), eb: -0.6, "T": V(0.3, -0.6 * s, 0), "P": V(0, -0.1, 0.42), "E": Vector2(-0.9, 0.7), "F": Vector2(0.8, 0.1)}],
		[0.5, {a: V(-1.45, -0.3 * s, 0), ea: -0.05, wa: 1.5, b: V(0.5, 0, -0.4 * s), eb: -0.6, "T": V(0.3, -0.6 * s, 0), "P": V(0, -0.1, 0.36), "E": Vector2(-0.85, 0.7), "F": Vector2(0.75, 0.1)}]]

static func melee(style: String, n: int) -> Dictionary:
	n = posmod(n, 3)
	match style:
		"sword":
			match n:
				0: return {"hit": 0.22, "fx": "slash", "mirror": true, "tilt": 0.25, "size": 1.6, "keys": _cut(1.0)}
				1: return {"hit": 0.22, "fx": "slash", "mirror": false, "tilt": -0.25, "size": 1.6, "keys": _cut(-1.0)}
			return {"hit": 0.26, "fx": "slash", "mirror": true, "tilt": 1.35, "size": 1.8, "keys": _chop(0.26, 0.05)}
		"dagger":
			match n:
				0: return {"hit": 0.22, "fx": "stab", "size": 1.2, "side": 1.0, "keys": _stab(1.0)}
				1: return {"hit": 0.22, "fx": "stab", "size": 1.2, "side": -1.0, "keys": _stab(-1.0)}
			return {"hit": 0.3, "fx": "cross", "size": 1.4, "keys": [        # ciseaux des deux dagues
				[0.16, {"R": V(-1.3, 1.3, 0.2), "L": V(-1.3, -1.3, -0.2), "r": -0.5, "l": -0.5, "w": 1.2, "k": 1.2, "T": V(-0.25), "P": V(0, 0.16, -0.1)}],
				[0.3, {"R": V(-1.4, -0.9, 0), "L": V(-1.4, 0.9, 0), "r": -0.2, "l": -0.2, "w": 1.5, "k": 1.5, "T": V(0.45), "P": V(0, -0.14, 0.4), "E": Vector2(-0.9, 0.9), "F": Vector2(0.8, 0.2)}],
				[0.6, {"R": V(-1.1, -1.0, 0), "L": V(-1.1, 1.0, 0), "r": -0.5, "l": -0.5, "w": 1.4, "k": 1.4, "T": V(0.4), "P": V(0, -0.12, 0.3), "E": Vector2(-0.85, 0.9), "F": Vector2(0.75, 0.2)}]]}
		"axe":
			match n:
				0: return {"hit": 0.27, "fx": "slash", "mirror": true, "tilt": 0.2, "size": 1.9, "keys": _cut(1.0, 1.2, true, 0.28)}
				1: return {"hit": 0.27, "fx": "slash", "mirror": false, "tilt": -0.2, "size": 1.9, "keys": _cut(-1.0, 1.2, true, 0.28)}
			return {"hit": 0.3, "fx": "smash", "mirror": true, "tilt": 1.4, "size": 1.9, "keys": _chop(0.3, 0.3)}
		"hammer":
			match n:
				0: return {"hit": 0.3, "fx": "smash", "mirror": true, "tilt": 1.4, "size": 1.7, "keys": _chop(0.3, 0.12)}
				1: return {"hit": 0.28, "fx": "slash", "mirror": false, "tilt": -0.3, "size": 1.8, "keys": _cut(-1.0, 1.0, false, 0.28)}
			return {"hit": 0.28, "fx": "slash", "mirror": false, "tilt": 1.2, "size": 1.8, "keys": [   # remontée
				[0.15, {"R": V(0.5, -0.3, 0.2), "r": -0.1, "w": 1.0, "T": V(0.45, 0.4, 0), "P": V(0, -0.18, 0), "E": Vector2(-0.6, 1.0), "F": Vector2(0.4, 0.9)}],
				[0.28, {"R": V(-2.4, -0.1, 0.1), "r": -0.1, "w": 1.0, "T": V(-0.25, -0.3, 0), "P": V(0, 0.14, 0.25)}],
				[0.58, {"R": V(-2.7, -0.1, 0.1), "r": -0.4, "w": 0.8, "T": V(-0.3, -0.35, 0), "P": V(0, 0.05, 0.15)}]]}
		"reaper":         # faux : deux fauches amples, puis un tour complet
			match n:
				0: return {"hit": 0.28, "fx": "slash", "mirror": true, "tilt": 0.12, "size": 2.3, "keys": _cut(1.0, 1.3, true, 0.28)}
				1: return {"hit": 0.28, "fx": "slash", "mirror": false, "tilt": -0.12, "size": 2.3, "keys": _cut(-1.0, 1.3, true, 0.28)}
			return {"hit": 0.3, "fx": "cross", "size": 2.4, "spin": -1.0, "keys": _cut(1.0, 1.0, true, 0.3)}
		"quake":          # marteau colossal : tout passe par le sol
			match n:
				1: return {"hit": 0.3, "fx": "quake", "mirror": false, "tilt": -0.9, "size": 2.2, "keys": _chop(0.3, 0.35)}
			return {"hit": 0.32, "fx": "quake", "mirror": true, "tilt": 1.4, "size": 2.2 + 0.2 * n, "keys": _chop(0.32, 0.25 + 0.25 * n)}
		"cursed":         # lame maudite : fentes longues, estoc final
			match n:
				0: return {"hit": 0.2, "fx": "slash", "mirror": true, "tilt": 0.5, "size": 2.0, "keys": _cut(1.0, 1.7, false, 0.2)}
				1: return {"hit": 0.2, "fx": "slash", "mirror": false, "tilt": 0.5, "size": 2.0, "keys": _cut(-1.0, 1.7, false, 0.2)}
			return {"hit": 0.22, "fx": "cross", "size": 2.1, "keys": _stab(1.0, 0.22)}
		"bow":            # l'arc sert de bâton ; dernier coup : pied
			match n:
				0: return {"hit": 0.22, "fx": "slash", "mirror": false, "tilt": 0.3, "size": 1.4, "keys": [
					[0.12, {"L": V(-1.2, -1.2, 0), "l": -0.7, "T": V(0, -0.7, 0)}],
					[0.24, {"L": V(-1.45, 0.7, 0), "l": -0.1, "T": V(0.15, 0.6, 0), "P": V(0, -0.05, 0.22), "E": Vector2(-0.7, 0.6), "F": Vector2(0.5, 0.1)}],
					[0.36, {"L": V(-1.35, 1.1, 0), "l": -0.15, "T": V(0.18, 0.8, 0), "P": V(0, -0.06, 0.24), "E": Vector2(-0.75, 0.65), "F": Vector2(0.55, 0.1)}],
					[0.62, {"L": V(-0.9, 0.6, 0), "l": -0.4, "T": V(0.08, 0.4, 0), "P": V(0, -0.03, 0.12)}]]}
				1: return {"hit": 0.22, "fx": "slash", "mirror": true, "tilt": -0.3, "size": 1.4, "keys": [
					[0.12, {"L": V(-1.2, 1.1, 0), "l": -0.8, "T": V(0, 0.7, 0)}],
					[0.24, {"L": V(-1.45, -0.8, 0), "l": -0.1, "T": V(0.15, -0.6, 0), "P": V(0, -0.05, 0.22), "E": Vector2(-0.7, 0.6), "F": Vector2(0.5, 0.1)}],
					[0.36, {"L": V(-1.35, -1.1, 0), "l": -0.15, "T": V(0.18, -0.75, 0), "P": V(0, -0.06, 0.24), "E": Vector2(-0.75, 0.65), "F": Vector2(0.55, 0.1)}],
					[0.62, {"L": V(-0.9, -0.6, 0), "l": -0.4, "T": V(0.08, -0.4, 0), "P": V(0, -0.03, 0.12)}]]}
			return {"hit": 0.26, "fx": "stab", "size": 1.2, "side": 0.0, "keys": [
				[0.14, {"F": Vector2(-1.2, 1.9), "T": V(-0.1), "L": V(-0.4, 0, -0.6), "R": V(-0.4, 0, 0.6)}],
				[0.26, {"F": Vector2(-1.55, 0.05), "T": V(-0.45), "B": V(-0.1), "L": V(0.4, 0, -0.8), "R": V(0.4, 0, 0.8), "P": V(0, 0, 0.2)}],
				[0.45, {"F": Vector2(-1.45, 0.2), "T": V(-0.4), "L": V(0.3, 0, -0.8), "R": V(0.3, 0, 0.8), "P": V(0, 0, 0.15)}]]}
	# Bâton : balayage, revers, puis frappe du sol.
	match n:
		0: return {"hit": 0.24, "fx": "slash", "mirror": true, "tilt": 0.2, "size": 1.6, "keys": _cut(1.0, 0.7, true, 0.24, 0.9)}
		1: return {"hit": 0.24, "fx": "slash", "mirror": false, "tilt": -0.2, "size": 1.6, "keys": _cut(-1.0, 0.7, true, 0.24, 0.9)}
	return {"hit": 0.28, "fx": "smash", "mirror": true, "tilt": 1.4, "size": 1.4, "keys": [
		[0.16, {"R": V(-2.6, 0, 0.1), "r": -0.6, "w": 1.9, "L": V(-1.6, 0.5, 0), "T": V(-0.25), "P": V(0, 0.08, 0)}],
		[0.28, {"R": V(-1.35, 0, 0), "r": -0.3, "w": 2.4, "L": V(-0.9, 0.6, 0), "T": V(0.35), "P": V(0, -0.1, 0.15)}],
		[0.58, {"R": V(-0.8, 0, 0), "r": -0.7, "w": 1.5, "L": V(-0.6, 0.6, 0), "T": V(0.18), "P": V(0, -0.08, 0.12)}]]}

## Geste de tir : `weapon` = arme trouvée tenue en main gauche (0 = arme de classe).
static func shot(style: String, weapon: int) -> Dictionary:
	match weapon:
		1: return {"hit": 0.07, "fx": "muzzle", "size": 1.5, "col": Color(1.0, 0.6, 0.25), "keys": [       # tromblon : gros recul
			[0.07, {"L": V(-1.45, 0.1, 0), "l": -0.1, "k": 1.5, "R": V(-1.1, -0.6, 0), "r": -1.0, "T": V(0.05, 0.15, 0)}],
			[0.17, {"L": V(-1.85, 0.0, -0.1), "l": -0.6, "k": 2.1, "R": V(-0.6, 0.2, 0.5), "r": -0.8, "T": V(-0.4, 0.3, 0), "P": V(0, -0.05, -0.3), "E": Vector2(0.5, 0.3), "F": Vector2(-0.5, 0.6)}],
			[0.42, {"L": V(-1.0, 0.3, 0), "l": -1.1, "k": 0.6, "R": V(-1.0, -0.9, 0), "r": -1.1, "T": V(0.15)}],
			[0.72, {"L": V(-1.0, 0.3, 0), "l": -1.0, "k": 0.6, "R": V(-1.2, -0.8, 0), "r": -1.0, "T": V(0.1)}]]}
		2: return {"hit": 0.06, "fx": "muzzle", "size": 0.8, "col": Color(1.0, 0.25, 0.4), "keys": [       # sceptre laser : bras tendu
			[0.08, {"L": V(-1.55, 0.12, 0), "l": 0.0, "k": 1.55, "R": V(-0.3, 0, 0.7), "T": V(0.05, 0.45, 0), "H": V(0, -0.4, 0)}],
			[0.2, {"L": V(-1.68, 0.12, 0), "l": -0.12, "k": 1.6, "R": V(-0.3, 0, 0.7), "T": V(0.0, 0.45, 0), "H": V(0, -0.4, 0), "P": V(0, 0, -0.06)}],
			[0.75, {"L": V(-1.5, 0.12, 0), "l": -0.05, "k": 1.5, "R": V(-0.2, 0, 0.5), "T": V(0.05, 0.4, 0), "H": V(0, -0.35, 0)}]]}
		3: return {"hit": 0.1, "fx": "throw", "size": 1.0, "col": Color(0.95, 0.8, 0.5), "keys": [         # boomerang : lancer de côté
			[0.07, {"L": V(-1.3, -1.4, -0.2), "l": -0.6, "k": 1.0, "T": V(0, -0.8, 0)}],
			[0.2, {"L": V(-1.45, 0.8, 0), "l": 0.0, "k": 1.5, "T": V(0.25, 0.75, 0), "R": V(0.5, 0, 0.5), "P": V(0, -0.05, 0.25), "E": Vector2(-0.7, 0.5), "F": Vector2(0.5, 0.2)}],
			[0.45, {"L": V(-1.2, 1.0, 0), "l": -0.2, "k": 1.2, "T": V(0.2, 0.7, 0), "R": V(0.3, 0, 0.4), "P": V(0, -0.04, 0.18)}]]}
		4: return {"hit": 0.1, "fx": "muzzle", "size": 1.0, "col": Color(0.35, 1.0, 0.8), "keys": [        # perceur : estoc
			[0.05, {"L": V(0.4, 0, -0.3), "l": -1.7, "k": 1.2, "T": V(0, -0.7, 0)}],
			[0.14, {"L": V(-1.55, 0.2, 0), "l": 0.0, "k": 1.55, "T": V(0.25, 0.55, 0), "R": V(0.6, 0, 0.5), "P": V(0, -0.08, 0.35), "E": Vector2(-0.5, 0.2), "F": Vector2(-0.8, 0.7)}],
			[0.5, {"L": V(-1.45, 0.2, 0), "l": -0.1, "k": 1.5, "T": V(0.2, 0.5, 0), "R": V(0.5, 0, 0.4), "P": V(0, -0.06, 0.25)}]]}
		8: return {"hit": 0.1, "fx": "muzzle", "size": 1.4, "col": Color(1.0, 0.9, 0.5), "keys": [        # sceptre stellaire : grand geste en éventail
			[0.06, {"L": V(-1.2, -1.3, -0.1), "l": -0.4, "k": 1.2, "T": V(-0.05, -0.7, 0), "P": V(0, 0.05, 0)}],
			[0.22, {"L": V(-1.65, 1.0, 0), "l": 0.0, "k": 1.5, "T": V(0.15, 0.7, 0), "R": V(-0.4, 0, 0.9), "H": V(-0.1, -0.3, 0), "P": V(0, 0.03, 0.15)}],
			[0.6, {"L": V(-1.9, 0.7, 0), "l": -0.1, "k": 1.2, "T": V(0.05, 0.5, 0), "R": V(-0.3, 0, 0.7)}]]}
	if style == "bow" or weapon == 7:
		return {"hit": 0.05, "fx": "cast", "size": 0.8 if weapon != 7 else 1.4, "col": Color(0.95, 0.9, 0.7) if weapon != 7 else Color(0.72, 0.4, 1.0), "keys": [    # décoche, puis encoche la flèche suivante
			[0.06, {"L": V(-1.55, 0.35, 0), "l": 0.0, "R": V(-1.5, 0.5, 0), "r": -1.6, "T": V(0, 0.5, 0), "H": V(0, -0.45, 0)}],
			[0.16, {"L": V(-1.65, 0.3, 0), "l": -0.05, "R": V(-0.9, 1.2, 0.4), "r": -1.0, "T": V(-0.05, 0.6, 0), "H": V(0, -0.5, 0), "P": V(0, 0, -0.05)}],
			[0.45, {"L": V(-1.2, 0.3, 0), "l": -0.3, "R": V(-2.7, 0, 0.4), "r": -1.9, "T": V(0, 0.3, 0)}],
			[0.8, {"L": V(-1.45, 0.3, 0), "l": -0.1, "R": V(-1.5, 0.0, 0), "r": -0.6, "T": V(0, 0.4, 0), "H": V(0, -0.35, 0)}]]}
	if style != "staff":                     # arme de mêlée : elle désigne la cible, encaisse le recul, se remet en garde
		return {"hit": 0.08, "fx": "cast", "size": 1.0, "col": Color(0.5, 0.75, 1.0), "keys": [
			[0.08, {"R": V(-1.55, -0.2, 0), "r": 0.0, "w": 1.5, "L": V(0.4, 0, -0.5), "T": V(0.2, -0.45, 0), "H": V(0, 0.4, 0), "P": V(0, -0.06, 0.2), "E": Vector2(-0.6, 0.6), "F": Vector2(0.5, 0.15)}],
			[0.2, {"R": V(-1.75, -0.1, 0.05), "r": -0.35, "w": 1.5, "L": V(0.2, 0, -0.5), "T": V(0.02, -0.25, 0), "H": V(0, 0.2, 0), "P": V(0, -0.04, 0.02), "E": Vector2(-0.45, 0.5), "F": Vector2(0.4, 0.2)}],
			[0.5, {"R": V(-1.2, 0.0, 0.1), "r": -0.7, "w": 0.9, "L": V(-0.1, 0, -0.35), "T": V(0.06, -0.1, 0)}]]}
	return {"hit": 0.08, "fx": "cast", "size": 1.0, "col": Color(0.5, 0.75, 1.0), "keys": [        # bâton : projeté vers la cible, puis redressé
		[0.1, {"R": V(-1.6, -0.15, 0), "r": 0.0, "w": 2.1, "L": V(-0.6, 0, -0.8), "T": V(0.25, -0.3, 0), "P": V(0, -0.03, 0.15)}],
		[0.28, {"R": V(-1.75, -0.15, 0), "r": -0.1, "w": 1.8, "L": V(-0.7, 0, -0.8), "T": V(0.1, -0.2, 0), "P": V(0, 0, 0.08)}],
		[0.6, {"R": V(-1.4, 0.15, 0.2), "r": -0.6, "w": 1.5, "L": V(-0.4, 0, -0.4), "T": V(-0.06, 0.1, 0)}]]}
