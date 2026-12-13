extends SceneTree
## Planche-contact des modèles NEXT (non headless) :
##   Godot --path . --resolution 1280x720 --script tools/shot_next_actors.gd -- <sortie.png> heroes|armes|foes|bosses [instant 0..1 | geste instant | coup instant | tir instant]
## ELITE=1 : monstres en version élite ; GROS_PLAN=1 : un modèle par case.
func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var mode: String = args[1]
	var form := 1
	if mode.begins_with("formes"):          # formes2 | formes3 : boss transformés
		form = int(mode.right(1))
		mode = "bosses"
	var ng := mode == "ng"                  # ng : armes 5-9 ; boucliers | garde : les six boucliers
	var sh := mode in ["boucliers", "garde"]
	var guard := mode == "garde"
	if ng or sh:
		mode = "armes"
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	for c in get_root().get_children():
		if c is CanvasLayer:
			c.visible = false
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.16, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.6)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	load("res://scripts/next/NextBiome.gd").reflect(env, Color(0.12, 0.12, 0.16), Color(1.0, 0.93, 0.82), Color(1.0, 0.6, 0.3))
	root.add_child(load("res://scripts/next/NextBiome.gd").back_light(0))
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.32)
	fl.material_override = fm
	root.add_child(fl)
	var A = load("res://scripts/next/NextActor.gd")
	var n := 7 if mode == "bosses" else (8 if mode == "foes" else 6)
	var gap := 4.6 if mode == "bosses" else 2.0
	var cols := 4 if not mode in ["heroes", "armes"] else 3
	var list := []
	if mode == "tirs":                      # les tirs hostiles, vus de près : 4 lanceurs puis 7 boss et le Reflet
		var k := 0
		for st in [11, 12, 16, 17, 0, 1, 2, 3, 4, 5, 6, 7]:
			var e := {"kind": "proj", "key": str(st), "style": st, "poison": st == 17, "pos": Vector2((k % 4 - 1.5) * 1.5, (k / 4) * 1.4 - 0.8) * 64.0, "dir": Vector2(1, 0.35).normalized()}
			var a = A.create(e)
			root.add_child(a)
			list.append([a, e])
			k += 1
		n = 0
	for i in n:
		var e := {"form": form, "kind": {"bosses": "boss", "foes": "enemy", "heroes": "player", "armes": "player"}[mode], "key": str(i), "elite": OS.get_environment("ELITE") != "", "world": i, "type": i, "cls": i, "weapon": 0 if sh else ((i % 5) + (5 if ng else 0) if mode == "armes" else 0), "shield": i + 1 if sh else 0, "block": guard, "threat": 100.0 if ng else 9999.0,
			"hp": 1.0, "hpv": 100, "pos": Vector2((i % cols - (cols - 1) / 2.0) * gap, (i / cols) * gap * 1.05) * 64.0, "look": Vector2(0.25, 1)}
		var a = A.create(e)
		root.add_child(a)
		list.append([a, e])
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.position = Vector3(0, gap * 1.9, gap * 3.4) if not mode in ["heroes", "armes"] else Vector3(0, 4.2, 6.6)
	cam.look_at(Vector3(0, gap * 0.22, gap * 0.45))
	if mode == "tirs":
		cam.position = Vector3(0, 4.6, 4.4)
		cam.look_at(Vector3(0, 0.6, 0.6))
	cam.current = true
	for f in (40 if form == 1 else 150):
		for q in list:
			if mode in ["heroes", "armes"] and args.size() > 3 and f > 25:     # coup (0-2) ou « tir » <instant>
				if f == 26:
					q[0].hero_act(q[0].HeroMoves.shot(q[0]._style, q[0]._wpn) if args[2] == "tir" else q[0].HeroMoves.melee(q[0]._style, int(args[2])), 1.0)
				q[0]._act_t = float(args[3])
				q[0]._act_hit = f > 38
			elif args.size() > 3 and f > 25:             # geste de boss : <attaque> <instant>
				q[1]["act"] = args[2]
				q[1]["act_n"] = 1
				q[0]._act_n = 1
				if f == 26:
					q[0]._play_act(q[1])
				if q[0]._move.has("keys"):
					q[0]._act_t = float(args[3])
					q[0]._act_hit = true
			elif args.size() == 3 and f > 25:
				q[0]._atk = float(args[2])
				q[0]._struck = true
			q[0].apply(q[1], 0.016)
		await process_frame
	if OS.get_environment("GROS_PLAN") != "":            # chaque modèle seul, de près, en mosaïque
		await _sheet(cam, list, out)
		quit()
		return
	var im := get_root().get_texture().get_image()
	im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	im.save_png(out)
	quit()

func _to_srgb(im: Image) -> void:
	for y in im.get_height():
		for x in im.get_width():
			im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())

## Planche de contrôle avant/après : un acteur par case, cadré à sa taille, les autres cachés.
func _sheet(cam: Camera3D, acts: Array, out: String) -> void:
	var cell := Vector2i(480, 540)
	var cols := mini(acts.size(), 4)
	var sheet := Image.create(cell.x * cols, cell.y * ceili(acts.size() / float(cols)), false, Image.FORMAT_RGB8)
	cam.fov = 30
	for f in 150:                                         # laisse retomber les effets de transformation
		await process_frame
	for i in acts.size():
		for q in acts:
			q[0].visible = q == acts[i]
		var h: float = maxf(acts[i][0]._height * acts[i][0].scale.y, 1.2)
		var at: Vector3 = acts[i][0].global_position + Vector3(0, h * 0.52, 0)
		cam.global_position = at + Vector3(0, h * 1.1, h * 2.5)
		cam.look_at(at)
		for f in 6:
			await process_frame
		var im := get_root().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var w := im.get_height() * cell.x / cell.y
		im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
		im.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	sheet.save_png(out)
