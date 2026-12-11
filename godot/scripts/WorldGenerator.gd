extends RefCounted
class_name WorldGenerator
## Génération de la carte d'un monde. Portage de src/Worldgenerator.cpp.
## Renvoie un Array de dictionnaires (une "RoomData" par salle).

enum RoomType { NORMAL, START, BOSS, SHOP, TREASURE, CHALLENGE, CURSED, DEVIL_DEAL }

var _rng := RandomNumberGenerator.new()

func _is_pos_occupied(x: int, y: int, world: Array) -> bool:
	for r in world:
		if r.gx == x and r.gy == y:
			return true
	return false

func generate_world(world_idx: int, difficulty: int, seed: int = 0) -> Array:
	if seed != 0:
		_rng.seed = seed
	else:
		_rng.randomize()

	var world: Array = []

	# 1. Salle de départ au centre (0,0)
	world.append(_make_room(0, 0, RoomType.START,
		GameData.L("room_camp") if world_idx == 0 else GameData.L("room_safe"), true))

	# 2. Salles normales (marche aléatoire)
	var num_rooms := 6 + world_idx * 2 + difficulty * 2
	var cx := 0
	var cy := 0
	var placed := 0
	while placed < num_rooms:
		match _rng.randi() % 4:
			0: cy -= 1
			1: cy += 1
			2: cx += 1
			_: cx -= 1
		if not _is_pos_occupied(cx, cy, world):
			world.append(_make_room(cx, cy, RoomType.NORMAL,
				_room_name(world_idx, RoomType.NORMAL), false))
			placed += 1

	# 3. Salles spéciales
	_add_special(world, world_idx, RoomType.SHOP)
	_add_special(world, world_idx, RoomType.TREASURE)
	if _rng.randi() % 100 < 35:
		_add_special(world, world_idx, RoomType.CHALLENGE)
	if _rng.randi() % 100 < 25:
		_add_special(world, world_idx, RoomType.CURSED)
	if _rng.randi() % 100 < 20:
		_add_special(world, world_idx, RoomType.DEVIL_DEAL)
	# 4. Boss : au hasard, mais toujours loin du départ (en nombre de SALLES à traverser).
	if legacy_boss:
		_add_special(world, world_idx, RoomType.BOSS, true)
	else:
		_add_boss(world, world_idx)

	# 5. Portes selon les voisins occupés.
	for r in world:
		r.north = _is_pos_occupied(r.gx, r.gy - 1, world)
		r.south = _is_pos_occupied(r.gx, r.gy + 1, world)
		r.east = _is_pos_occupied(r.gx + 1, r.gy, world)
		r.west = _is_pos_occupied(r.gx - 1, r.gy, world)

	# 6. Événements de salle (variété) : affectés aux salles NORMALES, SEEDÉS via _rng ->
	#    reproductibles à graine égale (parité solo/coop, reprise de partie).
	for r in world:
		if r.type == RoomType.NORMAL:
			r["event"] = _roll_event(world_idx)

	return world

## Tire un événement éligible au monde courant (ou "" = aucun), pondéré par fréquence.
func _roll_event(world_idx: int) -> String:
	if _rng.randf() >= GameData.EVENT_CHANCE:
		return ""
	var pool: Array = []
	for id in GameData.ROOM_EVENTS:
		var e: Dictionary = GameData.ROOM_EVENTS[id]
		if world_idx < int(e.get("min_world", 0)):
			continue
		for i in int(e.get("weight", 1)):
			pool.append(id)
	return pool[_rng.randi() % pool.size()] if not pool.is_empty() else ""

func _add_special(world: Array, world_idx: int, type: int, force_far: bool = false) -> void:
	var attempts := 0
	while true:
		var base = world[_rng.randi() % world.size()]
		var nx: int = base.gx
		var ny: int = base.gy
		if force_far and attempts < 100:
			if abs(nx) + abs(ny) < 3:
				attempts += 1
				continue
		match _rng.randi() % 4:
			0: ny -= 1
			1: ny += 1
			2: nx += 1
			_: nx -= 1
		if not _is_pos_occupied(nx, ny, world):
			world.append(_make_room(nx, ny, type, _room_name(world_idx, type), false))
			return
		attempts += 1

## Reprise d'une partie enregistrée AVANT le nouveau placement du boss : même carte qu'alors.
var legacy_boss := false
const BOSS_MIN_DEPTH := 3

