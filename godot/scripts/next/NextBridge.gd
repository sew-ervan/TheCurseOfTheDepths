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

static func to_2d(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) * PX_PER_M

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
			"downed": bool(p.get("is_downed")), "item_cd": float(p.get("_active_cd")), "weapon": int(p.get("weapon_type")),
			"atk_n": int(p.get("attack_id")), "atk_len": float(p.get("_swing_len")), "shot_len": float(p.get("_shot_len")),
			"can_dash": p.has_method("can_ever_dash") and p.can_ever_dash(),
			"dash": 1.0 - clampf(float(p.get("_dash_cd")) / maxf(0.1, float(p.get("_dash_max_cd"))), 0.0, 1.0),
			"aim": p.get("aim_dir") if bool(p.get("blocking")) else (p.get("_attack_dir") if bool(p.get("is_attacking")) else Vector2.ZERO),
			"shield": int(p.get("shield_id")), "block": bool(p.get("blocking")), "block_n": int(p.get("block_n")),
			"block_kind": int(p.get("block_kind")), "maxhp": int(p.get("max_health")),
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
			"elite": bool(e.get("elite")),
		}
		if not is_boss:
			d["attacking"] = float(e.get("_attack_anim_t")) > 0.0 or float(e.get("_lunge_t")) > 0.0
			d["tele"] = float(e.get("_telegraph_t")) > 0.0
			d["lunge"] = float(e.get("_lunge_t")) > 0.0
			d["maxhp"] = int(e.get("max_health"))
		if is_boss:
			d["shift"] = float(e.get("_shift_t")) > 0.0
			d["exposed"] = float(e.get("_expose_t")) > 0.0
			d["world"] = int(e.get("world_idx"))
			# `phase` n'est calculée que chez l'hôte : en coop, les clients la déduisent des PV (comme le HUD).
			var hr: float = d.hp
			d["phase"] = int(e.get("phase")) if e.is_multiplayer_authority() or e.form_count() > 1 \
				else maxi(int(e.get("phase")), 1 + int(hr < 2.0 / 3.0) + int(hr < 1.0 / 3.0))
			d["act"] = str(e.get("act"))
			d["act_n"] = int(e.get("act_n"))
			d["act_dir"] = e.get("act_dir")
			d["guard"] = bool(e.get("_guarding"))
			d["desperate"] = bool(e.get("_desperate"))
			d["intro"] = bool(e.get("_in_intro"))
			d["reflection"] = bool(e.get("reflection"))
			d["rcls"] = int(e.get("reflection_class"))
			d["form"] = int(e.get("form"))
			d["active"] = bool(e.get("active"))
			d["attacking"] = float(e.get("_atk_anim_t")) > 0.0
			d["enraged"] = bool(e.get("_enraged"))
		ents.append(d)
	var room = world.get("_room")
	if room == null and world.has_node("Projectiles"):
		room = world             # coop « donjon partagé » : projectiles portés par le monde lui-même
	if room != null and is_instance_valid(room) and room.has_node("Projectiles"):
		for pr in room.get_node("Projectiles").get_children():
			if not (pr is Area2D) or pr.get("direction") == null:
				continue
			ents.append({
				"key": "j_%d" % pr.get_instance_id(), "kind": "proj", "pos": pr.global_position,
				"dir": pr.get("direction"), "friendly": bool(pr.get("from_player")),
				"poison": bool(pr.get("is_poison")),
				"arrow": bool(pr.get("arrow")), "crit": bool(pr.get("crit")),
				"wpn": int(pr.get_meta("wpn", 0)),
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

# ------------------------------------------------------------------ Phase 2 : décor de salle
## Types de salle que le rendu 3D sait représenter ENTIÈREMENT (tous depuis la fin de la Phase 2 :
## marchand, casino, piédestal + énigme, autel, portail sont modélisés). Le garde-fou reste : un
## type de salle FUTUR non listé ici garde l'image OG -> jamais de perte d'information.
const ROOM_TYPES_3D := [0, 1, 2, 3, 4, 5, 6, 7]   # tous les WorldGenerator.RoomType actuels

## La salle `room` peut-elle être rendue en 3D sans rien perdre ? (contenu entièrement connu)
static func room_supported(room: Node) -> bool:
	if room == null or not is_instance_valid(room):
		return false
	var rd: Dictionary = room.get("room_data") if room.get("room_data") != null else {}
	return int(rd.get("type", 0)) in ROOM_TYPES_3D

## Décor STATIQUE de la salle (lu une fois à l'activation) : murs, piliers, portes, pièges fixes.
static func room_layout(room: Node) -> Dictionary:
	var lay := {"id": room.get_instance_id(), "walls": [], "pillars": [], "doors": {},
		"spikes": [], "poison": [], "turrets": [], "mspikes": [], "collapse": []}
	var gates: Array = room.get("_gates")
	var secrets := {}
	for sw in room.get("_secret_walls"):
		secrets[sw.body] = true
	var s := GameData.ROOM_SIZE
	var t: float = room.get("WALL_THICK") if room.get("WALL_THICK") != null else 40.0
	for c in room.get_children():
		if not (c is StaticBody2D) or c in gates or secrets.has(c):
			continue
		var r := _body_rect(c)
		if r.size == Vector2.ZERO:
			continue
		var border := r.position.x <= t or r.position.y <= t or r.end.x >= s.x - t or r.end.y >= s.y - t
		lay["walls" if border else "pillars"].append(r)
	lay.doors = (room.get("_door_rects") as Dictionary).duplicate()
	lay.spikes = (room.get("_spikes") as Array).duplicate()
	for p in room.get("_poison"):
		lay.poison.append({"center": p.center, "radius": p.radius})
	for tu in room.get("_turrets"):
		lay.turrets.append(tu.pos)
	for ms in room.get("_moving_spikes"):
		lay.mspikes.append(ms.rect)
	for ct in room.get("_collapse"):
		lay.collapse.append(ct.rect)
	if int((room.get("room_data") as Dictionary).get("type", -1)) == WorldGenerator.RoomType.START:
		lay["camp"] = Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.32)
	if room.get("_has_merchant"):
		lay["merchant"] = (room.get("_merchant_rect") as Rect2).get_center()
	if room.get("_has_casino"):
		lay["casino"] = (room.get("_casino_rect") as Rect2).get_center()
	return lay

## État DYNAMIQUE des décors (chaque image) : herses, murs secrets, pièges animés, butin, coffres.
static func room_props(room: Node) -> Dictionary:
	var pr := {"gates_closed": not (room.get("_gates") as Array).is_empty(), "gates": [],
		"secrets": [], "mspikes_on": int(room.get("_ms_t")) % 2 == 0, "collapse": [],
		"crates": [], "chests": [], "pickups": [], "bombs": []}
	for g in room.get("_gates"):
		if is_instance_valid(g):
			pr.gates.append(_body_rect(g))
	for sw in room.get("_secret_walls"):
		pr.secrets.append({"rect": _body_rect(sw.body) if is_instance_valid(sw.body) else Rect2(sw.center - Vector2(55, 55), Vector2(110, 110)),
			"broken": bool(sw.broken)})
	for ct in room.get("_collapse"):
		pr.collapse.append(str(ct.state))
	for cr in room.get("_crates"):
		if not is_instance_valid(cr.node):
			continue
		var iron := false
		if cr.node.texture:
			iron = cr.node.texture.resource_path.ends_with("crate_iron.png")
		pr.crates.append({"key": "c_%d" % cr.node.get_instance_id(), "pos": cr.pos, "iron": iron})
	for ch in room.get("_chests"):
		if not is_instance_valid(ch.node):
			continue
		pr.chests.append({"key": "k_%d" % ch.node.get_instance_id(), "pos": ch.pos,
			"opened": bool(ch.opened), "rare": bool(ch.get("rare", false))})
	for pk in room.get("_pickups"):
		if is_instance_valid(pk.node):
			pr.pickups.append({"key": "p_%d" % pk.node.get_instance_id(), "pos": pk.node.global_position, "kind": str(pk.kind)})
	for b in room.get("_bombs_active"):
		if not is_instance_valid(b.node):
			continue
		pr.bombs.append({"key": "b_%d" % b.node.get_instance_id(), "pos": b.pos, "fuse": float(b.fuse),
			"radius": float(room.get("BOMB_RADIUS")) if room.get("BOMB_RADIUS") != null else 240.0})
	var ped: Dictionary = room.get("_pedestal")
	if not ped.is_empty():
		pr["pedestal"] = {"center": ped.center, "used": bool(ped.used), "locked": bool(ped.get("locked", false))}
	var alt: Dictionary = room.get("_altar")
	if not alt.is_empty():
		pr["altar"] = {"center": alt.center, "used": bool(alt.used)}
	pr["pads"] = []
	for p in room.get("_pz_pads"):
		pr.pads.append({"rect": p.rect, "color": p.node.color if is_instance_valid(p.node) else p.base.darkened(0.55), "base": p.base})
	if room.get("_has_portal"):
		pr["portal"] = room.get("_portal_center")
	return pr

static func _body_rect(b: Node) -> Rect2:
	if b == null or not is_instance_valid(b):
		return Rect2()
	for cc in b.get_children():
		if cc is CollisionShape2D and cc.shape is RectangleShape2D:
			var sz: Vector2 = cc.shape.size
			return Rect2(b.position - sz * 0.5, sz)
	return Rect2()

## Le rendu NEXT doit-il remplacer l'image ? Phase 0 : solo, salle contenant un boss.
static func boss_present(snap: Dictionary) -> bool:
	for e in snap.entities:
		if e.kind == "boss":
			return true
	return false

# ------------------------------------------------------------------ hub (NEXT Phase 3)
## Le nœud courant est-il le HUB (campement) ? (scène Hub : signal enter_dungeon)
static func is_hub(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_signal("enter_dungeon") and n.get("_statues") != null

## Décor STATIQUE du hub : statues de classe, forgeron, feu de camp, porte du donjon (px).
static func hub_layout(hub: Node) -> Dictionary:
	var lay := {"statues": [], "fire": GameData.ROOM_SIZE * 0.5}
	for st in hub.get("_statues"):
		# Le socle 2D est sous la figurine : centre de pied = haut du rect + 148 px.
		var r: Rect2 = st.rect
		lay.statues.append({"cls": int(st["class"]), "pos": Vector2(r.get_center().x, r.position.y + 148.0)})
	lay["smith"] = (hub.get("_blacksmith_rect") as Rect2).get_center() - Vector2(5, 5)
	lay["door"] = (hub.get("_door_rect") as Rect2).get_center()
	return lay

## État DYNAMIQUE du hub : classe choisie, statue/porte proches, forge ouverte, signature de la
## progression de forge (change à chaque achat -> gerbe d'étincelles).
static func hub_props(hub: Node) -> Dictionary:
	var pr := {"selected": GameData.selected_class, "near_class": -1, "near_door": false,
		"forge_open": bool(hub.get("_forge_open")),
		"forge_sig": hash([GameData.forge_tier, GameData.weapon_mastery, GameData.weapon_rune,
			GameData.forge_extra_relics, GameData.meta_shards])}
	var pl = hub.get("_player")
	if pl != null and is_instance_valid(pl):
		var p: Vector2 = pl.global_position
		for st in hub.get("_statues"):
			if (st.rect as Rect2).has_point(p):
				pr.near_class = int(st["class"])
		pr.near_door = (hub.get("_door_rect") as Rect2).has_point(p)
	return pr

# ------------------------------------------------------------------ coop « donjon partagé » (Phase 4)
const _DIR_NAMES := ["north", "south", "east", "west"]   # SharedWorld.DIR_N/S/E/W

## Le nœud courant est-il le monde coop « donjon partagé » (salle unique reconstruite à chaque porte) ?
## (Le mode coop « énigmes » — salles juxtaposées — a son propre rendu : voir is_puzzle.)
static func is_shared(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.is_in_group("coop_world") \
		and n.get("_doors_open") != null and n.get("_grid") != null and n.get("_pillars") != null

## Décor de la salle coop courante, au MÊME format que room_layout : murs (ouverts devant les
## portes), piliers de couverture (seedés, identiques sur tous les postes), portes.
static func shared_layout(sw: Node) -> Dictionary:
	var s := GameData.ROOM_SIZE
	var t: float = 40.0
	var gap := 160.0
	var g: Vector2i = sw.get("_grid")
	var lay := {"id": hash([sw.get_instance_id(), g.x, g.y]), "walls": [], "pillars": [], "doors": {},
		"spikes": [], "poison": [], "turrets": [], "mspikes": [], "collapse": []}
	var doors: Dictionary = sw.get("_doors")
	var c := s * 0.5
	for dir in doors:
		match int(dir):
			0: lay.doors["north"] = Rect2(c.x - gap * 0.5, 0, gap, t)
			1: lay.doors["south"] = Rect2(c.x - gap * 0.5, s.y - t, gap, t)
			2: lay.doors["east"] = Rect2(s.x - t, c.y - gap * 0.5, t, gap)
			_: lay.doors["west"] = Rect2(0, c.y - gap * 0.5, t, gap)
	# Murs : chaque côté coupé autour de sa porte éventuelle (les portes coop se franchissent par
	# proximité ; l'ouverture rend la sortie lisible, la herse dit si elle est verrouillée).
	for side in _DIR_NAMES:
		var full: Rect2
		match side:
			"north": full = Rect2(0, 0, s.x, t)
			"south": full = Rect2(0, s.y - t, s.x, t)
			"east": full = Rect2(s.x - t, 0, t, s.y)
			_: full = Rect2(0, 0, t, s.y)
		if not lay.doors.has(side):
			lay.walls.append(full)
			continue
		var d: Rect2 = lay.doors[side]
		if side == "north" or side == "south":
			lay.walls.append(Rect2(full.position, Vector2(d.position.x - full.position.x, t)))
			lay.walls.append(Rect2(Vector2(d.end.x, full.position.y), Vector2(full.end.x - d.end.x, t)))
		else:
			lay.walls.append(Rect2(full.position, Vector2(t, d.position.y - full.position.y)))
			lay.walls.append(Rect2(Vector2(full.position.x, d.end.y), Vector2(t, full.end.y - d.end.y)))
	var camp = sw.get("_camp")
	if camp != null and is_instance_valid(camp) and camp.visible:
		lay["camp"] = camp.position
	for p in sw.get("_pillars"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			lay.pillars.append(_body_rect(p))
	_coop_merchant(sw, lay)
	return lay

## Marchand coop de la salle `area` (toute la salle courante par défaut).
static func _coop_merchant(w: Node, lay: Dictionary, area := Rect2()) -> void:
	var node = w.get("_merchant")
	if node == null or not is_instance_valid(node):
		return
	for p in node.list:
		if area.size == Vector2.ZERO or area.has_point(p):
			lay["merchant"] = p

## État dynamique de la salle coop : herses fermées tant que les portes sont verrouillées.
## (Le donjon partagé est épuré : des coffres, mais ni butin au sol ni pièges.)
static func shared_props(sw: Node) -> Dictionary:
	return {"gates_closed": not bool(sw.get("_doors_open")), "gates": [], "secrets": [],
		"mspikes_on": false, "collapse": [], "crates": [], "chests": coop_chests(sw), "pickups": [], "bombs": [], "pads": []}

## Coffres partagés (CoopChests), les mêmes dans les deux modes coop ; `area` : salle affichée (énigmes).
static func coop_chests(w: Node, area := Rect2()) -> Array:
	var out := []
	var node = w.get("_chests")
	if node == null or not is_instance_valid(node):
		return out
	for ch in node.list:
		if is_instance_valid(ch.node) and (area.size == Vector2.ZERO or area.has_point(ch.pos)):
			out.append({"key": "k_%d" % ch.node.get_instance_id(), "pos": ch.pos, "opened": bool(ch.opened), "rare": bool(ch.rare)})
	return out

# ------------------------------------------------------------------ coop « énigmes » (CoopWorld)
## Le nœud courant est-il le monde coop « énigmes » ? (une salle par joueur, juxtaposées en x,
## + la salle de boss commune à l'indice n ; leviers / herses / clés / zones d'arrivée)
static func is_puzzle(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.is_in_group("coop_world") \
		and n.get("_levers") != null and n.get("_goals") != null and n.get("_n") != null

## Salle (indice) où se trouve le héros LOCAL : c'est celle que ce poste affiche (comme la caméra
## 2D qui le suit). 0 tant qu'il n'est pas encore apparu.
static func puzzle_room(cw: Node) -> int:
	var n: int = int(cw.get("_n"))
	for p in cw.get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			return clampi(GameData.room_index_at(p.global_position.x), 0, n)
	return 0

## Rectangle (px, coordonnées MONDE) de la salle i.
static func puzzle_rect(i: int) -> Rect2:
	return Rect2(GameData.room_origin(i), GameData.ROOM_SIZE)

## Décor STATIQUE de la salle i, au format room_layout (coordonnées monde) + éléments d'énigme.
## Salle de boss (i == n) : salle nue.
static func puzzle_layout(cw: Node, i: int) -> Dictionary:
	var r := puzzle_rect(i)
	var o := r.position
	var s := r.size
	var t := 40.0
	var lay := {"id": hash([cw.get_instance_id(), i]), "walls": [
			Rect2(o, Vector2(s.x, t)), Rect2(o + Vector2(0, s.y - t), Vector2(s.x, t)),
			Rect2(o, Vector2(t, s.y)), Rect2(o + Vector2(s.x - t, 0), Vector2(t, s.y))],
		"pillars": [], "doors": {}, "spikes": [], "poison": [], "turrets": [], "mspikes": [], "collapse": []}
	var n: int = int(cw.get("_n"))
	if i < 0 or i >= n:
		return lay
	var pz := {"levers": [], "gates": [], "goal": cw.get("_goals")[i], "deps": [], "lever_cols": [], "gate_cols": [], "gate_names": []}
	for lv in cw.get("_levers")[i]:
		pz.levers.append(lv.center)
		pz.lever_cols.append(lv.visual.get("color") if lv.visual.get("color") != null else Color(0.95, 0.25, 0.2))   # (PB7) couleur de paire
	for k in (cw.get("_gates")[i] as Array).size():
		var gv = cw.get("_gates")[i][k].visual
		pz.gates.append(Rect2(gv.position, gv.size))
		pz.deps.append(int(cw.call("_dep_room", i, k)))
		pz.gate_cols.append(gv.get("color") if gv.get("color") != null else Color(0.85, 0.2, 0.2))
		pz.gate_names.append(str(cw.call("_room_player_name", int(cw.call("_dep_room", i, k)))) if cw.has_method("_room_player_name") and n > 1 else "")   # seul : pas de nom
	var kn = cw.get("_keys")[i].node
	pz["key"] = kn.position if is_instance_valid(kn) else o + s * 0.5
	lay["puzzle"] = pz
	_coop_merchant(cw, lay, r)
	return lay

## État DYNAMIQUE (chaque image) : leviers tirés, herses ouvertes, clé ramassée.
static func puzzle_props(cw: Node, i: int) -> Dictionary:
	var pr := {"gates_closed": false, "gates": [], "secrets": [], "mspikes_on": false, "collapse": [],
		"crates": [], "chests": coop_chests(cw, puzzle_rect(i)), "pickups": [], "bombs": [], "pads": []}
	var n: int = int(cw.get("_n"))
	if i < 0 or i >= n:
		return pr
	var pz := {"pulled": [], "open": [], "key": bool(cw.get("_keys")[i].collected)}
	for lv in cw.get("_levers")[i]:
		pz.pulled.append(bool(lv.pulled))
	for g in cw.get("_gates")[i]:
		pz.open.append(bool(g.open))
	pr["puzzle"] = pz
	return pr
