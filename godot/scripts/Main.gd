extends Node
## Orchestrateur / machine à états. Portage de la partie "flux d'écrans" de Game.
## Menu -> Difficulté -> Hub (choix de classe + porte) -> Donjon -> Fin.

const HUB_SCENE := preload("res://scenes/Hub.tscn")
const WORLD_SCENE := preload("res://scenes/World.tscn")
const COOP_SCENE := preload("res://scenes/SharedWorld.tscn")   # coop « donjon partagé » (défaut)
const COOP_PUZZLE_SCENE := preload("res://scenes/CoopWorld.tscn")   # coop « énigmes » (salles croisées)

enum State { MENU, DIFFICULTY, HUB, PLAYING, GAMEOVER, VICTORY, LOBBY }

var _state: int = State.MENU
var _current: Node = null      # hub ou donjon en cours
var _ui: CanvasLayer = null    # écran d'UI courant

func _ready() -> void:
	# ALWAYS : les menus (et la capture de remap manette) doivent répondre même quand
	# l'arbre est en pause (Réglages/Contrôles ouverts depuis la pause en jeu).
	process_mode = Node.PROCESS_MODE_ALWAYS
	NetManager.game_started.connect(_start_coop)
	NetManager.players_changed.connect(_on_players_changed)
	NetManager.connection_failed.connect(_on_net_failed)
	NetManager.host_left.connect(_on_host_left)
	GameData.achievement_unlocked.connect(_on_achievement_unlocked)
	_show_menu()

## Toast de succès (par-dessus tout, même en pause) : bannière qui s'estompe.
func _on_achievement_unlocked(id: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := ColorRect.new()
	panel.color = Color(0.1, 0.09, 0.14, 0.92)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.custom_minimum_size = Vector2(480, 74)
	panel.size = Vector2(480, 74)
	panel.position = Vector2(-240, 24)
	layer.add_child(panel)
	var lbl := Label.new()
	lbl.text = "🏆 %s\n%s" % [GameData.L("ach_unlocked_toast"), GameData.ach_name(id)]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45))
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(lbl)
	add_child(layer)
	GameData.play_sfx("collect")
	var tw := layer.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.8)
	tw.tween_callback(layer.queue_free)

# ------------------------------------------------------------------ transitions
func _clear_current() -> void:
	if _current and is_instance_valid(_current):
		_current.queue_free()
	_current = null

func _clear_ui() -> void:
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null

func _show_menu() -> void:
	_state = State.MENU
	_clear_current()
	get_tree().paused = false
	GameData.play_music("res://assets/sounds/music_menu.ogg", "res://assets/sounds/music_1.ogg")
	var opts: Array = []
	if GameData.has_run():
		opts.append({"text": GameData.L("continue_run"), "cb": _resume_run})
	opts.append({"text": GameData.L("play"), "cb": _show_difficulty})
	opts.append({"text": GameData.L("daily_run"), "cb": _start_daily})
	opts.append({"text": GameData.L("multiplayer"), "cb": _show_multiplayer})
	opts.append({"text": GameData.L("leaderboard"), "cb": _show_leaderboard})
	opts.append({"text": GameData.L("achievements"), "cb": _show_achievements})
	opts.append({"text": GameData.L("settings"), "cb": _show_settings})
	opts.append({"text": GameData.L("credits"), "cb": _show_credits})
	opts.append({"text": GameData.L("quit"), "cb": _confirm_quit})
	_ui = _make_screen("THE CURSE OF THE DEPTHS", opts, true)
	var sub := Label.new()
	sub.text = "%s : %d      %s : %d" % [GameData.L("acc_gold"), GameData.meta_gold, GameData.L("max_loop_lbl"), GameData.max_loop]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.add_theme_font_size_override("font_size", GameData.fs(18))
	sub.add_theme_color_override("font_color", Color(0.75, 0.72, 0.6))
	# Coin bas-droit : boîte à largeur fixe alignée à droite (marge 14 px sur le bord).
	sub.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sub.offset_left = -560
	sub.offset_top = -42
	sub.offset_right = -14
	sub.offset_bottom = -12
	_ui.add_child(sub)

func _show_difficulty() -> void:
	GameData.daily_mode = false        # partie normale (pas la run quotidienne)
	GameData.clear_loadout()           # nouvelle partie : on repart sans stuff hérité
	_state = State.DIFFICULTY
	_ui = _make_screen(GameData.L("difficulty"), [
		{"text": GameData.L("easy"), "cb": func(): _start_hub(GameData.Difficulty.EASY)},
		{"text": GameData.L("normal"), "cb": func(): _start_hub(GameData.Difficulty.MEDIUM)},
		{"text": GameData.L("hard"), "cb": func(): _start_hub(GameData.Difficulty.HARD)},
		{"text": GameData.L("back"), "cb": _show_menu},
	])

func _start_hub(diff: int) -> void:
	GameData.difficulty = diff
	_state = State.HUB
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	GameData.play_music("res://assets/sounds/music_menu.ogg", "res://assets/sounds/music_1.ogg")
	_current = HUB_SCENE.instantiate()
	add_child(_current)
	_current.enter_dungeon.connect(_start_dungeon)
	# Onboarding : au tout premier campement de la sauvegarde.
	if not GameData.tutorial_seen:
		_show_tutorial()

func _start_dungeon() -> void:
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	GameData.clear_run()          # nouvelle partie : on efface l'ancienne sauvegarde
	# Run quotidienne = graine du jour (même donjon pour tous, scoré) ; sinon aléatoire.
	GameData.run_seed = GameData.daily_seed() if GameData.daily_mode else randi()
	GameData.reset_run_stats()
	_current = WORLD_SCENE.instantiate()
	add_child(_current)
	_current.died.connect(_on_died)
	_current.completed.connect(_on_completed)

func _resume_run() -> void:
	var d := GameData.load_run()
	if d.is_empty():
		_show_menu()
		return
	GameData.loop_count = d.get("loop", 0)
	GameData.difficulty = d.get("difficulty", GameData.Difficulty.MEDIUM)
	GameData.selected_class = d.get("class", 0)
	GameData.run_seed = d.get("seed", 0)
	GameData.pending_run = d
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	GameData.reset_run_stats()
	_current = WORLD_SCENE.instantiate()
	add_child(_current)
	_current.died.connect(_on_died)
	_current.completed.connect(_on_completed)

