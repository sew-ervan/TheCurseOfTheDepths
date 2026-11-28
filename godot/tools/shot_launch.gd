extends SceneTree
## Capture ce que le jeu REND réellement pendant le lancement (diagnostic « pas d'affichage »).
## Pilote le flux menu->gameplay via les vrais boutons, puis enregistre le viewport en PNG à
## plusieurs étapes. À lancer SANS --headless (rendu actif) :
##   Godot --path . --script tools/shot_launch.gd
## Les PNG sont écrits dans user:// (voir chemins imprimés).

var _main: Node
var _step := 0
var _frames := 0
var _out := ""

func _initialize() -> void:
	_out = OS.get_user_data_dir()
	var ps := load("res://scenes/Main.tscn")
	_main = ps.instantiate()
	get_root().add_child(_main)

func _find_button(n: Node, txt: String) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).text == txt:
			return c
		var r := _find_button(c, txt)
		if r != null: return r
	return null

func _press(txt: String) -> bool:
	var ui = _main.get("_ui")
	if ui == null or not is_instance_valid(ui): return false
	var b := _find_button(ui, txt)
	if b == null: return false
	b.emit_signal("pressed")
	return true

func _shot(name: String) -> void:
	var img := get_root().get_texture().get_image()
	var path := "%s/shot_%s.png" % [_out, name]
	img.save_png(path)
	print("[SHOT] %s  (state=%s)" % [path, str(_main.get("_state"))])

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 20:
		return false
	_frames = 0
	var gd = get_root().get_node("GameData")
	match _step:
		0: _shot("1_menu")
		1: _press(gd.L("play"))
		2: _press(gd.L("new_game"))     # menu catégorisé (P1) : Jouer -> Nouvelle partie -> Difficulté
		3: _shot("2_difficulty")
		4: _press(gd.L("normal"))
		5:
			_shot("3_hub")
			# Variantes de diagnostic d'éclairage (via arguments) appliquées AVANT le donjon.
			var args := OS.get_cmdline_args()
			if "--bright" in args:
				gd.dark_lighting = false            # ambiant = blanc (pas de modulate sombre)
			if "--noshader" in args:
				gd.shaders_enabled = false          # pas de WorldEnvironment/HDR
			if "--notorch" in args:
				gd.dynamic_lights = false
			if "--defaults" in args:              # config PAR DÉFAUT du joueur
				gd.shaders_enabled = true
				gd.dark_lighting = true
				gd.dynamic_lights = true
				gd.brightness = 100.0
			if "--abyss" in args:                 # force le biome ABYSSE (7e monde) pour test
				gd.loop_count = 6
			if "--w2" in args:                    # force le monde 2 (Enfer) — biome sombre du joueur
				gd.loop_count = 2
			print("[DIAG] dark=%s shaders=%s torch=%s bright=%s" % [gd.dark_lighting, gd.shaders_enabled, gd.dynamic_lights, gd.brightness])
		6:
			var hub = _main.get("_current")
			if hub != null and hub.has_signal("enter_dungeon"):
				hub.emit_signal("enter_dungeon")
		7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24: pass   # ~6 s : fondu + intro passés
		25: _shot("4_dungeon")
		26:
			print("DONE")
			quit()
			return true
	_step += 1
	return false
