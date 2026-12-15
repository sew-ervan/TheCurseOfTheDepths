extends SceneTree
## DÉCOMPTE des appels de dessin de NEXT, par famille (fenêtre réelle, hors écran, sans --headless) :
##   Godot --path . --position -8000,-8000 --resolution 1280x720 --script tools/bench_draws.gd -- <monde 0-6> [profil 0-3] [capture.png]
## Variables : TRIS=1 compte les triangles au lieu des appels ; GRAINE (7) pour changer de salle, EVENT (« elite_pack »...) pour un événement, PIEGES=1 pour la salle la plus piégée.
## La salle est figée puis chaque famille masquée à son tour : l'écart est son coût, image et ombres à part.
var _vp: RID

var _sd := int(OS.get_environment("GRAINE")) if OS.get_environment("GRAINE") != "" else 7

func _count() -> Vector2i:
	for i in 4:
		await process_frame
	var what := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME if OS.get_environment("TRIS") != "" else RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var f := func(t): return RenderingServer.viewport_get_render_info(_vp, t, what)
	return Vector2i(f.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE), f.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW))

func _meshes(n: Node) -> Array:
	return n.find_children("*", "GeometryInstance3D", true, false) + ([n] if n is GeometryInstance3D else [])

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.render_mode = 1
	var q := int(a[1]) if a.size() > 1 else 2
	gd.next_quality = q
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = Vector2i(1280, 720)
	seed(_sd)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	main._dev_cfg["world"] = int(a[0])
	main._dev_cfg["class"] = 0
	seed(_sd)
	main._dev_launch(false, false)
	for i in 10:
		await process_frame
	var w = main._current
	var best: Dictionary = {}
	var most := -1
	for r in w._world:
		if int(r.type) != 0 or r.get("cleared", false):
			continue
		if OS.get_environment("EVENT") != "":
			r["event"] = OS.get_environment("EVENT")
		var traps := 0
		if OS.get_environment("PIEGES") == "1":
			seed(_sd)
			w._load_room(Vector2i(r.gx, r.gy), gd.ROOM_SIZE * 0.5)
			await process_frame
			traps = w._room._spikes.size() + w._room._moving_spikes.size()
		if traps > most:
			most = traps
			best = r
		if OS.get_environment("PIEGES") != "1":
			break
	seed(_sd)
	w._load_room(Vector2i(best.gx, best.gy), gd.ROOM_SIZE * 0.5)
	for i in 70:
		w._player._invincible_t = 1.0
		await process_frame
	var stage = main.find_children("*", "", true, false).filter(func(c): return c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"))[0]
	main.process_mode = Node.PROCESS_MODE_DISABLED      # tout se fige, le rendu continue
	_vp = stage._vp.get_viewport_rid()
	var all: Vector2i = await _count()
	print("MONDE %s profil %d : total %d = image %d + ombres %d" % [a[0], q, all.x + all.y, all.x, all.y])
	if a.size() > 2:
		get_root().get_texture().get_image().save_png(a[2])
	var fam := {"acteurs": stage._actors.values(), "salle (NextRoom)": [stage._room3d]}
	for c in stage._root3d.get_children():
		if c in stage._actors.values() or c == stage._room3d or not (c is Node3D) or c is Camera3D:
			continue
		var k: String = "autres " + (str(c.name).rstrip("0123456789@").lstrip("@") if _meshes(c).size() > 0 or c is Light3D else "")
		fam.get_or_add(k, []).append(c)
	for k in fam:
		var vis: Array = fam[k].filter(func(n): return is_instance_valid(n) and n is Node3D and n.visible)
		for n in vis:
			n.visible = false
		var c: Vector2i = await _count()
		for n in vis:
			if is_instance_valid(n):      # un effet peut s'être libéré pendant la mesure
				n.visible = true
		if all != c:
			print("  %-34s image %4d  ombres %4d  (%d nœuds)" % [k, all.x - c.x, all.y - c.y, vis.size()])
	if OS.get_environment("TRIS") != "":     # triangles : chaque enfant direct de la salle masqué à son tour
		var cost := []
		for ch in stage._room3d.get_children():
			if not (ch is Node3D) or not ch.visible:
				continue
			ch.visible = false
			var c2: Vector2i = await _count()
			ch.visible = true
			var m2: Mesh = ch.mesh if ch is MeshInstance3D else (ch.multimesh.mesh if ch is MultiMeshInstance3D and ch.multimesh else null)
			cost.append([all.x - c2.x + all.y - c2.y, "%s %s %d enfants" % [ch.get_class(), m2.get_class() if m2 else "", ch.get_child_count()]])
		cost.sort_custom(func(x, y): return x[0] > y[0])
		for e in cost.slice(0, 6):
			print("    tris %7d  %s" % e)
		# Triangles calculés depuis les maillages (instances comprises), par chemin de nœud sans numéros
		var st := {}
		for g in _meshes(stage._room3d):
			if not g.is_visible_in_tree():
				continue
			var mm: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
			if mm == null:
				continue
			var t := 0
			for si in mm.get_surface_count():
				var arr := mm.surface_get_arrays(si)
				var idx = arr[Mesh.ARRAY_INDEX]
				t += (idx.size() if idx != null and idx.size() > 0 else arr[Mesh.ARRAY_VERTEX].size()) / 3
			if g is MultiMeshInstance3D:
				t *= g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
			var key := "%s %s %s" % [g.get_parent().name.rstrip("0123456789@"), g.name.rstrip("0123456789@"), mm.resource_path.get_file()]
			st[key] = int(st.get(key, 0)) + t
			if t > 100000:          # maillage fusionné énorme : ses surfaces et leur poids
				var info := []
				for si in mm.get_surface_count():
					var sm: Material = mm.surface_get_material(si)
					var ia = mm.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
					info.append("%s:%d" % [sm.get_meta("grain", "?") if sm else "-", (ia.size() if ia else 0) / 3])
				print("    gros  %d tris, pivot %s %s : %s" % [t, g.get_parent().position, g.get_parent().get_meta("what", ""), " ".join(info)])
		var sk := st.keys()
		sk.sort_custom(func(x, y): return st[x] > st[y])
		for k in sk.slice(0, 14):
			print("    maill %7d  %s" % [st[k], k])
	# Détail de la salle et des acteurs : qui pèse, par enfant direct, regroupé par forme.
	var det := {}
	for n in _meshes(stage._room3d):
		var key := "%s" % n.get_class()
		var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		var mat: Material = n.material_override
		if m:
			key += " %s x%d %s" % [m.get_class(), m.get_surface_count(), mat.get_meta("grain", "?") if mat else "(propre)"]
		var p: Node = n.get_parent()
		key += " < " + ("racine" if p == stage._room3d else "pivot")
		det[key] = int(det.get(key, 0)) + (m.get_surface_count() if m and mat == null else 1) * (2 if mat and mat.next_pass else 1)
	var ks := det.keys()
	ks.sort_custom(func(x, y): return det[x] > det[y])
	for k in ks.slice(0, 16):
		print("    salle %4d  %s" % [det[k], k])
	for ac in stage._actors.values():
		var s := 0
		var nm := 0
		for n in _meshes(ac):
			if n is MeshInstance3D and n.mesh and n.is_visible_in_tree():
				nm += 1
				for i in n.mesh.get_surface_count():
					var mt: Material = n.get_active_material(i)
					s += 2 if mt and mt.next_pass else 1
		print("    acteur %-7s %3d maillages, %3d appels hors ombres" % [ac.kind, nm, s])
	quit()