func _on_died() -> void:
	_state = State.GAMEOVER
	GameData.nightmare_mode = false     # une mort met fin à l'affrontement nocturne
	_bank_run()
	GameData.check_achievements()
	GameData.clear_loadout()      # run terminée : le stuff hérité est perdu
	GameData.clear_run()          # partie terminée : plus de reprise
	GameData.play_sfx("gameover")
	GameData.play_music("res://assets/sounds/gameover_music.ogg", "", false)
	if GameData.daily_mode:
		_end_daily(GameData.L("you_died"), Color(0.4, 0.05, 0.05, 0.85))
		return
	get_tree().paused = true
	_ui = _make_screen(GameData.L("you_died"), [
		{"text": GameData.L("return_camp"), "cb": func(): _start_hub(GameData.difficulty)},
		{"text": GameData.L("main_menu"), "cb": _show_menu},
	], false, Color(0.4, 0.05, 0.05, 0.85), _run_stat_lines())

func _on_completed() -> void:
	_state = State.VICTORY
	if _current and _current.has_method("capture_loadout"):
		_current.capture_loadout()   # conserve le stuff pour le monde suivant
	_bank_run()
	GameData.unlock_achievement("boss_slayer")
	GameData.check_achievements()
	GameData.clear_run()          # monde terminé : la reprise repartira du hub
	GameData.play_sfx("victory")
	GameData.play_music("res://assets/sounds/victory_music.ogg", "", false)   # jingle (une fois)
	if GameData.daily_mode:
		_end_daily(GameData.L("world_cleared"), Color(0.1, 0.25, 0.1, 0.85))
		return
	# --- Le Reflet vaincu : fin de l'affrontement nocturne, on reprend la boucle ---
	if GameData.nightmare_mode:
		GameData.nightmare_mode = false
		get_tree().paused = true
		_ui = _make_screen(GameData.L("reflet_cleared"), [
			{"text": GameData.L("continue_next"), "cb": func(): _start_hub(GameData.difficulty)},
			{"text": GameData.L("main_menu"), "cb": _show_menu},
		], false, Color(0.14, 0.09, 0.24, 0.92), _run_stat_lines())
		return
	# Fin de la 1re boucle (dernier monde battu) → bascule dans le monde nocturne du Reflet.
	var end_of_loop: bool = GameData.current_world() == GameData.WORLD_COUNT - 1
	var lines := _run_stat_lines()
	GameData.loop_count += 1
	if end_of_loop:
		get_tree().paused = true
		_ui = _make_screen(GameData.L("reflet_intro_title"), [
			{"text": GameData.L("reflet_enter"), "cb": _start_nightmare},
			{"text": GameData.L("main_menu"), "cb": _show_menu},
		], false, Color(0.1, 0.05, 0.2, 0.92), [GameData.L("reflet_intro_sub")])
		return
	get_tree().paused = true
	_ui = _make_screen(GameData.L("world_cleared"), [
		{"text": GameData.L("continue_next"), "cb": func(): _start_hub(GameData.difficulty)},
		{"text": GameData.L("main_menu"), "cb": _show_menu},
	], false, Color(0.1, 0.25, 0.1, 0.85), lines)

## Démarre l'affrontement nocturne « Le Reflet » (arène unique, boss = le joueur corrompu).
func _start_nightmare() -> void:
	GameData.nightmare_mode = true
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	GameData.clear_run()
	GameData.run_seed = randi()
	GameData.reset_run_stats()
	GameData.play_music("res://assets/sounds/music_boss.ogg", "res://assets/sounds/music_boss.ogg")
	_current = WORLD_SCENE.instantiate()
	add_child(_current)
	_current.died.connect(_on_died)
	_current.completed.connect(_on_completed)

## Fin d'une run quotidienne : calcule le score, l'enregistre s'il bat le record, l'affiche.
func _end_daily(title: String, bg: Color) -> void:
	_state = State.GAMEOVER
	var score := GameData.compute_run_score()
	var is_record := GameData.record_daily(score)
	GameData.unlock_achievement("daily_warrior")
	GameData.check_achievements()
	GameData.daily_mode = false
	var lines := _run_stat_lines()
	lines.append("")
	lines.append("%s : %d" % [GameData.L("score"), score])
	if is_record:
		lines.append(GameData.L("new_record"))
	get_tree().paused = true
	_ui = _make_screen(GameData.L("daily_run") + " — " + title, [
		{"text": GameData.L("leaderboard"), "cb": _show_leaderboard},
		{"text": GameData.L("main_menu"), "cb": _show_menu},
	], false, bg, lines)

## Lignes de l'écran de fin de run à partir de GameData.run_stats.
func _run_stat_lines() -> Array:
	var s := GameData.run_stats
	var world_num := GameData.current_world() + 1
	var tier := int(GameData.loop_count / GameData.WORLD_COUNT)
	var world_txt := "%s %d/%d" % [GameData.L("st_world"), world_num, GameData.WORLD_COUNT]
	if tier > 0:
		world_txt += "  (%s %d)" % [GameData.L("ngplus"), tier]
	var kills_txt := "%s : %d" % [GameData.L("st_kills"), int(s.get("kills", 0))]
	if int(s.get("elites", 0)) > 0:
		kills_txt += "  (%s %d)" % [GameData.L("st_elites"), int(s.get("elites", 0))]
	var lines := [
		"— %s —" % GameData.L("run_summary"),
		world_txt,
		kills_txt,
		"%s : %d" % [GameData.L("st_rooms"), int(s.get("rooms", 0))],
		"%s : %d" % [GameData.L("st_gold"), int(s.get("gold", 0))],
		"%s : %d" % [GameData.L("st_damage"), int(s.get("damage", 0))],
		"%s : %s" % [GameData.L("st_time"), GameData.run_time_str()],
	]
	# Modificateurs NG+ actifs (le cas échéant).
	var mods := GameData.active_ng_mods()
	if not mods.is_empty():
		var names: Array = []
		for m in mods:
			names.append(GameData.ng_mod_label(m))
		lines.append("%s : %s" % [GameData.L("ngplus_active"), ", ".join(names)])
	return lines

func _start_daily() -> void:
	GameData.daily_mode = true
	GameData.clear_loadout()
	_start_hub(GameData.Difficulty.MEDIUM)

