extends SceneTree
## Sculpture des modèles NEXT, en deux temps (à relancer après toute modification d'un modèle) :
##   Godot --headless --path . --script tools/next_sculpt/export.gd -- dump <parts.json>
##   node tools/next_sculpt/sculpt.js <parts.json> <meshes.json>
##   Godot --headless --path . --script tools/next_sculpt/export.gd -- pack <meshes.json>
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.next_quality = 2
	if a[0] == "dump":
		var Kit = load("res://scripts/next/NextKit.gd")
		var A = load("res://scripts/next/NextActor.gd")
		Kit.dump_to = []
		var made := 0
		for w in 7:
			A.create({"kind": "boss", "key": "b", "world": w}).free()
		# formes transformées (seules les pièces ajoutées sont nouvelles)
		var Bosses = load("res://scripts/next/NextBosses.gd")
		for w in [3, 4, 5, 6]:
			var b = A.create({"kind": "boss", "key": "b", "world": w})
			for f in range(2, 4 if w >= 5 else 3):
				Bosses.evolve(b, w, f)
			b.free()
		for c in 6:
			var rf = A.create({"kind": "boss", "key": "b", "reflection": true, "rcls": c})
			Bosses.evolve(rf, 7, 2)
			Bosses.evolve(rf, 7, 3)
			rf.free()
		for c in 6:
			for wp in 10:
				A.create({"kind": "player", "key": "p", "cls": c, "weapon": wp}).free()
			for sh in range(1, 7):
				A.create({"kind": "player", "key": "p", "cls": c, "shield": sh}).free()
		for t in 8:
			for e in [false, true]:
				A.create({"kind": "enemy", "key": "e", "type": t, "elite": e}).free()
		var f := FileAccess.open(a[1], FileAccess.WRITE)
		f.store_string(JSON.stringify(Kit.dump_to))
		f.close()
		print("groupes : ", Kit.dump_to.size())
	else:
		var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
		var libs := {}          # une bibliothèque par famille (NextKit._sculpted)
		for sig in src:
			var q: Dictionary = src[sig]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			var p := Marshalls.base64_to_raw(q.p).to_float32_array()
			var n := Marshalls.base64_to_raw(q.n).to_float32_array()
			var c := Marshalls.base64_to_raw(q.c)
			var P := PackedVector3Array()
			var N := PackedVector3Array()
			var C := PackedColorArray()
			for i in range(0, p.size(), 3):
				P.append(Vector3(p[i], p[i + 1], p[i + 2]))
				N.append(Vector3(n[i], n[i + 1], n[i + 2]))
				C.append(Color8(c[i], c[i + 1], c[i + 2]))
			arr[Mesh.ARRAY_VERTEX] = P
			arr[Mesh.ARRAY_NORMAL] = N
			arr[Mesh.ARRAY_COLOR] = C
			arr[Mesh.ARRAY_INDEX] = Marshalls.base64_to_raw(q.i).to_int32_array()
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
			im.generate_lods(25.0, 60.0, [])       # niveaux de détail : choisis par Godot selon la distance
			var done := im.get_mesh()
			for fam in q.f:
				if not libs.has(fam):
					libs[fam] = load("res://scripts/next/NextSculpt.gd").new()
				libs[fam].meshes[sig] = done
		for fam in libs:
			var path := "res://assets/next/sculpt_%s.res" % fam
			print(fam, " : ", error_string(ResourceSaver.save(libs[fam], path, ResourceSaver.FLAG_COMPRESS)), " · ", libs[fam].meshes.size(), " maillages")
	quit()