## Nombre de salles à traverser depuis le départ, pour chaque case occupée (les portes relient TOUTES
## les cases voisines : c'est le vrai chemin le plus court du joueur).
func depths(world: Array) -> Dictionary:
	var occ := {}
	for r in world:
		occ[Vector2i(int(r.gx), int(r.gy))] = true
	var d := {Vector2i.ZERO: 0}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_front()
		for s in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var q: Vector2i = p + s
			if occ.has(q) and not d.has(q):
				d[q] = d[p] + 1
				todo.append(q)
	return d

## Salles à traverser jusqu'au boss (-1 s'il est inatteignable).
func boss_depth(world: Array) -> int:
	for r in world:
		if int(r.type) == RoomType.BOSS:
			return int(depths(world).get(Vector2i(int(r.gx), int(r.gy)), -1))
	return -1

## Toutes les cases libres voisines d'une salle sont candidates ; on garde celles dont le chemin réel
## atteint 75 % du plus long possible sur CETTE carte (donc une marge qui suit sa taille), jamais moins
## de 3 salles, puis on tire au sort en préférant une impasse. Repli : la case la plus lointaine,
## après avoir prolongé la carte si elle est minuscule — jamais à côté du départ.
func _add_boss(world: Array, world_idx: int) -> void:
	var spot := Vector2i.ZERO
	for guard in 8:
		var d := depths(world)
		var cand := {}                 # case libre -> [profondeur, voisines]
		for p in d:
			for s in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var q: Vector2i = p + s
				if d.has(q):
					continue
				var c: Array = cand.get(q, [9999, 0])
				cand[q] = [mini(c[0], int(d[p]) + 1), c[1] + 1]
		var best := 0
		for q in cand:
			best = maxi(best, cand[q][0])
		var need := maxi(BOSS_MIN_DEPTH, ceili(best * 0.75))
		var ok: Array = cand.keys().filter(func(q): return cand[q][0] >= need)
		var dead_end: Array = ok.filter(func(q): return cand[q][1] == 1)
		var from: Array = dead_end if not dead_end.is_empty() else ok
		var far: Array = cand.keys().filter(func(q): return cand[q][0] == best)
		if not from.is_empty():
			spot = from[_rng.randi() % from.size()]
			break
		# Carte trop petite : on ajoute une salle au point le plus éloigné et on recommence.
		spot = far[_rng.randi() % far.size()]
		if guard < 7:
			world.append(_make_room(spot.x, spot.y, RoomType.NORMAL, _room_name(world_idx, RoomType.NORMAL), false))
	world.append(_make_room(spot.x, spot.y, RoomType.BOSS, _room_name(world_idx, RoomType.BOSS), false))

func _make_room(gx: int, gy: int, type: int, name: String, cleared: bool) -> Dictionary:
	return {
		"gx": gx, "gy": gy, "type": type, "name": name,
		"cleared": cleared, "visited": cleared,
		"north": false, "south": false, "east": false, "west": false,
	}

func _room_name(world_idx: int, type: int) -> String:
	match type:
		RoomType.SHOP: return GameData.L("room_shop")
		RoomType.TREASURE: return GameData.L("room_treasure")
		RoomType.BOSS: return GameData.L("room_boss")
		RoomType.CHALLENGE: return GameData.L("room_challenge")
		RoomType.CURSED: return GameData.L("room_cursed")
		RoomType.DEVIL_DEAL: return GameData.L("room_devil")
	return GameData.room_prefix(_rng.randi() % 4) + " " + GameData.biome_name(world_idx)

## Vérifie une carte générée : "" si elle est jouable, sinon la raison. (Salle de départ, boss
## unique, aucune salle superposée, TOUTES les salles atteignables depuis le départ.)
func problem(world: Array) -> String:
	var at := {}
	var bosses := 0
	for r in world:
		var k := Vector2i(int(r.gx), int(r.gy))
		if at.has(k):
			return "deux salles superposées en %s" % str(k)
		at[k] = r
		if int(r.type) == RoomType.BOSS:
			bosses += 1
	if not at.has(Vector2i.ZERO):
		return "salle de départ (0,0) absente de la carte"
	if bosses != 1:
		return "%d salle(s) de boss au lieu d'une" % bosses
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	var dirs := {"north": Vector2i(0, -1), "south": Vector2i(0, 1), "east": Vector2i(1, 0), "west": Vector2i(-1, 0)}
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d in dirs:
			var q: Vector2i = p + dirs[d]
			if bool(at[p].get(d, false)) and at.has(q) and not seen.has(q):
				seen[q] = true
				todo.append(q)
	return "" if seen.size() == at.size() else "%d salle(s) inaccessible(s)" % (at.size() - seen.size())