## Classement local : meilleurs scores des runs quotidiennes, par date (récent en haut).
## Classement DYNAMIQUE : onglets Amis (toi + amis) / Perso (tes runs) / Quotidien.
## Se rafraîchit à chaque ouverture ; les scores d'amis rencontrés en LAN s'y ajoutent.
var _lb_scope := "friends"
func _show_leaderboard() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("leaderboard"), 14, 660.0)
	var v: VBoxContainer = panel.body
	panel.close.pressed.connect(_show_menu)
	# Onglets de portée.
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	for t in [["friends", "lb_friends"], ["personal", "lb_personal"], ["daily", "lb_daily"]]:
		var tb := Button.new()
		tb.text = ("● " if _lb_scope == t[0] else "") + GameData.L(t[1])
		tb.custom_minimum_size = Vector2(150, 40)
		tb.add_theme_font_size_override("font_size", 20)
		_style_menu_button(tb)
		var sc: String = t[0]
		tb.pressed.connect(func(): _lb_scope = sc; _show_leaderboard())
		tabs.add_child(tb)
	v.add_child(tabs)
	v.add_child(HSeparator.new())
	if _lb_scope == "daily":
		_fill_daily(v)
	else:
		var entries := Social.leaderboard(_lb_scope)
		if entries.is_empty():
			v.add_child(_lb_note(GameData.L("no_scores")))
		else:
			var rank := 1
			for e in entries:
				v.add_child(_lb_row(rank, e))
				rank += 1
		if _lb_scope == "friends" and not Social.steam_available():
			v.add_child(_lb_note(GameData.L("lb_global_soon")))
	var fbtn := Button.new()
	fbtn.text = "👥 " + GameData.L("friends_title")
	fbtn.custom_minimum_size = Vector2(0, 44)
	fbtn.add_theme_font_size_override("font_size", 20)
	_style_menu_button(fbtn)
	fbtn.pressed.connect(_show_friends)
	v.add_child(fbtn)
	_ui = panel.layer

func _lb_row(rank: int, e: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var r := Label.new()
	r.text = "#%d" % rank
	r.custom_minimum_size = Vector2(GameData.fs(48), 0)
	r.add_theme_font_size_override("font_size", GameData.fs(20))
	r.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45) if rank == 1 else (Color(0.82, 0.82, 0.88) if rank <= 3 else Color(0.7, 0.7, 0.78)))
	h.add_child(r)
	var nm := Label.new()
	nm.text = str(e.get("name", "?")) + ("  ⭐" if e.get("me", false) else "")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", GameData.fs(20))
	if e.get("me", false):
		nm.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	h.add_child(nm)
	var lp := Label.new()
	lp.text = "%s %d" % [GameData.L("lb_loop"), int(e.get("loop", 0))]
	lp.add_theme_font_size_override("font_size", GameData.fs(15))
	lp.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	h.add_child(lp)
	var s := Label.new()
	s.text = str(int(e.get("score", 0)))
	s.custom_minimum_size = Vector2(GameData.fs(96), 0)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.add_theme_font_size_override("font_size", GameData.fs(20))
	s.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
	h.add_child(s)
	return h

func _lb_note(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(GameData.fs(600), 0)
	l.add_theme_font_size_override("font_size", GameData.fs(16))
	l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))
	return l

func _fill_daily(v: VBoxContainer) -> void:
	var keys: Array = GameData.daily_scores.keys()
	keys.sort(); keys.reverse(); keys = keys.slice(0, 14)
	var today := GameData.today_key()
	if keys.is_empty():
		v.add_child(_lb_note(GameData.L("no_scores")))
		return
	for k in keys:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var d := Label.new()
		d.text = ("► " if k == today else "") + str(k)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_theme_font_size_override("font_size", GameData.fs(19))
		h.add_child(d)
		var s := Label.new()
		s.text = str(int(GameData.daily_scores[k]))
		s.add_theme_font_size_override("font_size", GameData.fs(19))
		s.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
		h.add_child(s)
		v.add_child(h)

## Écran « Mes amis » : ton code partageable, ton pseudo, ajout par code, liste + suppression.
func _show_friends() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("friends_title"), 14, 680.0)
	var v: VBoxContainer = panel.body
	panel.close.pressed.connect(_show_leaderboard)
	# Ton code d'ami (partageable) + copie.
	var codeh := HBoxContainer.new()
	codeh.add_theme_constant_override("separation", 10)
	var cl := Label.new()
	cl.text = GameData.L("my_code") + " :"
	cl.add_theme_font_size_override("font_size", GameData.fs(18))
	codeh.add_child(cl)
	var code := Label.new()
	code.text = Social.player_code
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.add_theme_font_size_override("font_size", GameData.fs(26))
	code.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	codeh.add_child(code)
	var copy := Button.new()
	copy.text = GameData.L("copy")
	_style_menu_button(copy)
	copy.pressed.connect(func(): DisplayServer.clipboard_set(Social.player_code); copy.text = GameData.L("copied"))
	codeh.add_child(copy)
	v.add_child(codeh)
	# Ton pseudo (éditable).
	var nameh := HBoxContainer.new()
	nameh.add_theme_constant_override("separation", 10)
	var nl := Label.new()
	nl.text = GameData.L("my_name") + " :"
	nl.add_theme_font_size_override("font_size", GameData.fs(18))
	nameh.add_child(nl)
	var ne := LineEdit.new()
	ne.text = Social.player_name
	ne.max_length = 20
	ne.custom_minimum_size = Vector2(GameData.fs(280), 0)
	ne.text_submitted.connect(func(t): Social.set_player_name(t))
	ne.focus_exited.connect(func(): Social.set_player_name(ne.text))
	nameh.add_child(ne)
	v.add_child(nameh)
	v.add_child(_lb_note(GameData.L("friends_hint")))
	v.add_child(HSeparator.new())
	# Ajouter un ami par code.
	var addh := HBoxContainer.new()
	addh.add_theme_constant_override("separation", 8)
	var codee := LineEdit.new()
	codee.placeholder_text = GameData.L("friend_code_ph")
	codee.custom_minimum_size = Vector2(GameData.fs(210), 0)
	addh.add_child(codee)
	var namee := LineEdit.new()
	namee.placeholder_text = GameData.L("friend_name_ph")
	namee.max_length = 20
	namee.custom_minimum_size = Vector2(GameData.fs(180), 0)
	addh.add_child(namee)
	var addb := Button.new()
	addb.text = GameData.L("add")
	_style_menu_button(addb)
	addb.pressed.connect(func():
		if Social.add_friend(codee.text, namee.text):
			_show_friends()
		else:
			codee.text = ""
			codee.placeholder_text = GameData.L("bad_code"))
	addh.add_child(addb)
	v.add_child(addh)
	v.add_child(HSeparator.new())
	# Liste d'amis.
	if Social.friends.is_empty():
		v.add_child(_lb_note(GameData.L("no_friends")))
	else:
		for c in Social.friends:
			var f = Social.friends[c]
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var nm := Label.new()
			nm.text = "%s  (%s)" % [str(f.get("name", c)), c]
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.add_theme_font_size_override("font_size", GameData.fs(18))
			h.add_child(nm)
			var sc := Label.new()
			sc.text = str(int(f.get("score", 0)))
			sc.add_theme_font_size_override("font_size", GameData.fs(18))
			sc.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
			h.add_child(sc)
			var rm := Button.new()
			rm.text = "✕"
			_style_menu_button(rm)
			var cc: String = c
			rm.pressed.connect(func(): Social.remove_friend(cc); _show_friends())
			h.add_child(rm)
			v.add_child(h)
	_ui = panel.layer

