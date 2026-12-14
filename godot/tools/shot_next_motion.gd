extends SceneTree
## Bande d'images des animations NEXT : une ligne par modèle, une colonne par instant (non headless) :
##   Godot --path . --fixed-fps 60 --position -8000,-8000 --resolution 640x640 --script tools/shot_next_motion.gd -- <sortie.png> <heroes|foes|bosses> <geste> [numéros séparés par des virgules]
## Gestes : marche, recul, cote, coup0, coup1, coup2, tir, attaque (monstres), recu, esquive, garde, repos, ou le nom d'une attaque de boss.
## L'animation est jouée pas à pas par `apply()` comme en jeu : on voit l'enchaînement réel, pas une pose figée.
## FACE=1 : vu de face au lieu de trois quarts. DOS=1 : vu de dos (capes). ARME=n : arme trouvée. FORME=n : forme du boss.
const DT := 1.0 / 60.0
const CELL := 300

func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var mode: String = args[1]
	var act: String = args[2]
	var ids := []
	if args.size() > 3:
		for s in args[3].split(","):
			ids.append(int(s))
	else:
		ids = range({"heroes": 6, "foes": 8, "bosses": 7}[mode])
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	for c in get_root().get_children():
		if c is CanvasLayer:
			c.visible = false
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.3, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.68, 0.74)
	env.ambient_light_energy = 0.8
	load("res://scripts/next/NextBiome.gd").reflect(env, Color(0.12, 0.12, 0.16), Color(1.0, 0.93, 0.82), Color(1.0, 0.6, 0.3))
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.42, 0.45)
	fl.material_override = fm
	root.add_child(fl)
	var cam := Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	cam.current = true
	var A = load("res://scripts/next/NextActor.gd")
	var kind: String = {"heroes": "player", "foes": "enemy", "bosses": "boss"}[mode]
	var look := Vector2(0, 1) if OS.get_environment("FACE") != "" else Vector2(0.3, -1).normalized() if OS.get_environment("DOS") != "" else Vector2(1, 0.55).normalized()
	var sheet: Image = null
	for r in ids.size():
		var i: int = ids[r]
		var e := {"kind": kind, "key": str(i), "world": i, "type": i, "cls": i, "weapon": int(OS.get_environment("ARME")), "shield": 1 if act == "garde" else 0,
			"threat": 100.0 if kind == "player" else 9999.0, "hp": 1.0, "hpv": 100, "maxhp": 100, "pos": Vector2.ZERO, "look": look,
			"form": maxi(1, int(OS.get_environment("FORME"))), "atk_n": 0, "atk_len": 0.6, "shot_len": 0.7, "act_n": 0, "act": ""}
		var a = A.create(e)
		root.add_child(a)
		for f in 90 if e.form == 1 else 240:         # installation, regard tourné
			a.apply(e, DT)
		var vel := Vector2.ZERO
		match act:
			"marche": vel = look * 210.0
			"recul": vel = -look * 180.0
			"cote": vel = look.orthogonal() * 180.0
			"esquive": vel = look * 620.0
		if vel != Vector2.ZERO and act != "esquive":
			for f in 60:
				e.pos += vel * DT
				if act != "marche":                  # recul et pas chassés : le héros vise ailleurs
					a._aim = look
					a._aim_t = 0.3
				a.apply(e, DT)
		var dur := 0.62
		match act:
			"coup0", "coup1", "coup2":
				a._combo = int(act.right(1))
				e.atk_n = 1
			"tir":
				a.strike(look)
				dur = 0.72
			"attaque":
				e.tele = true
				dur = 0.85
			"recu":
				e.hpv = 75
				e.hit_dir = Vector3(-look.x, 0, -look.y)
				dur = 0.4
			"garde": e.block = true
			"esquive":
				e.dashing = true
				dur = 0.5
			"repos": dur = 2.4
			"marche", "recul", "cote": dur = 0.6
			_:
				e.act = act
				e.act_n = 1
				e.act_dir = look * 100.0
				if act == "charge":                 # la simulation déplace le boss pendant sa ruée
					vel = look * 420.0
				a.apply(e, DT)
				dur = float(a._move.get("dur", 0.6)) if a._act_t > 0.0 else 0.65
		var cols := 8
		if sheet == null:
			sheet = Image.create(CELL * cols, CELL * ids.size(), false, Image.FORMAT_RGB8)
		var step := maxi(1, roundi(dur / DT / cols))
		var h: float = maxf(a._height * a.scale.y, 1.2)
		for c in cols:
			for f in step:
				var n := c * step + f
				if act == "attaque":
					e.tele = n * DT < 0.4               # comme Enemy.gd : préparation 0,4 s, fenêtre d'attaque 0,55 s
					e.attacking = n * DT < 0.55
				elif act == "esquive" and n * DT > 0.2:
					e.dashing = false
					vel = Vector2.ZERO
				elif act == "garde" and n == 18:
					e.block_n = 1
					e.block_kind = 1
				e.pos += vel * DT
				if act in ["recul", "cote"]:
					a._aim = look
					a._aim_t = 0.3
				a.apply(e, DT)
				await process_frame                  # avec --fixed-fps 60, les effets avancent au même pas
			var at: Vector3 = a.global_position + Vector3(0, h * 0.5, 0)
			cam.global_position = at + Vector3(0, h * 1.15, h * 2.9)
			cam.look_at(at)
			for f in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := get_root().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var s := mini(im.get_width(), im.get_height())
			im = im.get_region(Rect2i((im.get_width() - s) / 2, (im.get_height() - s) / 2, s, s))
			im.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, CELL, CELL), Vector2i(c, r) * CELL)
		a.free()
	sheet.save_png(out)
	print("OK ", out)
	quit()
