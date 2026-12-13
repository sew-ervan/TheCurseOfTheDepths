extends SceneTree
## Interface NEXT (étape 8), headless, disque verrouillé :
##  - textes du monde (garde, or ramassé, énigme…) rendus par la couche 3D, sans doubler les chiffres de dégâts ;
##  - nom du lieu et message bref hors du héros (centre de l'écran), empilés sous l'encart d'effet sans se toucher ;
##  - un message récent n'est pas effacé par la minuterie du précédent ;
##  - chaque élite a sa couronne entière et son cercle au sol, à sa taille ; un monstre ordinaire n'en a pas.
var _fails := 0

func _check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok" if ok else "[KO]", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.render_mode = 1
	gd.language = 0
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 20:
		await process_frame
	var w = main._current
	_check("rendu 3D actif", gd.next_active)
	if w == null or not gd.next_active:
		print("FAILS: %d" % (_fails + 1))
		quit()
		return
	# --- textes du monde
	var at: Vector2 = w._player.global_position
	var has_list: bool = gd.get("next_texts") != null
	_check("textes du monde transmis à la 3D", has_list)
	if has_list:
		gd.next_texts.clear()
		for t in ["12", "34 !", "-8"]:
			gd.spawn_floating_text(w, at, t)
		_check("chiffres de dégâts non doublés", gd.next_texts.is_empty())
		for t in ["+5", "PARFAIT", "Bloqué -12"]:
			gd.spawn_floating_text(w, at, t)
		_check("or, parade et blocage transmis", gd.next_texts.size() == 3)
		for i in 60:
			gd.spawn_floating_text(w, at, "x")
		_check("liste bornée", gd.next_texts.size() <= 24)
	# --- disposition des messages
	var hud = w._hud
	for vs in [Vector2(1280, 720), Vector2(960, 540), Vector2(2400, 1080)]:
		hud.size = vs
		await process_frame
		hud.show_location("Couloir des Caves")
		if not hud.has_method("location_rect"):
			_check("nom du lieu mesurable", false)
			break
		var hero := Rect2(vs * Vector2(0.44, 0.41), vs * Vector2(0.12, 0.2))
		for fx in ["", "gilded"]:
			gd.rfx.end()
			if fx != "":
				gd.rfx.begin(fx)
			var loc: Rect2 = hud.location_rect()
			var card: Rect2 = hud.room_fx_rect()
			var tag := "%dx%d %s" % [vs.x, vs.y, fx]
			_check("lieu hors du héros " + tag, not loc.intersects(hero))
			_check("lieu sous l'encart " + tag, fx == "" or loc.position.y >= card.end.y)
			_check("message sous l'encart " + tag, fx == "" or hud.message_top() >= card.end.y)
			var col: Control = w._obj_label.get_parent()
			_check("message sous l'objectif " + tag, hud.message_top() >= col.position.y + col.get_combined_minimum_size().y)
			_check("lieu sous le message " + tag, loc.position.y >= hud.message_top() + 30.0)
	gd.rfx.end()
	# La 2D a un panneau de vie en haut : l'objectif y descend, la pile doit suivre.
	gd.next_active = false
	hud.size = Vector2(1280, 720)
	await process_frame
	var c2: Control = w._obj_label.get_parent()
	c2.position.y = 12.0 + hud.panel_height()
	_check("2D : message sous l'objectif", hud.message_top() >= c2.position.y + c2.get_combined_minimum_size().y)
	gd.next_active = true
	# --- message récent gardé
	w._toast("un")
	await create_timer(1.4).timeout
	w._toast("deux")
	await create_timer(1.2).timeout
	_check("le second message reste affiché", w._toast_label.visible and w._toast_label.text == "deux")
	await create_timer(1.4).timeout
	_check("puis disparaît", not w._toast_label.visible)
	# --- élites
	var A = load("res://scripts/next/NextActor.gd")
	for t in 8:
		for e in [true, false]:
			var a = A.create({"kind": "enemy", "key": "t", "type": t, "elite": e, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 10})
			var crown = a.find_child("EliteCrown", true, false)
			var ring = a.find_child("EliteRing", true, false)
			if e:
				_check("type %d élite : couronne et cercle" % t, crown != null and ring != null and crown.get_child_count() > 0)
				get_root().add_child(a)
				for k in 5:
					a.apply({"kind": "enemy", "key": "t", "type": t, "elite": true, "pos": Vector2.ZERO, "look": Vector2(0, 1), "hp": 1.0, "hpv": 10}, 0.016)
			else:
				_check("type %d ordinaire : ni l'un ni l'autre" % t, crown == null and ring == null)
			a.free()
	print("FAILS: %d" % _fails)
	quit()
