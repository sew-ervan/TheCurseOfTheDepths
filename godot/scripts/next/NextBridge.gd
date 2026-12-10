extends RefCounted
## PONT simulation 2D -> rendu 3D (NEXT Mode, Option A).
## Lit l'état de la simulation 2D EXISTANTE (aucune écriture, aucune règle dupliquée) et produit un
## INSTANTANÉ neutre, indépendant de tout nœud : c'est le seul contrat entre OG et NEXT.
##   { "room": Rect2, "world": int, "entities": [ {key, kind, pos, hp, flags…} ], "hazards": [...] }
## kind : "player" | "boss" | "enemy" | "proj" ; pos = coordonnées 2D (px). La conversion 2D->3D
## (1 m = PX_PER_M px, y 2D -> z 3D) est faite ici une fois pour toutes (to_3d).
## Le même pont servira aux phases suivantes (salles normales, coop : les clients ont déjà des
## positions interpolées dans leur simulation -> le rendu 3D n'a rien à savoir du réseau).

const PX_PER_M := 64.0

static func to_3d(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(p.x / PX_PER_M, h, p.y / PX_PER_M)

## Instantané de `world` (World solo : nœud du groupe "world"). Vide si rien d'exploitable.
static func sample(world: Node) -> Dictionary:
	var snap := {"room": Rect2(Vector2.ZERO, GameData.ROOM_SIZE), "world": GameData.current_world(),
		"entities": [], "hazards": []}
	if world == null or not is_instance_valid(world):
		return snap
	var tree := world.get_tree()
	var ents: Array = snap.entities
	for p in tree.get_nodes_in_group("players"):
		if not is_instance_valid(p):
			continue
		ents.append({
			"key": "p_%s" % p.name, "kind": "player", "pos": p.global_position,
			"hp": _ratio(p.get("health"), p.get("max_health")), "hpv": int(p.get("health")),
			"cls": int(p.get("player_class")),
			"attacking": bool(p.get("is_attacking")), "dashing": bool(p.get("is_dashing")),
			"dead": bool(p.get("is_dead")), "local": p.is_multiplayer_authority(),
		})
	for e in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var is_boss: bool = e.has_method("_set_guard")
		var d := {
			"key": "e_%d" % e.get_instance_id(), "kind": "boss" if is_boss else "enemy",
			"pos": e.global_position, "hp": _ratio(e.get("health"), e.get("max_health")), "hpv": int(e.get("health")),
			"type": int(e.get("enemy_type")) if e.get("enemy_type") != null else 0,
		}
		if is_boss:
			d["world"] = int(e.get("world_idx"))
			d["phase"] = int(e.get("phase"))
			d["guard"] = bool(e.get("_guarding"))
			d["desperate"] = bool(e.get("_desperate"))
			d["intro"] = bool(e.get("_in_intro"))
			d["reflection"] = bool(e.get("reflection"))
			d["rcls"] = int(e.get("reflection_class"))
			d["final"] = bool(e.get("_second_form"))
			d["active"] = bool(e.get("active"))
			d["attacking"] = float(e.get("_atk_anim_t")) > 0.0
			d["enraged"] = bool(e.get("_enraged"))
		ents.append(d)
	var room = world.get("_room")
	if room != null and is_instance_valid(room) and room.has_node("Projectiles"):
		for pr in room.get_node("Projectiles").get_children():
			if not (pr is Area2D) or pr.get("direction") == null:
				continue
			ents.append({
				"key": "j_%d" % pr.get_instance_id(), "kind": "proj", "pos": pr.global_position,
				"dir": pr.get("direction"), "friendly": bool(pr.get("from_player")),
				"poison": bool(pr.get("is_poison")),
				"arrow": bool(pr.get("arrow")), "crit": bool(pr.get("crit")),
				"style": int(pr.get_meta("boss_style", -1)),
			})
	var now := Time.get_ticks_msec()
	for h in tree.get_nodes_in_group("hazard_telegraph"):
		if not is_instance_valid(h):
			continue
		var end := int(h.get_meta("hz_end", now))
		snap.hazards.append({"key": "h_%d" % h.get_instance_id(), "pos": h.global_position,
			"radius": float(h.get_meta("hz_radius", 64.0)), "color": h.get_meta("hz_color", Color.RED),
			"left": maxf(0.0, (end - now) / 1000.0)})
	return snap

static func _ratio(v, m) -> float:
	if v == null or m == null or int(m) <= 0:
		return 1.0
	return clampf(float(v) / float(m), 0.0, 1.0)

## Le rendu NEXT doit-il remplacer l'image ? Phase 0 : solo, salle contenant un boss.
static func boss_present(snap: Dictionary) -> bool:
	for e in snap.entities:
		if e.kind == "boss":
			return true
	return false