## Écran des succès : liste débloqués/verrouillés avec description.
func _show_achievements() -> void:
	var lines: Array = []
	var n_done := 0
	for id in GameData.ACHIEVEMENTS:
		if GameData.has_achievement(id):
			n_done += 1
			lines.append("🏆 %s — %s" % [GameData.ach_name(id), GameData.ach_desc(id)])
		else:
			lines.append("🔒 %s — %s" % [GameData.L("ach_locked"), GameData.ach_desc(id)])
	var title := "%s  (%d/%d)" % [GameData.L("achievements"), n_done, GameData.ACHIEVEMENTS.size()]
	_ui = _make_screen(title, [
		{"text": GameData.L("back"), "cb": _show_menu},
	], false, Color(0.06, 0.05, 0.08, 0.96), lines)

func _unhandled_input(event: InputEvent) -> void:
	if _state == State.PLAYING and event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	if _ui and is_instance_valid(_ui):        # menu ouvert -> fermer/reprendre
		_resume_from_pause()
		return
	# Coop : on ne fige PAS l'arbre (pause locale = désync réseau). Le jeu continue
	# de tourner sous le menu (standard des jeux coop). Solo : vraie pause de l'arbre.
	if not NetManager.active:
		get_tree().paused = true
	_open_pause_menu()

func _resume_from_pause() -> void:
	_clear_ui()
	if not NetManager.active:
		get_tree().paused = false

## Construit le menu pause (réutilisé au retour depuis les Réglages).
func _open_pause_menu() -> void:
	var coop := NetManager.active
	var quit_cb: Callable = _end_coop if coop else _show_menu
	var title := GameData.L("pause") + ("  (coop)" if coop else "")
	var opts: Array = [
		{"text": GameData.L("resume"), "cb": _resume_from_pause},
		{"text": GameData.L("settings"), "cb": func(): _show_settings(_open_pause_menu)},
	]
	# Recommencer la run (solo uniquement : repart au campement de la même difficulté).
	if not coop and not GameData.daily_mode:
		opts.append({"text": GameData.L("restart_run"), "cb": func(): _clear_ui(); get_tree().paused = false; _start_hub(GameData.difficulty)})
	opts.append({"text": GameData.L("main_menu"), "cb": quit_cb})
	_ui = _make_screen(title, opts, false, Color(0, 0, 0, 0.55 if coop else 0.7))

## Onboarding : rappel des commandes. Depuis le jeu (return_cb vide) → met en pause
## et reprend à la fermeture ; depuis les Réglages → revient à l'écran fourni.
func _show_tutorial(return_cb: Callable = Callable()) -> void:
	var from_game := not return_cb.is_valid()
	if from_game:
		get_tree().paused = true
	var lines := [
		GameData.L("tuto_move"),
		GameData.L("tuto_attack"),
		GameData.L("tuto_dash"),
		GameData.L("tuto_interact"),
		"",
		GameData.L("tuto_goal"),
	]
	_ui = _make_screen(GameData.L("tuto_title"), [
		{"text": GameData.L("tuto_got_it"), "cb": func():
			GameData.tutorial_seen = true
			GameData.save_meta()
			if return_cb.is_valid():
				return_cb.call()
			else:
				_clear_ui()
				get_tree().paused = false},
	], false, Color(0.05, 0.05, 0.1, 0.94), lines)

func _bank_run() -> void:
	if _current and _current.has_method("get_run_gold"):
		GameData.add_run_result(_current.get_run_gold(), GameData.loop_count)
	# Classement dynamique (perso + amis) : chaque run terminée y entre.
	Social.record_score(GameData.compute_run_score(), GameData.loop_count, GameData.selected_class)

func _show_credits() -> void:
	_clear_ui()
	var layer := _overlay()
	var v := layer.get_node("Back/V") as VBoxContainer
	var title := Label.new()
	title.text = GameData.L("credits")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	v.add_child(title)
	var body := Label.new()
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 17)
	var txt := "THE CURSE OF THE DEPTHS\n\nConception, code & game design : Ervan34\n\nMusique : mintodog (OpenGameArt.org)\nMoteur : Godot Engine 4.7"
	var f := FileAccess.open("res://assets/CREDITS.txt", FileAccess.READ)
	if f:
		txt = f.get_as_text()
		f.close()
	body.text = txt
	v.add_child(body)
	# Bouton « Licences » (obligation : afficher les licences tierces, dont Godot MIT).
	var lic_btn := Button.new()
	lic_btn.text = GameData.L("licenses")
	lic_btn.custom_minimum_size = Vector2(360, 46)
	lic_btn.add_theme_font_size_override("font_size", 22)
	lic_btn.pressed.connect(_show_licenses)
	v.add_child(lic_btn)
	var back_btn := Button.new()
	back_btn.text = GameData.L("back")
	back_btn.custom_minimum_size = Vector2(360, 50)
	back_btn.add_theme_font_size_override("font_size", 24)
	back_btn.pressed.connect(_show_menu)
	v.add_child(back_btn)
	_ui = layer
	_focus_first(v)

## Écran « Licences » : licences tierces du moteur Godot (obligation MIT/ASSIMP/etc.) +
## attributions du jeu. Texte défilable.
func _show_licenses() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("licenses"), 16, 760.0)
	var v: VBoxContainer = panel.body
	panel.close.pressed.connect(_show_credits)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(GameData.fs(720), 0)
	body.add_theme_font_size_override("font_size", GameData.fs(13))
	body.add_theme_color_override("font_color", Color(0.82, 0.82, 0.88))
	var parts: Array = []
	# Attributions du jeu (crédits complets).
	var f := FileAccess.open("res://assets/CREDITS.txt", FileAccess.READ)
	if f:
		parts.append(f.get_as_text())
		f.close()
	# Licence du moteur Godot + composants tiers (fourni par le moteur → conforme).
	parts.append("\n===== Godot Engine — third-party components =====\n")
	parts.append(Engine.get_license_text())
	body.text = "\n".join(parts)
	v.add_child(body)
	_ui = panel.layer

# ------------------------------------------------------------------ multijoueur (coop LAN)
## Confirmation avant de quitter le jeu (évite les sorties accidentelles, surtout à la manette).
func _confirm_quit() -> void:
	_ui = _make_screen(GameData.L("quit_confirm"), [
		{"text": GameData.L("quit"), "cb": func(): get_tree().quit()},
		{"text": GameData.L("back"), "cb": _show_menu},
	])

## Multijoueur désactivé pour le moment : annoncé comme fonctionnalité à venir.
## (Le flux coop complet reste dans le code — il suffira de rebrancher `_show_multiplayer`
## sur le bouton du menu pour le réactiver.)
func _show_multiplayer_soon() -> void:
	_ui = _make_screen(GameData.L("multiplayer"),
		[{"text": GameData.L("back"), "cb": _show_menu}],
		false, Color(0.06, 0.05, 0.08, 1.0), [GameData.L("coop_soon")])

func _show_multiplayer() -> void:
	_ui = _make_screen(GameData.L("multiplayer"), [
		{"text": GameData.L("host"), "cb": _do_host},
		{"text": GameData.L("join"), "cb": _show_join},
		{"text": GameData.L("back"), "cb": _show_menu},
	])

func _do_host() -> void:
	if NetManager.host_game() == "":
		_show_lobby()

func _show_join() -> void:
	_clear_ui()
	var layer := _overlay()
	var v := layer.get_node("Back/V")
	var title := Label.new()
	title.text = GameData.L("join")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	v.add_child(title)
	var ip := LineEdit.new()
	ip.text = "127.0.0.1"
	ip.custom_minimum_size = Vector2(360, 44)
	ip.add_theme_font_size_override("font_size", 22)
	v.add_child(ip)
	var connect_btn := Button.new()
	connect_btn.text = GameData.L("connect_btn")
	connect_btn.custom_minimum_size = Vector2(360, 50)
	connect_btn.add_theme_font_size_override("font_size", 24)
	connect_btn.pressed.connect(func():
		if NetManager.join_game(ip.text) == "":
			_show_lobby())
	v.add_child(connect_btn)
	var back_btn := Button.new()
	back_btn.text = GameData.L("back")
	back_btn.custom_minimum_size = Vector2(360, 50)
	back_btn.add_theme_font_size_override("font_size", 24)
	back_btn.pressed.connect(func(): NetManager.leave(); _show_multiplayer())
	v.add_child(back_btn)
	_ui = layer
	_focus_first(v)

func _show_lobby() -> void:
	_state = State.LOBBY
	_clear_ui()
	var layer := _overlay()
	var v := layer.get_node("Back/V")
	var title := Label.new()
	title.text = GameData.L("lobby")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	v.add_child(title)
	# Aperçu des skins : UN emplacement par joueur, espacement régulier, reconstruit À CHAQUE
	# refresh sous _ui (queue_free'd par _clear_ui) → aucune superposition ni skin résiduel,
	# quel que soit le nombre de joueurs, les arrivées/départs, les changements de classe.
	var skins := HBoxContainer.new()
	skins.add_theme_constant_override("separation", 18)
	skins.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in NetManager.peers:
		var pr: Dictionary = NetManager.peers[id]
		skins.add_child(_lobby_skin_slot(int(pr.get("class", 0)), String(pr.get("name", "?")), bool(pr.get("ready", false))))
	v.add_child(skins)
	# Choix de classe (5 classes).
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	for i in GameData.CLASS_COUNT:
		var cb := Button.new()
		cb.text = GameData.class_display(i)
		cb.add_theme_font_size_override("font_size", 18)
		cb.pressed.connect(func(): NetManager.set_class(i))
		hb.add_child(cb)
	v.add_child(hb)
	# Prêt.
	var myid := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var my_ready: bool = NetManager.peers.get(myid, {}).get("ready", false)
	var ready_btn := Button.new()
	ready_btn.text = GameData.L("not_ready") if my_ready else GameData.L("ready")
	ready_btn.custom_minimum_size = Vector2(360, 50)
	ready_btn.add_theme_font_size_override("font_size", 24)
	ready_btn.pressed.connect(func(): NetManager.set_ready(not my_ready))
	v.add_child(ready_btn)
	# Option Tir ami (hôte règle, visible par tous).
	if NetManager.is_host:
		var ff := CheckButton.new()
		ff.text = GameData.L("friendly_fire")
		ff.button_pressed = NetManager.friendly_fire
		ff.add_theme_font_size_override("font_size", 22)
		ff.toggled.connect(func(on): NetManager.set_friendly_fire(on))
		v.add_child(ff)
	else:
		var ffl := Label.new()
		ffl.text = "%s : %s" % [GameData.L("friendly_fire"), ("On" if NetManager.friendly_fire else "Off")]
		ffl.add_theme_font_size_override("font_size", 20)
		v.add_child(ffl)
	# Mode coop : Donjon partagé (défaut) ou Énigmes (salles croisées). Réglé par l'hôte.
	var mode_txt: String = GameData.L("coop_mode_shared") if NetManager.coop_mode == 0 else GameData.L("coop_mode_puzzle")
	if NetManager.is_host:
		var mb := Button.new()
		mb.text = "%s : %s" % [GameData.L("coop_mode"), mode_txt]
		mb.custom_minimum_size = Vector2(360, 44)
		mb.add_theme_font_size_override("font_size", 22)
		mb.pressed.connect(func(): NetManager.set_coop_mode(1 - NetManager.coop_mode))
		v.add_child(mb)
	else:
		var ml := Label.new()
		ml.text = "%s : %s" % [GameData.L("coop_mode"), mode_txt]
		ml.add_theme_font_size_override("font_size", 20)
		v.add_child(ml)
	# Démarrer (hôte seulement).
	if NetManager.is_host:
		var start_btn := Button.new()
		start_btn.custom_minimum_size = Vector2(360, 50)
		start_btn.add_theme_font_size_override("font_size", 24)
		if NetManager.all_ready():
			start_btn.text = GameData.L("start")
			start_btn.pressed.connect(func(): NetManager.start_game())
		else:
			start_btn.text = GameData.L("waiting_ready")
			start_btn.disabled = true
		v.add_child(start_btn)
	var leave_btn := Button.new()
	leave_btn.text = GameData.L("leave_lobby")
	leave_btn.custom_minimum_size = Vector2(360, 46)
	leave_btn.add_theme_font_size_override("font_size", 22)
	leave_btn.pressed.connect(func(): NetManager.leave(); _show_menu())
	v.add_child(leave_btn)
	_ui = layer
	_focus_first(v)

## Un emplacement d'aperçu de skin (anim de classe dessinée + nom + état), de taille fixe.
## L'AnimatedSprite2D est enfant d'un Control dimensionné → placé par le HBox (emplacement
## propre, espacement régulier), et libéré avec l'UI (pas de résidu au refresh/changement).
func _lobby_skin_slot(class_idx: int, pname: String, ready: bool) -> Control:
	var slot := VBoxContainer.new()
	slot.custom_minimum_size = Vector2(150, 168)
	var box := Control.new()
	box.custom_minimum_size = Vector2(150, 118)
	var set_name := GameData.class_char_set(class_idx)
	if GameData.hd_characters and GameData.has_char_set(set_name):
		var frames := GameData.build_char_frames(set_name)
		if frames != null:
			var a := AnimatedSprite2D.new()
			a.sprite_frames = frames
			a.animation = "idle"
			a.play("idle")
			a.centered = false
			var ft := frames.get_frame_texture("idle", 0)
			# Normalisation sur la BOÎTE ENGLOBANTE OPAQUE (les cellules ont des marges variables) :
			# chaque classe remplit ~112 px de haut, boîte centrée en x, pieds posés en bas de la zone.
			if ft != null:
				var img := ft.get_image()
				var used := img.get_used_rect()
				var bh := maxf(1.0, float(used.size.y))
				var sc := 112.0 / bh
				a.scale = Vector2(sc, sc)
				a.position = Vector2(
					75.0 - (float(used.position.x) + float(used.size.x) * 0.5) * sc,
					112.0 - float(used.position.y + used.size.y) * sc)
			box.add_child(a)
	slot.add_child(box)
	var nl := Label.new()
	nl.text = "%s%s" % [pname, (" ✔" if ready else " …")]
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.add_theme_font_size_override("font_size", 18)
	slot.add_child(nl)
	var cl := Label.new()
	cl.text = GameData.class_display(class_idx)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 15)
	cl.add_theme_color_override("font_color", Color(0.75, 0.72, 0.6))
	slot.add_child(cl)
	return slot

func _on_players_changed() -> void:
	if _state == State.LOBBY:
		_show_lobby()

func _on_net_failed() -> void:
	_show_menu()

## L'hôte a quitté en cours de partie : on nettoie et on affiche un message dédié.
func _on_host_left() -> void:
	_state = State.MENU
	_clear_current()
	get_tree().paused = false
	_ui = _make_screen(GameData.L("host_left_title"), [
		{"text": GameData.L("main_menu"), "cb": _show_menu},
	], false, Color(0.25, 0.1, 0.1, 0.9))

func _start_coop() -> void:
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	# Route vers le mode choisi par l'hôte (synchronisé) : partagé ou énigmes.
	var scene := COOP_PUZZLE_SCENE if NetManager.coop_mode == 1 else COOP_SCENE
	_current = scene.instantiate()
	_current.session_ended.connect(_end_coop)
	add_child(_current)

func _end_coop() -> void:
	NetManager.leave()
	_show_menu()

## Base d'overlay plein écran (fond + VBox centré) pour les écrans construits à la main.
func _overlay() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	# CenterContainer plein écran → contenu réellement centré (nommé "Back" pour
	# rester compatible avec les appelants qui font get_node("Back/V")).
	var back := CenterContainer.new()
	back.name = "Back"
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var v := VBoxContainer.new()
	v.name = "V"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	back.add_child(v)
	add_child(layer)
	return layer

# ------------------------------------------------------------------ réglages
var _settings_return: Callable = Callable()
var _settings_tab: int = 0     # 0=Vidéo  1=Audio  2=Gameplay (comme la version SFML)

func _show_settings(return_cb: Callable = Callable()) -> void:
	# Cible de retour : fournie par l'appelant (ex. menu pause), sinon menu principal.
	if return_cb.is_valid():
		_settings_return = return_cb
	elif not _settings_return.is_valid():
		_settings_return = _show_menu
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("settings"), 11, 640.0)
	var layer: CanvasLayer = panel.layer
	var v: VBoxContainer = panel.body
	# --- Barre d'onglets Vidéo / Audio / Jeu ---
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	var tab_names := [GameData.L("tab_video"), GameData.L("tab_audio"), GameData.L("tab_gameplay")]
	for i in 3:
		var tb := Button.new()
		tb.text = ("● " if i == _settings_tab else "") + tab_names[i]
		tb.custom_minimum_size = Vector2(160, 44)
		tb.add_theme_font_size_override("font_size", 22)
		_style_menu_button(tb)
		var idx := i
		tb.pressed.connect(func(): _settings_tab = idx; _show_settings())
		tabs.add_child(tb)
	v.add_child(tabs)
	var sep := Control.new(); sep.custom_minimum_size = Vector2(0, 8); v.add_child(sep)

	match _settings_tab:
		1:   # ---------------- AUDIO ----------------
			v.add_child(_slider_row(GameData.L("music"), GameData.music_volume,
				func(val): GameData.music_volume = val; GameData.apply_audio_volumes()))
			v.add_child(_slider_row(GameData.L("sfx"), GameData.sfx_volume,
				func(val): GameData.sfx_volume = val; GameData.apply_audio_volumes()))
		2:   # ---------------- GAMEPLAY ----------------
			v.add_child(_opt_dropdown(GameData.L("language"), ["Français", "English"],
				(1 if GameData.language == GameData.Language.EN else 0),
				func(idx): GameData.language = GameData.Language.EN if idx == 1 else GameData.Language.FR; call_deferred("_show_settings")))
			v.add_child(_opt_toggle(GameData.L("opt_shake"), GameData.screen_shake,
				func(): GameData.screen_shake = not GameData.screen_shake))
			v.add_child(_opt_toggle(GameData.L("opt_hitstop"), GameData.hit_stop,
				func(): GameData.hit_stop = not GameData.hit_stop))
			v.add_child(_opt_toggle(GameData.L("opt_footprints"), GameData.footprints,
				func(): GameData.footprints = not GameData.footprints))
			v.add_child(_opt_toggle(GameData.L("opt_rumble"), GameData.rumble_enabled,
				func(): GameData.rumble_enabled = not GameData.rumble_enabled; GameData.rumble(0.4, 0.6, 0.2)))
			# --- Accessibilité ---
			v.add_child(_opt_dropdown(GameData.L("opt_textsize"), ["85 %", "100 %", "120 %", "140 %"],
				GameData.TEXT_SCALES.find(GameData.text_scale),
				func(idx): GameData.text_scale = GameData.TEXT_SCALES[idx]; call_deferred("_show_settings")))
			v.add_child(_opt_dropdown(GameData.L("opt_colorblind"),
				[GameData.L("cb_off"), GameData.L("cb_prot"), GameData.L("cb_deut"), GameData.L("cb_trit")],
				GameData.colorblind,
				func(idx): GameData.colorblind = idx; GameData.apply_colorblind()))
			v.add_child(_menu_action(GameData.L("controls"), _show_controls))
			v.add_child(_menu_action(GameData.L("tuto_show"), func(): _show_tutorial(func(): _show_settings())))
		_:   # ---------------- VIDÉO ----------------
			v.add_child(_opt_dropdown(GameData.L("opt_window_mode"),
				[GameData.L("win_windowed"), GameData.L("win_borderless"), GameData.L("win_fullscreen")],
				GameData.window_mode,
				func(idx): GameData.window_mode = idx; GameData.apply_display_mode()))
			var res_items: Array = []
			for r in GameData.RESOLUTIONS:
				res_items.append("%d × %d" % [r.x, r.y])
			v.add_child(_opt_dropdown(GameData.L("opt_resolution"), res_items, GameData.resolution_idx,
				func(idx): GameData.resolution_idx = idx; GameData.apply_display_mode()))
			v.add_child(_opt_toggle(GameData.L("opt_vsync"), GameData.vsync,
				func(): GameData.vsync = not GameData.vsync; GameData.apply_vsync()))
			v.add_child(_opt_dropdown(GameData.L("opt_fps"),
				["30", "60", "144", GameData.L("fps_unlimited")], GameData.fps_limit_idx,
				func(idx): GameData.fps_limit_idx = idx; GameData.apply_fps()))
			v.add_child(_opt_toggle(GameData.L("opt_shaders"), GameData.shaders_enabled,
				func(): GameData.shaders_enabled = not GameData.shaders_enabled; GameData.apply_live_video()))
			v.add_child(_opt_dropdown(GameData.L("opt_particles"),
				[GameData.L("particles_high"), GameData.L("particles_low")], (0 if GameData.high_particles else 1),
				func(idx): GameData.high_particles = (idx == 0)))
			v.add_child(_opt_dropdown(GameData.L("opt_lighting"),
				[GameData.L("lighting_dark"), GameData.L("lighting_full")], (0 if GameData.dark_lighting else 1),
				func(idx): GameData.dark_lighting = (idx == 0); GameData.apply_live_video()))
			v.add_child(_opt_toggle(GameData.L("opt_dynlights"), GameData.dynamic_lights,
				func(): GameData.dynamic_lights = not GameData.dynamic_lights; GameData.apply_live_video()))
			v.add_child(_opt_toggle(GameData.L("opt_hdchars"), GameData.hd_characters,
				func(): GameData.hd_characters = not GameData.hd_characters))

	panel.close.text = GameData.L("back")
	panel.close.pressed.connect(func():
		GameData.save_settings()
		var ret := _settings_return
		_settings_return = Callable()   # réinit : le prochain accès repart du menu principal
		if ret.is_valid():
			ret.call()
		else:
			_show_menu())
	_ui = layer
	_focus_first(v)

# --- Helpers d'options de réglages (option cyclique / interrupteur / action) ---
func _opt_cycle(label: String, value_text: String, change_cb: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	var b := Button.new()
	b.text = value_text
	b.custom_minimum_size = Vector2(240, 42)
	b.add_theme_font_size_override("font_size", 22)
	_style_menu_button(b)
	b.pressed.connect(func():
		change_cb.call()
		GameData.save_settings()
		_show_settings())    # reconstruit pour rafraîchir la valeur affichée
	h.add_child(b)
	return h

func _opt_toggle(label: String, is_on: bool, change_cb: Callable) -> Control:
	return _opt_cycle(label, (GameData.L("on_lbl") if is_on else GameData.L("off_lbl")), change_cb)

## Ligne « libellé + liste déroulante » (OptionButton, comme les jeux modernes).
## on_select reçoit l'index choisi ; la sauvegarde des réglages est automatique.
func _opt_dropdown(label: String, items: Array, current: int, on_select: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(240, 42)
	ob.add_theme_font_size_override("font_size", 20)
	ob.fit_to_longest_item = false
	for it in items:
		ob.add_item(str(it))
	ob.select(clampi(current, 0, maxi(0, items.size() - 1)))
	ob.item_selected.connect(func(idx: int):
		on_select.call(idx)
		GameData.save_settings())
	h.add_child(ob)
	return h

func _menu_action(label: String, cb: Callable) -> Control:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(360, 46)
	b.add_theme_font_size_override("font_size", 22)
	_style_menu_button(b)
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------------ remap touches
const ACTION_LABEL := {
	"move_up": "up", "move_down": "down", "move_left": "left", "move_right": "right",
	"dash": "dash_lbl", "interact": "interact_lbl", "active_item": "item_lbl",
}
var _rebinding := ""            # action en cours de remap CLAVIER
var _rebinding_joy := ""        # action en cours de remap MANETTE
var _control_btns: Dictionary = {}
var _control_joy_btns: Dictionary = {}

func _show_controls() -> void:
	_clear_ui()
	_rebinding = ""
	_rebinding_joy = ""
	_control_btns.clear()
	_control_joy_btns.clear()
	var panel := GameData.build_menu_panel(self, GameData.L("controls"), GameData.REBINDABLE.size() + 1, 620.0)
	var layer: CanvasLayer = panel.layer
	var v: VBoxContainer = panel.body
	# Ligne d'entête : Action | Clavier | Manette
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", GameData.fs(16))
	for txt in ["", GameData.L("col_keyboard"), GameData.L("col_gamepad")]:
		var hl := Label.new()
		hl.text = txt
		hl.custom_minimum_size = Vector2(GameData.fs(200 if txt == "" else 160), 0)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.add_theme_font_size_override("font_size", GameData.fs(19))
		hl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
		head.add_child(hl)
	v.add_child(head)
	var first_btn: Button = null
	for action in GameData.REBINDABLE:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", GameData.fs(16))
		var l := Label.new()
		l.text = GameData.L(ACTION_LABEL[action])
		l.custom_minimum_size = Vector2(GameData.fs(200), 0)
		l.add_theme_font_size_override("font_size", GameData.fs(21))
		h.add_child(l)
		# Colonne clavier.
		var b := Button.new()
		b.text = GameData.current_key_name(action)
		b.custom_minimum_size = Vector2(GameData.fs(160), GameData.fs(40))
		b.add_theme_font_size_override("font_size", GameData.fs(19))
		_style_menu_button(b)
		var akey: String = action
		b.pressed.connect(func():
			_rebinding = akey
			_rebinding_joy = ""
			b.text = GameData.L("press_key"))
		h.add_child(b)
		_control_btns[action] = b
		if first_btn == null:
			first_btn = b
		# Colonne manette.
		var jb := Button.new()
		jb.text = GameData.current_joy_name(action)
		jb.custom_minimum_size = Vector2(GameData.fs(160), GameData.fs(40))
		jb.add_theme_font_size_override("font_size", GameData.fs(19))
		_style_menu_button(jb)
		var ajoy: String = action
		jb.pressed.connect(func():
			_rebinding_joy = ajoy
			_rebinding = ""
			jb.text = GameData.L("press_button"))
		h.add_child(jb)
		_control_joy_btns[action] = jb
		v.add_child(h)
	panel.close.text = GameData.L("back")
	panel.close.pressed.connect(_show_settings)
	_ui = layer
	if first_btn:
		first_btn.grab_focus()

func _input(event: InputEvent) -> void:
	# Remap CLAVIER en cours.
	if _rebinding != "" and event is InputEventKey and event.pressed and not event.echo:
		var a := _rebinding
		_rebinding = ""
		if event.keycode != KEY_ESCAPE:          # Échap = annuler
			GameData.rebind(a, event.keycode)
		if _control_btns.has(a):
			_control_btns[a].text = GameData.current_key_name(a)
		get_viewport().set_input_as_handled()
		return
	# Remap MANETTE en cours.
	if _rebinding_joy != "" and event is InputEventJoypadButton and event.pressed:
		var a := _rebinding_joy
		_rebinding_joy = ""
		GameData.rebind_joy(a, event.button_index)
		if _control_joy_btns.has(a):
			_control_joy_btns[a].text = GameData.current_joy_name(a)
		get_viewport().set_input_as_handled()

func _slider_row(text: String, value: float, cb: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(220, 0)
	l.add_theme_font_size_override("font_size", 24)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0; s.max_value = 100; s.value = value
	s.custom_minimum_size = Vector2(320, 30)
	s.value_changed.connect(cb)
	h.add_child(s)
	return h

# ------------------------------------------------------------------ UI en code
## Construit un écran plein cadre : fond, titre, et une pile de boutons.
func _make_screen(title: String, options: Array, is_title := false, bg := Color(0.06, 0.05, 0.08, 1.0), stat_lines: Array = []) -> CanvasLayer:
	_clear_ui()
	var layer := CanvasLayer.new()
	layer.layer = 10
	var back := ColorRect.new()
	back.color = bg
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", GameData.fs(56 if is_title else 40))
	vbox.add_child(lbl)

	# Bloc de statistiques optionnel (écran de fin de run).
	for line in stat_lines:
		var sl := Label.new()
		sl.text = line
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", GameData.fs(24))
		vbox.add_child(sl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	vbox.add_child(spacer)

	var first_btn: Button = null
	for opt in options:
		var btn := Button.new()
		btn.text = opt.text
		btn.custom_minimum_size = Vector2(360, 50)
		btn.add_theme_font_size_override("font_size", GameData.fs(26))
		btn.pressed.connect(opt.cb)
		_style_menu_button(btn)
		vbox.add_child(btn)
		if first_btn == null:
			first_btn = btn

	# Les menus doivent fonctionner même arbre en pause.
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# Focus initial : indispensable pour la navigation clavier/manette.
	if first_btn:
		first_btn.grab_focus()
	return layer

## Donne le focus au premier Control interactif trouvé (nav clavier/manette).
func _focus_first(node: Node) -> void:
	for c in node.get_children():
		if c is Control and (c as Control).focus_mode == Control.FOCUS_ALL:
			(c as Control).grab_focus()
			return
		_focus_first(c)
		if get_viewport() and get_viewport().gui_get_focus_owner() != null:
			return

## Applique un retour visuel de focus (manette/clavier) sur un bouton de menu.
func _style_menu_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.focus_entered.connect(func():
		btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		btn.add_theme_color_override("font_focus_color", Color(1.0, 0.9, 0.4))
		btn.modulate = Color(1.15, 1.15, 1.15)
		GameData.play_ui())                     # tick de navigation
	btn.focus_exited.connect(func():
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_focus_color")
		btn.modulate = Color.WHITE)
	btn.mouse_entered.connect(btn.grab_focus)   # survol souris = focus (cohérence)
