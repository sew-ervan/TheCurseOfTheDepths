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
var _secret_taps := 0          # compteur de découverte du Laboratoire (coin bas-droit)
var _lobby_fx: CanvasLayer = null   # ambiance PERSISTANTE du lobby (survit aux refreshes)
var _lobby_peer_count := -1         # suivi arrivées/départs (sons + réactions)
var _friends_status := ""           # dernier état de connexion au service d'amis
var _lobby_slots: Dictionary = {}   # id du joueur -> panneau de son emplacement (pour les emotes)

# --- Navigation à historique (gestionnaire central) ---------------------------------------
# Pile des écrans de MENU visités : Retour revient à l'écran RÉELLEMENT précédent, pas à une
# destination codée en dur. Chaque entrée est un Callable qui RECONSTRUIT l'écran précédent.
# Le menu principal est la racine (pile vidée). Les écrans de JEU (HUB/PLAYING/LOBBY) ne sont
# jamais empilés : la pause gère le gameplay, pas ce système.
const MENU_NAV := preload("res://scripts/ui/MenuNav.gd")
var _nav := MENU_NAV.new()
var _nav_stack: Array[Callable]:
	get: return _nav.stack

## Emotes du lobby (texte court + couleur ; pas de glyphe à risque).
const EMOTES := [
	["Salut !", "Hi!", Color(0.6, 0.9, 1.0)],
	["GG", "GG", Color(0.95, 0.8, 0.3)],
	["Prêt !", "Ready!", Color(0.5, 0.95, 0.5)],
	["Haha !", "Haha!", Color(1.0, 0.7, 0.4)],
	["GL HF", "GL HF", Color(0.85, 0.7, 1.0)],
]

## Clics successifs sur le coin secret du menu : au 7e, débloque le Laboratoire.
func _on_secret_tap() -> void:
	_secret_taps += 1
	GameData.play_ui()
	if _secret_taps >= 7 and not Secret.unlocked:
		Secret.unlock_lab()
		GameData.play_sfx("sfx_powerup", 0.0)
		_show_toast(GameData.L("lab_unlocked"))
		_show_menu()   # rafraîchit (retire le coin secret, le Laboratoire apparaît dans Réglages)

## Ouvre un écran de menu EN MÉMORISANT l'écran courant pour le Retour.
## `builder` reconstruit le nouvel écran. L'écran courant est empilé (s'il existe) afin que
## `_nav_back()` y revienne exactement. Évite les doublons consécutifs (pas deux fois le même
## écran d'affilée dans l'historique).
func _nav_goto(builder: Callable) -> void:
	_nav.goto(builder)

## Retour : page réellement précédente. Les réglages modifiés sont toujours enregistrés.
func _nav_back() -> void:
	if _nav.cur == Callable(self, "_show_settings"):
		GameData.save_settings()
	if _state == State.LOBBY and _nav.cur == Callable(self, "_show_lobby"):
		# Quitter un salon où d'autres joueurs attendent se confirme.
		if NetManager.peers.size() > 1:
			_nav.goto(_confirm_leave_lobby)
		else:
			_leave_lobby()
		return
	if _state == State.DIFFICULTY:
		_state = State.MENU
	_nav.back()

## Aucune page précédente : le contexte décide. Jamais de sortie de partie ici.
func _nav_fallback() -> void:
	match _state:
		State.PLAYING, State.HUB:
			_resume_from_pause()
		State.GAMEOVER, State.VICTORY:
			pass                       # écran de fin : il faut choisir
		_:
			_show_menu()

func _confirm_leave_lobby() -> void:
	_ui = _make_screen(GameData.L("leave_lobby") + " ?", [
		{"text": GameData.L("yes"), "cb": _leave_lobby},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0, 0, 0, 0.85))

## Sortie du salon : retour à la page d'où l'on y était entré (Multijoueur, Rejoindre, Amis).
func _leave_lobby() -> void:
	_state = State.MENU
	NetManager.leave()
	_clear_lobby_ambience()
	var lobby := Callable(self, "_show_lobby")
	if _nav.cur != lobby and _nav.previous() == lobby:
		_nav.stack.pop_back()          # on était sur la confirmation
	_nav.back()

## Racine de navigation : vide l'historique (le menu principal n'a pas de « précédent »).
func _nav_reset_root() -> void:
	_nav.reset(_show_menu)

## Petite bannière éphémère centrée en haut (réutilisée pour divers messages).
func _show_toast(msg: String, secs := 2.0) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var lbl := Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", GameData.fs(26))
	lbl.add_theme_color_override("font_color", Color(0.8, 0.95, 0.6))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl.offset_top = 10
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH     # centré quelle que soit sa largeur
	# Fond opaque : le message passe par-dessus un titre (salon) sans s'y mélanger.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.1, 0.96)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	sb.content_margin_left = 20; sb.content_margin_right = 20
	lbl.add_theme_stylebox_override("normal", sb)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(lbl)
	add_child(layer)
	var tw := layer.create_tween()
	tw.tween_interval(secs)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.tween_callback(layer.queue_free)

func _ready() -> void:
	# ALWAYS : les menus (et la capture de remap manette) doivent répondre même quand
	# l'arbre est en pause (Réglages/Contrôles ouverts depuis la pause en jeu).
	process_mode = Node.PROCESS_MODE_ALWAYS
	NetManager.game_started.connect(_start_coop)
	NetManager.players_changed.connect(_on_players_changed)
	NetManager.connection_failed.connect(_on_net_failed)
	NetManager.host_left.connect(_on_host_left)
	NetManager.version_refused.connect(_on_version_refused)
	GameData.achievement_unlocked.connect(_on_achievement_unlocked)
	# Service d'amis en ligne : rafraîchit l'écran Amis à chaque état / erreur reçus.
	FriendsClient.state_updated.connect(func(_s):
		_friends_status = "connected"
		if _friends_shown(): _show_friends())
	FriendsClient.request_failed.connect(func(w):
		_friends_status = String(w)
		if _friends_shown(): _show_friends())
	# Objectif quotidien accompli → notification + son.
	GameData.daily_objective_done.connect(func(reward):
		GameData.play_sfx("sfx_powerup", 0.0)
		_show_toast(GameData.L("daily_obj_done") % reward))
	GameData.perf_advice.connect(_show_toast)
	# Emotes de lobby (locales en solo, diffusées en coop).
	NetManager.emote_received.connect(_play_lobby_emote)
	# Fragment de lore découvert → notification.
	GameData.lore_discovered.connect(func(id):
		GameData.play_sfx("collect", 2.0)
		_show_toast(GameData.L("lore_found") % GameData.lore_title(id)))
	# Commandes tactiles (mobile) : toujours créées, elles ne s'affichent qu'en jeu ET si le tactile
	# est actif (auto sur mobile, réglable) -> aucun effet sur la version PC.
	_touch = TOUCH_SCRIPT.new()
	_touch.main = self
	add_child(_touch)
	var back_btn = preload("res://scripts/mobile/BackButton.gd").new()
	back_btn.main = self
	add_child(back_btn)
	# NEXT Mode (rendu 3D, Option A) : couche indépendante, inerte tant que le réglage est sur OG.
	var next_stage = NEXT_STAGE_SCRIPT.new()
	next_stage.main = self
	add_child(next_stage)
	_nav.fallback = _nav_fallback
	var cursor = preload("res://scripts/ui/CursorGuard.gd").new()
	cursor.main = self
	add_child(cursor)
	_show_menu()

const NEXT_STAGE_SCRIPT := preload("res://scripts/next/NextStage.gd")

const TOUCH_SCRIPT := preload("res://scripts/mobile/TouchControls.gd")
var _touch: CanvasLayer = null

## Transfert de progression (PC <-> mobile) via le presse-papiers : fonctionne pareil sur bureau
## et sur Android (aucune permission de fichier). Import = confirmation (remplace la progression).
func _show_transfer() -> void:
	_ui = _make_screen(GameData.L("transfer_title"), [
		{"text": GameData.L("transfer_copy"), "cb": func():
			DisplayServer.clipboard_set(GameData.export_progress_code())
			_show_toast(GameData.L("transfer_copied"))},
		{"text": GameData.L("transfer_paste"), "cb": func(): _nav_goto(_confirm_transfer_import)},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0.06, 0.05, 0.08, 0.96), [GameData.L("transfer_help")])

func _confirm_transfer_import() -> void:
	var code := DisplayServer.clipboard_get()
	_clear_ui()
	_ui = _make_screen(GameData.L("transfer_confirm"), [
		{"text": GameData.L("yes"), "cb": func():
			var err := GameData.import_progress_code(code)
			_nav_back()
			_show_toast(GameData.L("transfer_ok") if err == "" else GameData.L(err))},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0, 0, 0, 0.88))

## Éditeur de disposition tactile : masque les Réglages le temps de l'édition, puis y revient.
func _open_touch_editor() -> void:
	GameData.save_settings()
	_clear_ui()
	_touch.open_editor()
	await _touch.editor_closed
	_show_settings()

## Cycle de vie MOBILE : Android peut tuer l'appli en arrière-plan sans prévenir. En quittant le
## premier plan : pause (solo) + sauvegarde de la run et des réglages. Le geste/bouton « Retour »
## d'Android agit comme Échap (pause / écran précédent) au lieu de fermer brutalement le jeu.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not GameData.is_mobile():
				return
			if _state == State.PLAYING and not NetManager.active:
				if not (_ui and is_instance_valid(_ui)) and not get_tree().paused:   # déjà figé par un panneau ouvert
					_toggle_pause()
				_save_now()
			GameData.save_settings()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save_now()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			go_back()

## Retour d'Android et bouton Retour mobile : ferme UNE chose à la fois, la plus au-dessus.
func go_back() -> void:
	if _touch and _touch.editing:
		_touch.close_editor()
	elif _ui and is_instance_valid(_ui):
		if _state != State.MENU or not _nav.stack.is_empty():
			_nav_back()
		else:
			_nav_goto(_confirm_quit)       # menu principal : Retour propose de quitter, avec confirmation
	else:
		# En jeu : exactement comme Échap (ferme l'interface ouverte, sinon ouvre la pause).
		var ev := InputEventAction.new()
		ev.action = "pause"
		ev.pressed = true
		Input.parse_input_event(ev)
		var up := InputEventAction.new()
		up.action = "pause"
		Input.parse_input_event(up)

## Toast de succès (par-dessus tout, même en pause) : bannière qui s'estompe.
## Notification de déblocage : panneau doré qui entre par la droite, tient, puis ressort.
## Son d'obtention + affichage du titre-récompense éventuel.
func _on_achievement_unlocked(id: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var W := 520.0
	var view_w := get_viewport().get_visible_rect().size.x
	var panel := ColorRect.new()
	panel.color = Color(0.1, 0.09, 0.14, 0.95)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.custom_minimum_size = Vector2(W, 82)
	panel.size = Vector2(W, 82)
	panel.position = Vector2(view_w + 20.0, 168)     # hors écran, à droite : sous la mini-carte, sans couvrir l'objectif
	layer.add_child(panel)
	var accent := ColorRect.new()                    # liseré doré supérieur (identité UI)
	accent.color = Color(0.95, 0.78, 0.35)
	accent.size = Vector2(W, 4)
	panel.add_child(accent)
	var left := ColorRect.new()                      # pastille or (indicateur de succès)
	left.color = Color(0.95, 0.75, 0.25)
	left.size = Vector2(10, 60); left.position = Vector2(14, 11)
	panel.add_child(left)
	var vb := VBoxContainer.new()
	vb.position = Vector2(40, 10); vb.size = Vector2(W - 54, 62)
	panel.add_child(vb)
	var head := Label.new()
	head.text = GameData.L("ach_unlocked_toast")
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(0.72, 0.8, 0.95))
	vb.add_child(head)
	var nm := Label.new()
	nm.text = GameData.ach_name(id)
	nm.add_theme_font_size_override("font_size", 23)
	nm.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45))
	vb.add_child(nm)
	var tt := GameData.title_text(id)
	if tt != "":
		var tl := Label.new()
		tl.text = ("Title: %s" if GameData.language == GameData.Language.EN else "Titre : %s") % tt
		tl.add_theme_font_size_override("font_size", 14)
		tl.add_theme_color_override("font_color", Color(0.8, 0.7, 0.95))
		vb.add_child(tl)
	add_child(layer)
	GameData.play_sfx("sfx_powerup", 1.0)            # son d'obtention
	var tw := layer.create_tween()                   # entre → tient → ressort
	tw.tween_property(panel, "position:x", view_w - W - 14.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(panel, "position:x", view_w + 20.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(layer.queue_free)

# ------------------------------------------------------------------ transitions
func _clear_current() -> void:
	GameData.rfx.end()            # aucun effet de salle ne survit à un monde
	if _current and is_instance_valid(_current):
		# Retiré de l'arbre TOUT DE SUITE (et pas en fin d'image) : sinon l'ancien monde restait un
		# instant dans les groupes (joueurs, ennemis, coop_world) et gardait son nom de nœud — le
		# nouveau monde pouvait alors viser les anciens objets ou perdre ses appels réseau.
		_current.visible = false
		if _current.get_parent() != null:
			_current.get_parent().remove_child(_current)
		_current.queue_free()
	_current = null

## Lancement d'un monde SOLO (nouvelle partie, reprise, Reflet) : chemin unique et vérifié. L'état
## résiduel d'une partie précédente est remis à zéro, puis on contrôle que le monde est allé au bout
## de son initialisation ; sinon nouvel essai (autre graine), puis retour au menu avec un message.
func _launch_world(label: String) -> bool:
	get_tree().paused = false
	Engine.time_scale = 1.0
	var resume: Dictionary = GameData.pending_run.duplicate(true)
	for attempt in 3:
		_clear_current()
		if attempt > 0:
			GameData.launch_step("%s : monde incomplet -> essai %d" % [label, attempt + 1])
			GameData.pending_run = resume.duplicate(true) if attempt == 1 else {}
			if attempt == 2 or resume.is_empty():
				GameData.run_seed = hash([GameData.run_seed, attempt])
		_current = WORLD_SCENE.instantiate()
		if _current == null:
			continue
		_current.name = "World"
		add_child(_current)
		if bool(_current.get("ready_ok")):
			_current.process_mode = Node.PROCESS_MODE_PAUSABLE   # vraie pause solo : le monde se fige
			_current.died.connect(_on_died)
			_current.completed.connect(_on_completed)
			GameData.launch_step("%s opérationnel (vérifié)" % label)
			return true
	GameData.pending_run = {}
	_on_world_load_failed("initialisation incomplète (%s)" % label)
	return false

## Retire TOUT écran de menu. Cause du « lancement vers Progression » : l'écran Succès remplaçait
## `_ui` sans libérer la page Progression, qui restait cachée dessous puis réapparaissait, opaque,
## par-dessus la partie. Chaque écran est désormais marqué et aucun ne peut survivre.
func _clear_ui() -> void:
	for c in get_children():
		if c.has_meta("menu_screen") and not c.is_queued_for_deletion():
			c.visible = false
			c.queue_free()
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null

func _show_menu() -> void:
	GameData.nightmare_mode = false    # quitter pendant le Reflet laissait ce drapeau -> partie suivante = arène vide
	Engine.time_scale = 1.0
	GameData.dev_end()                 # sortie d'une run de test DEV : méta réelle rechargée
	_state = State.MENU
	_nav_reset_root()                  # racine : l'historique de navigation repart de zéro
	_clear_current()
	GameData.release_world_art(-1)     # au menu, aucune image de monde n'est utile
	_clear_lobby_ambience()
	get_tree().paused = false
	DiscordPresence.set_presence(GameData.L("rp_menu"))
	GameData.play_music("res://assets/sounds/music_menu.ogg", "res://assets/sounds/music_1.ogg")
	# Menu principal CATÉGORISÉ (plus de longue liste verticale de 10 entrées) : l'accès direct
	# aux actions fréquentes (Reprendre / Jouer) reste au 1er niveau ; le reste est rangé dans
	# des sous-panneaux Progression et Options.
	var opts: Array = []
	# Partie SOLO reprenable : le bouton dit laquelle. La coop se rouvre depuis le salon, jamais d'ici.
	if GameData.drop_broken_run():
		_show_toast(GameData.L("run_broken"))
	var run := GameData.load_run()
	if not run.is_empty():
		opts.append({"text": GameData.L("resume_solo") % GameData.run_summary(run), "cb": _resume_run})
	var daily := GameData.load_run(true)          # le défi du jour a son propre emplacement
	if not daily.is_empty():
		opts.append({"text": GameData.L("resume_daily") % GameData.class_display(int(daily.get("class", 0))), "cb": _resume_run.bind(true)})
	opts.append({"text": GameData.L("play"), "cb": func(): _nav_goto(_show_cat_play)})
	opts.append({"text": GameData.L("cat_progress"), "cb": func(): _nav_goto(_show_cat_progress)})
	opts.append({"text": GameData.L("cat_options"), "cb": func(): _nav_goto(_show_cat_options)})
	opts.append({"text": GameData.L("quit"), "cb": func(): _nav_goto(_confirm_quit)})
	_ui = _make_screen("THE CURSE OF THE DEPTHS", opts, true, UI.BG, [], "res://assets/textures/menu_bg.png")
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
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(sub)
	# Badge PROFIL (haut-gauche) : photo de profil encadrée + pseudo. Représente le profil du
	# joueur au 1er niveau (il n'y a pas d'écran Profil dédié).
	var prof := HBoxContainer.new()
	prof.add_theme_constant_override("separation", 10)
	prof.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prof.offset_left = 16; prof.offset_top = 14
	prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var my_av: int = int(Social.avatar) if Social else 0
	prof.add_child(GameData.build_avatar(GameData.fs(52), GameData.avatar_preset_texture(my_av), not GameData.avatar_is_character(my_av)))
	var pn := Label.new()
	var who := Social.player_name if (Social and Social.player_name != "") else GameData.L("my_name")
	pn.text = who
	pn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pn.add_theme_font_size_override("font_size", GameData.fs(20))
	pn.add_theme_color_override("font_color", Color(0.9, 0.86, 0.72))
	pn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	pn.add_theme_constant_override("shadow_offset_y", 2)
	prof.add_child(pn)
	_ui.add_child(prof)
	# Version du jeu (coin bas-gauche, discret) : lue depuis project.godot pour rester synchronisée.
	var ver := Label.new()
	ver.text = "v" + NetManager.version_text()     # avec le numéro comparé en coop
	if GameData.dev_tools_enabled():
		ver.text += "   ·   F10 : raccourcis de test (build debug)"
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 16
	ver.offset_top = -30
	ver.offset_bottom = -10
	ver.add_theme_font_size_override("font_size", GameData.fs(14))
	ver.add_theme_color_override("font_color", Color(0.6, 0.58, 0.5, 0.75))
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(ver)
	# Secret à découvrir : coin bas-droit cliqué 7× -> débloque le Laboratoire.
	if not Secret.unlocked:
		var hot := Button.new()
		hot.flat = true
		hot.focus_mode = Control.FOCUS_NONE
		hot.modulate = Color(1, 1, 1, 0)        # invisible
		hot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		hot.offset_left = -64; hot.offset_top = -64; hot.offset_right = -6; hot.offset_bottom = -6
		hot.pressed.connect(_on_secret_tap)
		_ui.add_child(hot)

## --- Sous-panneaux de catégorie (P1) : regroupent les entrées du menu pour éviter une longue
## liste verticale. Chaque panneau a un bouton Retour vers le menu principal. ---
const _MENU_BG := "res://assets/textures/menu_bg.png"

func _show_cat_play() -> void:
	GameData.daily_mode = false        # on revient du défi du jour sans l'avoir lancé
	GameData.daily_mods = []
	var opts: Array = [
		{"text": GameData.L("new_game"), "cb": func(): _nav_goto(_show_difficulty)},
		{"text": GameData.L("daily_run"), "cb": func(): _nav_goto(_start_daily)},
		{"text": GameData.L("multiplayer"), "cb": func(): _nav_goto(_show_multiplayer)},
		{"text": GameData.L("back"), "cb": _nav_back},
	]
	_ui = _make_screen(GameData.L("play"), opts, false, UI.BG, [], _MENU_BG)

func _show_cat_progress() -> void:
	var opts: Array = [
		{"text": GameData.L("leaderboard"), "cb": func(): _nav_goto(_show_leaderboard)},
		{"text": GameData.L("achievements"), "cb": func(): _nav_goto(_show_achievements)},
		{"text": GameData.L("codex"), "cb": func(): _nav_goto(_show_codex)},
		{"text": GameData.L("back"), "cb": _nav_back},
	]
	_ui = _make_screen(GameData.L("cat_progress"), opts, false, UI.BG, [], _MENU_BG)

func _show_cat_options() -> void:
	var opts: Array = [
		{"text": GameData.L("settings"), "cb": func(): _nav_goto(_show_settings)},
		{"text": GameData.L("credits"), "cb": func(): _nav_goto(_show_credits)},
		{"text": GameData.L("back"), "cb": _nav_back},
	]
	_ui = _make_screen(GameData.L("cat_options"), opts, false, UI.BG, [], _MENU_BG)

func _show_difficulty() -> void:
	GameData.launch_step("Clic JOUER reçu -> écran de difficulté")
	GameData.daily_mode = false        # partie normale (pas la run quotidienne)
	GameData.daily_mods = []           # purge des modificateurs imposés du défi
	GameData.start_new_run()           # nouvelle partie : monde 1, sans stuff hérité
	GameData.roll_run_omen()           # présage éventuel pour cette run (variété)
	_state = State.DIFFICULTY
	_ui = _make_screen(GameData.L("difficulty"), [
		{"text": GameData.L("easy"), "cb": func(): _pick_loop(GameData.Difficulty.EASY)},
		{"text": GameData.L("normal"), "cb": func(): _pick_loop(GameData.Difficulty.MEDIUM)},
		{"text": GameData.L("hard"), "cb": func(): _pick_loop(GameData.Difficulty.HARD)},
		{"text": GameData.L("back"), "cb": _nav_back},
	])

## Après la difficulté : choix de la boucle, seulement si le profil en a débloqué plusieurs.
func _pick_loop(diff: int) -> void:
	GameData.difficulty = diff
	if GameData.unlocked_tier() <= 0:
		_start_hub(diff)
		return
	_nav_goto(_show_loop_choice)

## Choix de la boucle NG+ (nouvelle partie et après la mort) : boucles débloquées, difficulté, bonus.
var _loop_sel := 0
func _show_loop_choice() -> void:
	_loop_sel = clampi(GameData.start_tier, 0, GameData.unlocked_tier())
	_build_loop_choice(GameData.unlocked_tier(), GameData.max_loop, func(t: int):
		GameData.set_start_tier(t)
		_begin_new_run_at_camp())

func _build_loop_choice(top: int, best: int, go: Callable) -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("loop_pick"), 11, 860.0)
	var v: VBoxContainer = panel.body
	var head := Label.new()
	head.text = GameData.L("loop_best") % GameData.loop_world_text(best)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", GameData.fs(18))
	head.add_theme_color_override("font_color", UI.AMBER)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var info := Label.new()
	info.name = "Info"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(0, GameData.fs(150))
	info.add_theme_font_size_override("font_size", GameData.fs(19))
	info.add_theme_color_override("font_color", UI.TEXT)
	var group := ButtonGroup.new()
	var show_info := func(t: int) -> void:
		_loop_sel = t
		info.text = "%s\n%s" % [GameData.tier_name(t), "\n".join(GameData.tier_lines(t))]
	# Les boucles débloquées, puis la prochaine, verrouillée (elle montre l'objectif).
	for t in range(0, top + 2):
		var b := UI.make_button(GameData.tier_name(t), 188, 54, 20)
		b.toggle_mode = true
		b.button_group = group
		if t > top:
			b.disabled = true
		else:
			b.button_pressed = t == _loop_sel
			if t == _loop_sel:
				b.add_theme_color_override("font_pressed_color", UI.GOLD_L)
			b.toggled.connect(func(on: bool):
				b.add_theme_color_override("font_pressed_color", UI.GOLD_L)
				if on:
					show_info.call(t))
		grid.add_child(b)
	v.add_child(grid)
	var lock := Label.new()
	lock.text = "%s : %s" % [GameData.tier_name(top + 1), GameData.L("loop_locked")]
	lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock.add_theme_font_size_override("font_size", GameData.fs(15))
	lock.add_theme_color_override("font_color", UI.TEXT_DIM)
	v.add_child(lock)
	v.add_child(info)
	show_info.call(_loop_sel)
	var start := UI.make_button(GameData.L("loop_start"), 360, 54, 24)
	start.add_theme_color_override("font_color", UI.OK_GREEN)
	start.pressed.connect(func(): go.call(_loop_sel))
	v.add_child(start)
	panel.close.text = GameData.L("back")
	panel.close.pressed.connect(_nav_back)
	_ui = panel.layer
	start.grab_focus()

func _start_hub(diff: int) -> void:
	GameData.launch_step("Difficulté choisie -> chargement du campement (HUB)", "diff=%d" % diff)
	GameData.difficulty = diff
	_state = State.HUB
	_clear_ui()
	_clear_current()
	_nav.reset()
	get_tree().paused = false
	GameData.play_music("res://assets/sounds/music_menu.ogg", "res://assets/sounds/music_1.ogg")
	_current = HUB_SCENE.instantiate()
	if _current == null:
		GameData.launch_step("ÉCHEC : HUB non instancié -> retour menu")
		_show_menu()
		return
	add_child(_current)
	_current.process_mode = Node.PROCESS_MODE_PAUSABLE   # se fige à la pause (Main est ALWAYS, sinon hérité)
	_current.enter_dungeon.connect(_start_dungeon)
	GameData.launch_step("HUB prêt (joueur contrôlable, porte -> donjon)")
	# Onboarding : au tout premier campement de la sauvegarde.
	if not GameData.tutorial_seen:
		get_tree().paused = true
		_nav_goto(_show_tutorial)

func _start_dungeon() -> void:
	GameData.launch_step("Porte franchie -> initialisation du donjon (SOLO)", "classe=%d" % GameData.selected_class)
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	_nav.reset()
	DiscordPresence.set_presence(
		GameData.L("rp_daily") if GameData.daily_mode else GameData.L("rp_solo"),
		GameData.class_display(GameData.selected_class))
	# Run quotidienne = graine du jour (même donjon pour tous, scoré) ; sinon aléatoire.
	GameData.run_seed = GameData.daily_seed() if GameData.daily_mode else randi()
	GameData.reset_run_stats()
	GameData.nightmare_mode = false
	GameData.pending_run = {}
	_launch_world("Donjon SOLO")

func _resume_run(daily := false) -> void:
	GameData.run_slot_daily = daily
	_resume_from(GameData.load_run(daily))

## Applique une sauvegarde de run (séparé de la lecture disque : testable sans toucher run.cfg).
func _resume_from(d: Dictionary) -> void:
	if d.is_empty():
		_show_menu()
		return
	GameData.loop_count = d.get("loop", 0)
	GameData.difficulty = d.get("difficulty", GameData.Difficulty.MEDIUM)
	GameData.selected_class = d.get("class", 0)
	GameData.run_seed = d.get("seed", 0)
	GameData.pending_run = d
	# Reliques/bombes de la run : restaurées via le canal « stuff conservé » (le joueur les
	# ré-applique sans recompter ni redonner les reliques de départ). Sauvegarde ancienne
	# (sans ces clés) -> comportement inchangé.
	GameData.carried_loadout = GameData.loadout_from_run(d)
	GameData.restore_run_extras(d)
	match String(d.get("stage", "world")):
		"camp":                      # monde vaincu : retour au campement, équipement conservé
			GameData.pending_run = {}
			_start_hub(GameData.difficulty)
			return
		"reflet":                    # affrontement nocturne : il recommence, équipement conservé
			GameData.pending_run = {}
			_start_nightmare()
			return
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	_nav.reset()
	get_tree().paused = false
	# #11 : la corruption est propre au MONDE en cours (remise à 0 à chaque nouveau monde, comme
	# les stats) mais ne doit pas s'effacer en quittant/reprenant ce même monde. Bornée.
	GameData.curse_taint = clampi(int(d.get("curse_taint", 0)), 0, int(GameData.CURSE_TAINT_FULL))
	GameData.nightmare_mode = false
	_launch_world("Reprise de run")

## Monde impossible à charger (après nouvelles tentatives) : retour propre au menu + message clair,
## jamais une partie bloquée dans une carte vide. Le détail technique est dans le journal de lancement.
func _on_world_load_failed(reason: String) -> void:
	GameData.launch_step("Retour au menu : monde non chargé", reason)
	_show_menu()
	_show_toast(GameData.L("world_load_failed"))

func _on_died() -> void:
	_state = State.GAMEOVER
	GameData.nightmare_mode = false     # une mort met fin à l'affrontement nocturne
	_bank_run()
	# Fin de run (succès) : run jouée, morts, salles cumulées, quotidien éventuel.
	GameData.meta_add("deaths")
	GameData.meta_add("runs_completed")
	GameData.meta_add("rooms_total", int(GameData.run_stats.get("rooms", 0)))
	if GameData.daily_mode:
		GameData.meta_add("daily_completed")
	GameData.check_achievements()
	GameData.clear_loadout()      # run terminée : le stuff hérité est perdu
	GameData.clear_run()          # partie terminée : plus de reprise
	GameData.play_sfx("gameover")
	GameData.play_music("res://assets/sounds/gameover_music.ogg", "", false)
	if GameData.daily_mode:
		_end_daily(GameData.L("you_died"), Color(0.4, 0.05, 0.05, 0.85))
		return
	get_tree().paused = true
	# Page à part entière : « Retour » depuis le choix de la boucle ramène à ce bilan.
	var lines := _run_stat_lines()
	var page := func() -> void:
		var opts: Array = [{"text": "%s (%s)" % [GameData.L("return_camp"), GameData.tier_name(GameData.start_tier)], "cb": func(): _begin_new_run_at_camp()}]
		if GameData.unlocked_tier() > 0:
			opts.append({"text": GameData.L("loop_pick"), "cb": func(): _nav_goto(_show_loop_choice)})
		opts.append({"text": GameData.L("main_menu"), "cb": _show_menu})
		_ui = _make_screen(GameData.L("you_died"), opts, false, Color(0.4, 0.05, 0.05, 0.85), lines)
	_nav.reset()
	_nav_goto(page)

## Nouvelle run (mort -> campement, ou « Recommencer la run ») : monde 1, sans stuff, nouveau
## présage, même difficulté. (Le reset se fait ICI et non à la mort : l'écran de mort et le
## score s'appuient encore sur le monde atteint.)
func _begin_new_run_at_camp() -> void:
	GameData.start_new_run(GameData.start_tier)
	GameData.roll_run_omen()
	_start_hub(GameData.difficulty)

func _on_completed() -> void:
	_state = State.VICTORY
	if _current and _current.has_method("capture_loadout"):
		_current.capture_loadout()   # conserve le stuff pour le monde suivant
	_bank_run()
	GameData.unlock_achievement("boss_slayer")
	GameData.check_achievements()
	GameData.play_sfx("victory")
	GameData.play_music("res://assets/sounds/victory_music.ogg", "", false)   # jingle (une fois)
	if GameData.daily_mode:
		_end_daily(GameData.L("world_cleared"), Color(0.1, 0.25, 0.1, 0.85))
		return
	# --- Le Reflet vaincu : fin de l'affrontement nocturne, on reprend la boucle ---
	if GameData.nightmare_mode:
		GameData.nightmare_mode = false
		_save_stage("camp")
		get_tree().paused = true
		_ui = _make_screen(GameData.L("reflet_cleared"), [
			{"text": GameData.L("continue_next"), "cb": func(): _start_hub(GameData.difficulty)},
			{"text": GameData.L("main_menu"), "cb": _show_menu},
		], false, Color(0.14, 0.09, 0.24, 0.92), _run_stat_lines())
		return
	# Fin de la 1re boucle (dernier monde battu) → bascule dans le monde nocturne du Reflet.
	var end_of_loop: bool = GameData.current_world() == GameData.WORLD_COUNT - 1
	var lines := _run_stat_lines()
	# #11 (approfondi) : état du cycle-malédiction AVANT l'incrément (sinon le palier bascule).
	var was_curse: bool = GameData.is_curse_cycle()
	GameData.advance_loop()
	GameData.register_loop_reached()      # boucle terminée = boucle suivante débloquée, même en quittant ici
	_save_stage("reflet" if end_of_loop else "camp")
	if end_of_loop:
		get_tree().paused = true
		# Issue finale : en cycle-malédiction, la révélation « LA BOUCLE » remplace l'intro du
		# Reflet (on entre toujours affronter son reflet — seule issue qui reste).
		if was_curse:
			GameData.mark_curse_ending()
			_show_curse_ending()
			return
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

## Entre deux mondes : la reprise rouvre le campement (ou le Reflet) avec l'équipement gagné.
func _save_stage(stage: String) -> void:
	var d := {"stage": stage, "loop": GameData.loop_count, "difficulty": int(GameData.difficulty),
		"class": int(GameData.selected_class), "seed": GameData.run_seed}
	for k in GameData.carried_loadout:
		d["player_" + k] = GameData.carried_loadout[k]
	d.merge(GameData.run_extras())
	GameData.save_run(d)

## Fermeture ou retour au menu en pleine partie solo : on enregistre d'abord.
func _save_now() -> void:
	if _state == State.PLAYING and not NetManager.active and _current and is_instance_valid(_current) and _current.has_method("_save_run"):
		_current._save_run()

## #11 — Écran de fin DÉDIÉ du cycle-malédiction (« LA BOUCLE ») : mise en scène du héros et de
## son reflet, texte révélé ligne à ligne, puis le choix (affronter le Reflet / menu).
func _show_curse_ending() -> void:
	_clear_ui()
	get_tree().paused = true
	# Le jingle de victoire n'a pas sa place ici : nappe de l'Abysse, en fondu lent.
	GameData.play_music(GameData.biome_music(6), "res://assets/sounds/music_world.ogg", true, 2.5)
	var scr: CanvasLayer = load("res://scripts/CurseEnding.gd").new()
	scr.choice.connect(func(face: bool):
		if face:
			_start_nightmare()
		else:
			_show_menu())
	add_child(scr)
	_ui = scr

# ------------------------------------------------------------------ raccourcis de test (DEV)
## Accès direct pour la VALIDATION EN JEU (cf. VALIDATION_CHECKLIST.md). Build debug uniquement.
## La run lancée est isolée des sauvegardes (GameData.dev_begin/dev_end) : rien n'est écrit.
var _dev_cfg := {"class": 0, "world": 0, "tier": 0, "profile": 2, "weapon": 0, "diff": 1}
const _DEV_PROFILES := ["nu (aucun bonus)", "moyen (mi-forge + 2 reliques)", "max (forge max + 6 reliques)"]
const _DEV_WEAPONS := ["de base", "fusil à pompe", "laser", "boomerang", "perceur"]
const _DEV_DIFFS := ["facile", "normal", "difficile"]

func _dev_cycle(key: String, n: int) -> void:
	_dev_cfg[key] = (int(_dev_cfg[key]) + 1) % n
	_show_dev_jump()

func _show_dev_jump() -> void:
	if not GameData.dev_tools_enabled():
		_show_menu()
		return
	_state = State.MENU
	var c := _dev_cfg
	var wi: int = int(c["world"])
	var tier: int = int(c["tier"])
	var tier_txt := "NG+%d%s" % [tier, "  (cycle-malédiction)" if tier >= 2 else ""] if tier > 0 else "1re descente"
	var opts: Array = [
		{"text": "Classe : %s" % GameData.class_display(int(c["class"])), "cb": func(): _dev_cycle("class", GameData.PlayerClass.size())},
		{"text": "Monde : %d/7 — %s" % [wi + 1, GameData.biome_name(wi)], "cb": func(): _dev_cycle("world", GameData.WORLD_COUNT)},
		{"text": "Cycle : %s" % tier_txt, "cb": func(): _dev_cycle("tier", 4)},
		{"text": "Équipement : %s" % _DEV_PROFILES[int(c["profile"])], "cb": func(): _dev_cycle("profile", 3)},
		{"text": "Arme : %s" % _DEV_WEAPONS[int(c["weapon"])], "cb": func(): _dev_cycle("weapon", 5)},
		{"text": "Difficulté : %s" % _DEV_DIFFS[int(c["diff"])], "cb": func(): _dev_cycle("diff", 3)},
		{"text": "▶ Début du monde", "cb": func(): _dev_launch(false, false)},
		{"text": "▶ Devant le boss", "cb": func(): _dev_launch(true, false)},
		{"text": "▶ Le Reflet (NG+)", "cb": func(): _dev_launch(false, true)},
		{"text": "▶ Écran de fin « LA BOUCLE »", "cb": _dev_curse_ending},
		{"text": GameData.L("back"), "cb": _nav_back},
	]
	_ui = _make_screen("DEV — accès direct", opts, false, Color(0.05, 0.07, 0.1, 0.96),
		["Build debug uniquement · aucune sauvegarde n'est écrite pendant ce test"])

## Prévisualise l'écran de fin du cycle-malédiction (état d'une fin de boucle NG+2+, isolé).
func _dev_curse_ending() -> void:
	if not GameData.dev_begin():
		_show_menu()
		return
	GameData.selected_class = _dev_cfg["class"]
	GameData.loop_count = maxi(int(_dev_cfg["tier"]), 2) * GameData.WORLD_COUNT + GameData.WORLD_COUNT
	_state = State.VICTORY
	_show_curse_ending()

func _dev_launch(to_boss: bool, reflet: bool) -> void:
	if not GameData.dev_begin():
		_show_menu()
		return
	var c := _dev_cfg
	GameData.selected_class = c["class"]   # Variant -> enum (valeurs bornées par _dev_cycle)
	GameData.difficulty = c["diff"]
	# Le Reflet suit la fin d'une boucle : au moins NG+1 pour que son échelle (+3000/boucle) ait un sens.
	var tier: int = maxi(int(c["tier"]), 1) if reflet else int(c["tier"])
	GameData.loop_count = tier * GameData.WORLD_COUNT + (0 if reflet else int(c["world"]))
	GameData.dev_apply_forge(int(c["profile"]))
	if reflet:
		_start_nightmare()
	else:
		_start_dungeon()
	if _current and _current.has_method("dev_apply"):
		_current.dev_apply(int(c["profile"]), int(c["weapon"]), to_boss)

## Démarre l'affrontement nocturne « Le Reflet » (arène unique, boss = le joueur corrompu).
func _start_nightmare() -> void:
	GameData.nightmare_mode = true
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	GameData.run_seed = randi()
	GameData.reset_run_stats()
	GameData.play_music("res://assets/sounds/music_boss.ogg", "res://assets/sounds/music_boss.ogg", true, 0.7)  # entrée boss : fondu vif
	_launch_world("Le Reflet")

## Fin d'une run quotidienne : calcule le score, l'enregistre s'il bat le record, l'affiche.
func _end_daily(title: String, bg: Color) -> void:
	_state = State.GAMEOVER
	var score := GameData.compute_run_score()
	var is_record := GameData.record_daily(score)
	GameData.unlock_achievement("daily_warrior")
	GameData.check_achievements()
	GameData.clear_run()               # réussi ou perdu, il est terminé : sinon « Reprendre » le rejouait sans fin
	GameData.daily_mode = false
	GameData.daily_mods = []
	var lines := _run_stat_lines()
	lines.append("")
	lines.append("%s : %d" % [GameData.L("score"), score])
	if is_record:
		lines.append(GameData.L("new_record"))
	get_tree().paused = true
	# Page à part entière : Retour depuis le classement ramène à CE bilan, pas au menu.
	var page := func() -> void:
		_ui = _make_screen(GameData.L("daily_run") + " — " + title, [
			{"text": GameData.L("leaderboard"), "cb": func(): _nav_goto(_show_leaderboard)},
			{"text": GameData.L("main_menu"), "cb": _show_menu},
		], false, bg, lines)
	_nav.reset()
	_nav_goto(page)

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
	_show_daily_briefing()

## Présentation du défi du jour (classe imposée, modificateurs, objectif, difficulté,
## temps avant rotation, meilleur score). Le défi se lance directement dans le donjon
## avec la configuration déterministe (générée par tools/daily, identique pour tous).
func _show_daily_briefing() -> void:
	var c := GameData.daily_config()
	if c.is_empty():
		# Catalogue absent : repli sur l'ancien comportement (hub + classe libre).
		GameData.start_new_run()
		_start_hub(GameData.Difficulty.MEDIUM)
		return
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("daily_briefing"), 12, 680.0)
	var v: VBoxContainer = panel.body
	# Classe imposée (icône + nom).
	var cls := int(c.get("class", 0))
	var crow := HBoxContainer.new(); crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 12)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(GameData.fs(56), GameData.fs(56))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var itex := load(GameData.class_icon_path(cls)) as Texture2D
	if itex: icon.texture = itex
	crow.add_child(icon)
	crow.add_child(_daily_kv(GameData.L("daily_class_forced"), GameData.class_display(cls)))
	v.add_child(crow)
	# Difficulté.
	var diff_names := [GameData.L("easy"), GameData.L("normal"), GameData.L("hard")]
	v.add_child(_daily_line(GameData.L("daily_difficulty_lbl"), diff_names[clampi(int(c.get("difficulty", 1)), 0, 2)]))
	# Modificateurs imposés.
	var mod_names: Array = []
	for m in c.get("mods", []):
		mod_names.append(GameData.ng_mod_label(String(m)))
	v.add_child(_daily_line(GameData.L("daily_mods_lbl"), ", ".join(mod_names) if not mod_names.is_empty() else "—"))
	# Objectif + récompense.
	var obj_txt := GameData.daily_objective()
	var rew := int(c.get("objective_reward", 0))
	if rew > 0:
		obj_txt += "   (+%d %s)" % [rew, GameData.L("gold")]
	v.add_child(_daily_line(GameData.L("daily_objective_lbl"), obj_txt))
	v.add_child(HSeparator.new())
	# Temps avant rotation + meilleur score du jour.
	var secs := GameData.daily_seconds_left()
	var rot := Label.new()
	rot.text = GameData.L("daily_next_rotation") % [secs / 3600, (secs % 3600) / 60]
	rot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rot.add_theme_font_size_override("font_size", GameData.fs(18))
	rot.add_theme_color_override("font_color", UI.BLUE)
	v.add_child(rot)
	var best := int(GameData.daily_scores.get(GameData.today_key(), 0))
	if best > 0:
		var bl := Label.new()
		bl.text = GameData.L("daily_best_today") % best
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", GameData.fs(16))
		bl.add_theme_color_override("font_color", UI.AMBER)
		v.add_child(bl)
	# Lancer.
	var start := UI.make_button(GameData.L("daily_start"), 360, 50, 24)
	start.add_theme_color_override("font_color", UI.OK_GREEN)
	start.pressed.connect(func(): _begin_daily(c))
	v.add_child(start)
	# Classement du jour.
	var lb := UI.make_button(GameData.L("leaderboard"), 360, 42, 20)
	lb.pressed.connect(func(): _nav_goto(_show_leaderboard))
	v.add_child(lb)
	panel.close.text = GameData.L("back")
	panel.close.pressed.connect(_nav_back)
	_ui = panel.layer
	start.grab_focus()

## Applique la config du jour (classe/modificateurs/difficulté imposés) et lance le donjon.
func _begin_daily(c: Dictionary) -> void:
	GameData.selected_class = clampi(int(c.get("class", 0)), 0, GameData.CLASS_COUNT - 1)
	GameData.difficulty = clampi(int(c.get("difficulty", 1)), 0, 2)
	var mm: Array = []
	for m in c.get("mods", []):
		mm.append(String(m))
	GameData.daily_mods = mm
	GameData.reset_daily_objective()   # suivi de l'objectif remis à zéro pour ce défi
	# Même défi pour TOUS : monde 1, sans stuff hérité (avant : démarrait au monde déjà atteint
	# en mémoire -> même graine mais donjon/échelle différents selon le joueur).
	GameData.start_new_run()
	_start_dungeon()     # directement dans le donjon avec la config imposée (graine du défi)

## Ligne « libellé : valeur » centrée (briefing quotidien).
func _daily_line(label: String, value: String) -> Control:
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	var l := Label.new(); l.text = label + " :"
	l.add_theme_font_size_override("font_size", GameData.fs(19))
	l.add_theme_color_override("font_color", UI.TEXT_DIM)
	h.add_child(l)
	var val := Label.new(); val.text = value
	val.add_theme_font_size_override("font_size", GameData.fs(20))
	val.add_theme_color_override("font_color", UI.TEXT)
	h.add_child(val)
	return h

## Bloc vertical « libellé / valeur » (classe imposée).
func _daily_kv(label: String, value: String) -> Control:
	var vb := VBoxContainer.new()
	var l := Label.new(); l.text = label
	l.add_theme_font_size_override("font_size", GameData.fs(15))
	l.add_theme_color_override("font_color", UI.TEXT_DIM)
	vb.add_child(l)
	var val := Label.new(); val.text = value
	val.add_theme_font_size_override("font_size", GameData.fs(24))
	val.add_theme_color_override("font_color", UI.GOLD_L)
	vb.add_child(val)
	return vb

## Classement local : meilleurs scores des runs quotidiennes, par date (récent en haut).
## Classement DYNAMIQUE : onglets Amis (toi + amis) / Perso (tes runs) / Quotidien.
## Se rafraîchit à chaque ouverture ; les scores d'amis rencontrés en LAN s'y ajoutent.
var _lb_scope := "friends"
func _show_leaderboard() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("leaderboard"), 14, 660.0)
	var v: VBoxContainer = panel.body
	_as_back(panel.close)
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
	fbtn.pressed.connect(func(): _nav_goto(_show_friends); FriendsClient.refresh())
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
## Écran AMIS — branché sur le service en ligne (FriendsClient). Garde une voie de
## configuration locale (URL du serveur) pour les tests. Ne bloque jamais si le serveur
## est indisponible : un bandeau d'état clair est toujours affiché.
func _friends_shown() -> bool:
	return _nav.cur == Callable(self, "_show_friends") and _ui != null and is_instance_valid(_ui)

func _show_friends() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("friends_title"), 16, 700.0)
	var v: VBoxContainer = panel.body
	panel.close.text = GameData.L("back")
	panel.close.pressed.connect(_nav_back)
	# Bandeau d'état de connexion (toujours visible).
	v.add_child(_friends_status_line())
	v.add_child(HSeparator.new())
	# Choix de la PHOTO DE PROFIL (identité locale, indépendante du serveur d'amis en ligne).
	v.add_child(_avatar_picker())
	v.add_child(HSeparator.new())
	if not FriendsClient.enabled():
		_build_friends_setup(v)
		_ui = panel.layer
		return
	# --- Connecté : mon code + pseudo ---
	var st: Dictionary = FriendsClient.last_state
	var me: Dictionary = st.get("me", {})
	var codeh := HBoxContainer.new(); codeh.add_theme_constant_override("separation", 10)
	var cl := Label.new(); cl.text = GameData.L("my_code") + " :"
	cl.add_theme_font_size_override("font_size", GameData.fs(18)); codeh.add_child(cl)
	var code := Label.new(); code.text = String(me.get("code", FriendsClient.my_code))
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.add_theme_font_size_override("font_size", GameData.fs(24))
	code.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0)); codeh.add_child(code)
	var copy := UI.make_button(GameData.L("copy"), 120, 40, 18)
	copy.pressed.connect(func(): DisplayServer.clipboard_set(FriendsClient.my_code); copy.text = GameData.L("copied"))
	codeh.add_child(copy)
	v.add_child(codeh)
	var nameh := HBoxContainer.new(); nameh.add_theme_constant_override("separation", 10)
	var nl := Label.new(); nl.text = GameData.L("my_name") + " :"
	nl.add_theme_font_size_override("font_size", GameData.fs(18)); nameh.add_child(nl)
	var ne := LineEdit.new(); ne.text = FriendsClient.my_name; ne.max_length = 20
	ne.custom_minimum_size = Vector2(GameData.fs(280), 0)
	ne.text_submitted.connect(func(t): FriendsClient.set_username(t))
	ne.focus_exited.connect(func(): FriendsClient.set_username(ne.text))
	nameh.add_child(ne); v.add_child(nameh)
	# --- Ajouter un ami par code ---
	var addh := HBoxContainer.new(); addh.add_theme_constant_override("separation", 8)
	var codee := LineEdit.new(); codee.placeholder_text = GameData.L("friend_code_ph")
	codee.custom_minimum_size = Vector2(GameData.fs(260), 0); addh.add_child(codee)
	var addb := UI.make_button(GameData.L("add"), 150, 40, 18)
	addb.pressed.connect(func():
		if codee.text.strip_edges() != "":
			FriendsClient.add_friend(codee.text.strip_edges())
			_friends_status = "request_sent")
	addh.add_child(addb); v.add_child(addh)
	# --- Demandes reçues ---
	var incoming: Array = st.get("incoming", [])
	if not incoming.is_empty():
		v.add_child(_friends_header(GameData.L("fr_incoming")))
		for req in incoming:
			var rc := String((req as Dictionary).get("code", ""))
			var rn := String((req as Dictionary).get("name", rc))
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
			h.add_child(_friend_avatar(int((req as Dictionary).get("avatar", 0)), 28)); var l := Label.new(); l.text = "%s (%s)" % [rn, rc]; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_font_size_override("font_size", GameData.fs(17)); h.add_child(l)
			var acc := UI.make_button(GameData.L("fr_accept"), 110, 36, 16)
			acc.add_theme_color_override("font_color", UI.OK_GREEN)
			acc.pressed.connect(func(): FriendsClient.respond(rc, true))
			h.add_child(acc)
			var ref := UI.make_button(GameData.L("fr_refuse"), 110, 36, 16)
			ref.pressed.connect(func(): FriendsClient.respond(rc, false))
			h.add_child(ref); v.add_child(h)
	# --- Invitations reçues ---
	var invites_any = st.get("invites", [])
	var invites: Array = invites_any if invites_any is Array else []
	if not invites.is_empty():
		v.add_child(_friends_header(GameData.L("fr_invites")))
		for inv in invites:
			var fromn := String((inv as Dictionary).get("from_name", "?"))
			var join := String((inv as Dictionary).get("join", ""))
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
			h.add_child(_friend_avatar(int((inv as Dictionary).get("from_avatar", 0)), 28)); var l := Label.new(); l.text = GameData.L("fr_invite_from") % fromn
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_font_size_override("font_size", GameData.fs(17)); h.add_child(l)
			var jb := UI.make_button(GameData.L("fr_join"), 140, 36, 16)
			jb.add_theme_color_override("font_color", UI.OK_GREEN)
			jb.pressed.connect(func():
				if join != "" and NetManager.join_game(join) == "":
					_nav_goto(_show_lobby))
			h.add_child(jb); v.add_child(h)
	# --- Liste d'amis (statut en ligne + activité) ---
	v.add_child(_friends_header(GameData.L("fr_my_friends")))
	var friends: Array = st.get("friends", [])
	if friends.is_empty():
		v.add_child(_lb_note(GameData.L("no_friends")))
	else:
		for fr in friends:
			v.add_child(_friend_row(fr as Dictionary))
	v.add_child(HSeparator.new())
	v.add_child(_menu_action(GameData.L("fr_change_server"), func(): FriendsClient.set_server(""); _friends_status = ""; _show_friends()))
	_ui = panel.layer

## Bandeau d'état coloré du service d'amis.
func _friends_status_line() -> Control:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", GameData.fs(16))
	var txt := ""
	var col := UI.TEXT_DIM
	if not FriendsClient.enabled():
		if _friends_status.begins_with("http") or _friends_status == "net" or _friends_status == "register":
			txt = GameData.L("fr_unavailable"); col = UI.DANGER
		else:
			txt = GameData.L("fr_offline")
	elif _friends_status == "request_sent":
		txt = GameData.L("fr_request_sent"); col = UI.OK_GREEN
	elif _friends_status.begins_with("http") or _friends_status == "net":
		txt = GameData.L("fr_unavailable"); col = UI.DANGER
	elif FriendsClient.last_state.is_empty():
		txt = GameData.L("fr_connecting"); col = UI.AMBER
	else:
		txt = GameData.L("fr_connected"); col = UI.OK_GREEN
	l.text = txt
	l.add_theme_color_override("font_color", col)
	return l

## Section de CONFIGURATION (pas encore connecté) : URL du serveur + pseudo + connexion.
func _build_friends_setup(v: VBoxContainer) -> void:
	v.add_child(_lb_note(GameData.L("fr_setup_hint")))
	var urlh := HBoxContainer.new(); urlh.add_theme_constant_override("separation", 8)
	var ul := Label.new(); ul.text = GameData.L("fr_server_url") + " :"
	ul.add_theme_font_size_override("font_size", GameData.fs(16)); urlh.add_child(ul)
	var ue := LineEdit.new()
	ue.text = FriendsClient.server_url if FriendsClient.server_url != "" else "http://127.0.0.1:8080"
	ue.custom_minimum_size = Vector2(GameData.fs(320), 0); urlh.add_child(ue)
	v.add_child(urlh)
	var nh := HBoxContainer.new(); nh.add_theme_constant_override("separation", 8)
	var pl := Label.new(); pl.text = GameData.L("my_name") + " :"
	pl.add_theme_font_size_override("font_size", GameData.fs(16)); nh.add_child(pl)
	var pe := LineEdit.new(); pe.text = Social.player_name if Social.player_name != "Joueur" else ""
	pe.placeholder_text = GameData.L("friend_name_ph"); pe.max_length = 20
	pe.custom_minimum_size = Vector2(GameData.fs(260), 0); nh.add_child(pe)
	v.add_child(nh)
	var cb := UI.make_button(GameData.L("fr_connect"), 320, 46, 20)
	cb.add_theme_color_override("font_color", UI.OK_GREEN)
	cb.pressed.connect(func():
		_friends_status = ""
		FriendsClient.set_server(ue.text.strip_edges())
		if FriendsClient.token != "":
			FriendsClient.refresh()             # déjà inscrit : on récupère l'état
		else:
			FriendsClient.register(pe.text if pe.text != "" else "Joueur")
		_show_friends())
	v.add_child(cb)

func _friends_header(txt: String) -> Control:
	var h := UI.header_label(txt)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return h

## Sélecteur de PHOTO DE PROFIL : rangée des avatars (L'Ombre + 6 classes). Le choix est local et
## persistant (Social.avatar) et voyage en lobby coop. Clic = sélection + rafraîchit l'écran.
func _avatar_picker() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = GameData.L("avatar_pick")
	lbl.add_theme_font_size_override("font_size", GameData.fs(18))
	lbl.add_theme_color_override("font_color", Color(0.9, 0.86, 0.72))
	box.add_child(lbl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var cur: int = int(Social.avatar) if Social else 0
	for id in GameData.AVATAR_COUNT:
		var cell := GameData.build_avatar(maxi(GameData.fs(46), int(GameData.touch_target_px()) if GameData.mobile_ui_active() else 0), GameData.avatar_preset_texture(id), not GameData.avatar_is_character(id))
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.tooltip_text = GameData.L("avatar_%d" % id)
		if id == cur:
			cell.modulate = Color(1, 1, 1)             # sélectionné : plein éclat
		else:
			cell.modulate = Color(0.78, 0.78, 0.82)    # non sélectionné : légèrement estompé
		var chosen := id
		cell.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				Social.set_avatar(chosen)
				FriendsClient.push_avatar()                # propage le choix au service d'amis en ligne
				GameData.play_sfx("sfx_collect", -8.0)
				call_deferred("_show_friends"))
		row.add_child(cell)
	box.add_child(row)
	return box

## Avatar encadré d'un joueur à partir de son identifiant d'avatar (0..6) — système d'avatar
## UNIQUE, réutilisé partout (liste d'amis, demandes, invitations, lobby). Borné + repli L'Ombre.
func _friend_avatar(avatar_id: int, size: int) -> Control:
	var aid: int = clampi(avatar_id, 0, GameData.AVATAR_COUNT - 1)
	var av := GameData.build_avatar(GameData.fs(size), GameData.avatar_preset_texture(aid), not GameData.avatar_is_character(aid))
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return av

## Une ligne d'ami : pastille en ligne/hors ligne, nom, activité, inviter, retirer.
func _friend_row(f: Dictionary) -> Control:
	var code := String(f.get("code", ""))
	var online := bool(f.get("online", false))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
	# Avatar de l'ami : transmis par le service d'amis (entier borné). Repli propre sur L'Ombre
	# (id 0) pour un ancien profil sans champ avatar -> jamais de case vide, jamais tous identiques.
	var fav_id: int = clampi(int(f.get("avatar", 0)), 0, GameData.AVATAR_COUNT - 1)
	var av := GameData.build_avatar(GameData.fs(30), GameData.avatar_preset_texture(fav_id), not GameData.avatar_is_character(fav_id))
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(av)
	var dot := ColorRect.new(); dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UI.OK_GREEN if online else Color(0.4, 0.4, 0.45)
	h.add_child(dot)
	var nm := Label.new()
	var act := String(f.get("activity", ""))
	nm.text = String(f.get("name", code)) + ("  —  " + act if (online and act != "") else "")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", GameData.fs(17))
	nm.add_theme_color_override("font_color", UI.TEXT if online else UI.TEXT_DIM)
	h.add_child(nm)
	# Inviter (envoie mon adresse de session LAN) — utile surtout quand j'héberge.
	var inv := UI.make_button(GameData.L("fr_invite"), 100, 34, 15)
	inv.pressed.connect(func(): FriendsClient.invite(code, _local_ip()); inv.text = GameData.L("fr_invited"))
	h.add_child(inv)
	var rm := UI.make_button("✕", 44, 34, 16)
	rm.pressed.connect(func(): FriendsClient.remove_friend(code))
	h.add_child(rm)
	return h

## Meilleure adresse LAN locale (pour les invitations), repli sur 127.0.0.1.
func _local_ip() -> String:
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			return a
	return "127.0.0.1"

const ACH_CAT_LABELS := {
	"progression": {"fr": "Progression", "en": "Progression"},
	"combat": {"fr": "Combat", "en": "Combat"},
	"boss": {"fr": "Boss", "en": "Bosses"},
	"classes": {"fr": "Classes", "en": "Classes"},
	"exploration": {"fr": "Exploration", "en": "Exploration"},
	"collection": {"fr": "Collection", "en": "Collection"},
	"challenge": {"fr": "Défis", "en": "Challenges"},
	"secret": {"fr": "Secrets", "en": "Secrets"},
}

## Écran des succès : défilable, par catégorie, avec progression, cachés et titres.
func _show_achievements() -> void:
	var layer := _overlay()
	var v := layer.get_node("Back/V") as VBoxContainer
	var n_done := 0
	for id in GameData.ach_order:
		if GameData.has_achievement(id):
			n_done += 1
	var title := Label.new()
	title.text = "%s   %d / %d" % [GameData.L("achievements"), n_done, GameData.ach_order.size()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", GameData.fs(34))
	title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	v.add_child(title)
	# liste défilable
	var scroll := ScrollContainer.new()
	# Hauteur bornée par l'écran : titre et Retour restent visibles même en texte 140 %.
	var room := get_viewport().get_visible_rect().size.y - GameData.fs(52) - 40.0
	if not GameData.mobile_ui_active():
		room -= GameData.fs(46) + 40.0
	scroll.custom_minimum_size = Vector2(GameData.fs(900), room if GameData.mobile_ui_active() else minf(GameData.fs(540), room))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", GameData.fs(4))
	list.custom_minimum_size = Vector2(GameData.fs(900), 0)
	scroll.add_child(list)
	# regroupement par catégorie (ordre fixe)
	var by_cat := {}
	for id in GameData.ach_order:
		var c: String = GameData.ach_category(id)
		if not by_cat.has(c):
			by_cat[c] = []
		by_cat[c].append(id)
	var lang_en: bool = GameData.language == GameData.Language.EN
	for c in ACH_CAT_LABELS:
		if not by_cat.has(c):
			continue
		var done_c := 0
		for id in by_cat[c]:
			if GameData.has_achievement(id):
				done_c += 1
		var hdr := Label.new()
		hdr.text = "  %s   (%d/%d)" % [ACH_CAT_LABELS[c]["en" if lang_en else "fr"], done_c, by_cat[c].size()]
		hdr.add_theme_font_size_override("font_size", GameData.fs(21))
		hdr.add_theme_color_override("font_color", Color(0.6, 0.78, 0.95))
		list.add_child(hdr)
		for id in by_cat[c]:
			list.add_child(_ach_row(id))
	v.add_child(scroll)
	var back := Button.new()
	back.text = GameData.L("back")
	back.custom_minimum_size = Vector2(GameData.fs(360), GameData.fs(46))
	back.add_theme_font_size_override("font_size", GameData.fs(22))
	_style_menu_button(back)
	back.pressed.connect(_nav_back)
	v.add_child(back)
	back.visible = not GameData.mobile_ui_active()      # sur téléphone : Retour fixe en haut à gauche
	_ui = layer
	if back.visible:
		back.grab_focus()

## Une ligne de succès : état (débloqué/verrouillé/caché), nom, progression, titre-récompense.
func _ach_row(id: String) -> Control:
	var done: bool = GameData.has_achievement(id)
	var hidden: bool = GameData.ach_is_hidden(id) and not done
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.12, 0.08, 0.9) if done else Color(0.10, 0.10, 0.13, 0.75)
	sb.border_color = Color(0.85, 0.68, 0.3, 0.9) if done else Color(0.3, 0.3, 0.36, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 5; sb.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	# Indicateur d'état : pastille colorée (fiable, indépendante de la police) — or/violet/gris.
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(GameData.fs(14), GameData.fs(14))
	dot.color = Color(0.95, 0.75, 0.25) if done else (Color(0.55, 0.4, 0.75) if hidden else Color(0.35, 0.35, 0.42))
	var dotc := CenterContainer.new()
	dotc.add_child(dot)
	hb.add_child(dotc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	var name_l := Label.new()
	var nm: String = ("???" if hidden else GameData.ach_name(id))
	var t: String = GameData.title_text(id)
	if done and t != "":
		nm += "   ★ " + t                       # titre-récompense obtenu
	name_l.text = nm
	name_l.add_theme_font_size_override("font_size", GameData.fs(18))
	name_l.add_theme_color_override("font_color", Color(0.98, 0.88, 0.55) if done else Color(0.85, 0.85, 0.9))
	col.add_child(name_l)
	var desc_l := Label.new()
	desc_l.text = ("Succès caché" if hidden else GameData.ach_desc(id))
	desc_l.add_theme_font_size_override("font_size", GameData.fs(14))
	desc_l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))
	col.add_child(desc_l)
	# barre de progression (si verrouillé et non caché)
	if not done and not hidden:
		var pr: Array = GameData.ach_progress(id)
		if int(pr[1]) > 1:
			var bar := ProgressBar.new()
			bar.max_value = pr[1]
			bar.value = pr[0]
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, GameData.fs(10))
			col.add_child(bar)
			var frac := Label.new()
			frac.text = "%d / %d" % [pr[0], pr[1]]
			frac.add_theme_font_size_override("font_size", GameData.fs(12))
			frac.add_theme_color_override("font_color", Color(0.6, 0.6, 0.68))
			col.add_child(frac)
	hb.add_child(col)
	row.add_child(hb)
	return row

func _unhandled_input(event: InputEvent) -> void:
	# Raccourcis de test (BUILD DEBUG uniquement) : F10 au menu principal.
	if _state == State.MENU and GameData.dev_tools_enabled() and event is InputEventKey \
			and event.pressed and not event.echo and event.keycode == KEY_F10:
		_nav_goto(_show_dev_jump)
		get_viewport().set_input_as_handled()
		return
	var menu_open: bool = _ui != null and is_instance_valid(_ui)
	# Écran ouvert (menu, réglages, pause, confirmation...) : Échap / B = Retour, une page à la fois.
	if menu_open and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		if _state != State.MENU or not _nav.stack.is_empty():
			_nav_back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	if _ui and is_instance_valid(_ui):        # écran ouvert -> page précédente (ou reprise)
		_nav_back()
		return
	if _state != State.PLAYING and _state != State.HUB:
		return
	# Panneau du monde ouvert (inventaire, carte, boutique, forge, dialogue) : c'est LUI qui se ferme. Le
	# Retour d'Android n'active pas les raccourcis de boutons : la pause s'empilait, puis « Reprendre »
	# relançait le combat sous le panneau.
	if _current != null and is_instance_valid(_current) and _current.has_method("close_overlay") and _current.close_overlay():
		return
	# Coop : on ne fige PAS l'arbre (pause locale = désync réseau). Le jeu continue
	# de tourner sous le menu (standard des jeux coop). Solo : vraie pause de l'arbre.
	if not NetManager.active:
		get_tree().paused = true
	_nav.reset()
	_nav_goto(_open_pause_menu)

func _resume_from_pause() -> void:
	_clear_ui()
	_nav.reset()
	if not NetManager.active:
		get_tree().paused = false

## Construit le menu pause (réutilisé au retour depuis les Réglages).
func _open_pause_menu() -> void:
	var coop := NetManager.active
	var title := GameData.L("pause") + ("  (coop)" if coop else "")
	var opts: Array = [
		{"text": GameData.L("resume"), "cb": _resume_from_pause},
		{"text": GameData.L("achievements"), "cb": func(): _nav_goto(_show_achievements)},
		{"text": GameData.L("settings"), "cb": func(): _nav_goto(_show_settings)},
	]
	# Recommencer la run (solo uniquement : repart au campement de la même difficulté).
	if not coop and not GameData.daily_mode and _state == State.PLAYING:
		opts.append({"text": GameData.L("restart_run"), "cb": func(): _nav_goto(_confirm_restart_run)})
	# Retour au menu principal AVEC CONFIRMATION (coop : quitte la session).
	if coop:
		opts.append({"text": GameData.L("main_menu"), "cb": _end_coop})
	else:
		opts.append({"text": GameData.L("main_menu"), "cb": func(): _nav_goto(_confirm_leave_menu)})
	# Quitter le jeu directement depuis la pause (avec confirmation), sans repasser par le menu.
	opts.append({"text": GameData.L("quit"), "cb": func(): _nav_goto(_confirm_quit_pause)})
	_ui = _make_screen(title, opts, false, Color(0, 0, 0, 0.55 if coop else 0.72))
	# Fondu d'ouverture + rappel des touches en pied.
	for ch in _ui.get_children():
		if ch is CenterContainer:
			ch.modulate.a = 0.0
			var tw := _ui.create_tween()
			tw.tween_property(ch, "modulate:a", 1.0, 0.18)
			break
	var hint := Label.new()
	hint.text = GameData.L("pause_hint") % GameData.prompt_key("pause")
	hint.visible = not GameData.touch_controls_enabled()      # aucun clavier à rappeler
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", GameData.fs(16))
	hint.add_theme_color_override("font_color", UI.TEXT_DIM)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -40; hint.offset_bottom = -14
	_ui.add_child(hint)

## Confirmation avant de quitter la run vers le menu principal (action importante).
## « Recommencer la run » repart désormais VRAIMENT de zéro (monde 1, sans stuff, comme le jeu
## d'origine) : action destructrice -> confirmation, sur le modèle de « quitter vers le menu ».
func _confirm_restart_run() -> void:
	_ui = _make_screen(GameData.L("confirm_restart"), [
		{"text": GameData.L("yes"), "cb": func(): _clear_ui(); get_tree().paused = false; _begin_new_run_at_camp()},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0, 0, 0, 0.82))

func _confirm_leave_menu() -> void:
	_ui = _make_screen(GameData.L("confirm_leave"), [
		{"text": GameData.L("yes"), "cb": func(): _save_now(); get_tree().paused = false; _show_menu()},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0, 0, 0, 0.82))

## Onboarding : rappel des commandes. Refermé, il rend la main au jeu (campement) ou aux Réglages.
func _show_tutorial() -> void:
	if not GameData.tutorial_seen:
		GameData.tutorial_seen = true
		GameData.save_meta()
	var touch := "_touch" if GameData.touch_controls_enabled() else ""
	var lines := [
		GameData.L("tuto_move" + touch),
		GameData.L("tuto_attack" + touch),
		GameData.L("tuto_dash" + touch),
		GameData.L("tuto_interact" + touch),
		"",
		GameData.L("tuto_goal"),
	]
	_ui = _make_screen(GameData.L("tuto_title"), [
		{"text": GameData.L("tuto_got_it"), "cb": _nav_back},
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
	# Le texte défile : titre, Licences et Retour restent à l'écran.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(900, get_viewport().get_visible_rect().size.y - 230.0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	v.add_child(scroll)
	# Bouton « Licences » (obligation : afficher les licences tierces, dont Godot MIT).
	var lic_btn := Button.new()
	lic_btn.text = GameData.L("licenses")
	lic_btn.custom_minimum_size = Vector2(360, 46)
	lic_btn.add_theme_font_size_override("font_size", 22)
	lic_btn.pressed.connect(func(): _nav_goto(_show_licenses))
	v.add_child(lic_btn)
	var back_btn := Button.new()
	back_btn.text = GameData.L("back")
	back_btn.custom_minimum_size = Vector2(360, 50)
	back_btn.add_theme_font_size_override("font_size", 24)
	back_btn.pressed.connect(_nav_back)
	back_btn.visible = not GameData.mobile_ui_active()
	v.add_child(back_btn)
	_ui = layer
	_focus_first(v)

## Écran « Licences » : licences tierces du moteur Godot (obligation MIT/ASSIMP/etc.) +
## attributions du jeu. Texte défilable.
func _show_licenses() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("licenses"), 16, 760.0)
	var v: VBoxContainer = panel.body
	_as_back(panel.close)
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
		{"text": GameData.L("back"), "cb": _nav_back},
	])

## Confirmation de « Quitter le jeu » depuis la PAUSE : annuler revient au menu pause
## (sans abandonner la run vers le menu principal), le jeu restant en pause.
func _confirm_quit_pause() -> void:
	_ui = _make_screen(GameData.L("quit_confirm"), [
		{"text": GameData.L("quit"), "cb": func(): _save_now(); get_tree().quit()},
		{"text": GameData.L("back"), "cb": _nav_back},
	], false, Color(0, 0, 0, 0.82))

## Multijoueur désactivé pour le moment : annoncé comme fonctionnalité à venir.
## (Le flux coop complet reste dans le code — il suffira de rebrancher `_show_multiplayer`
## sur le bouton du menu pour le réactiver.)
func _show_multiplayer_soon() -> void:
	_ui = _make_screen(GameData.L("multiplayer"),
		[{"text": GameData.L("back"), "cb": _nav_back}],
		false, Color(0.06, 0.05, 0.08, 1.0), [GameData.L("coop_soon")])

func _show_multiplayer() -> void:
	_ui = _make_screen(GameData.L("multiplayer"), [
		{"text": GameData.L("host"), "cb": _do_host},
		{"text": GameData.L("join"), "cb": func(): _nav_goto(_show_join)},
		{"text": GameData.L("back"), "cb": _nav_back},
	])

func _do_host() -> void:
	if NetManager.host_game() == "":
		_nav_goto(_show_lobby)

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
			_nav_goto(_show_lobby))
	v.add_child(connect_btn)
	var back_btn := Button.new()
	back_btn.text = GameData.L("back")
	back_btn.custom_minimum_size = Vector2(360, 50)
	back_btn.add_theme_font_size_override("font_size", 24)
	back_btn.pressed.connect(_nav_back)
	back_btn.visible = not GameData.mobile_ui_active()
	v.add_child(back_btn)
	_ui = layer
	_focus_first(v)

## Ambiance PERSISTANTE du lobby (fond dégradé, braises, torches, musique).
## Créée une seule fois en entrant dans le lobby → survit aux reconstructions de l'UI
## (évite tout scintillement du décor quand un joueur change de classe / se met prêt).
func _ensure_lobby_ambience() -> void:
	if _lobby_fx != null and is_instance_valid(_lobby_fx):
		return
	_lobby_fx = CanvasLayer.new()
	_lobby_fx.layer = 9                      # sous l'UI du lobby (overlay = 10)
	_lobby_fx.set_meta("fullscreen_fx", true)   # fond décoratif : tout l'écran
	_lobby_fx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_lobby_fx)
	# Fond dégradé vertical (violet sombre -> presque noir).
	var grad := Gradient.new()
	grad.set_color(0, Color(0.10, 0.07, 0.14))
	grad.set_color(1, Color(0.03, 0.03, 0.05))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0); gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 256; gt.height = 256
	var bg := TextureRect.new()
	bg.texture = gt
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_fx.add_child(bg)
	# Braises qui montent (particules d'ambiance).
	var emb := CPUParticles2D.new()
	emb.amount = 40
	emb.lifetime = 6.0
	emb.position = Vector2(640, 760)
	emb.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emb.emission_rect_extents = Vector2(680, 10)
	emb.direction = Vector2(0, -1)
	emb.gravity = Vector2(0, -12)
	emb.initial_velocity_min = 10.0; emb.initial_velocity_max = 30.0
	emb.scale_amount_min = 1.5; emb.scale_amount_max = 3.5
	emb.color = Color(1.0, 0.6, 0.25, 0.7)
	emb.z_index = 1
	_lobby_fx.add_child(emb)
	# Deux halos de torche qui pulsent (gauche/droite).
	for sx in [180.0, 1100.0]:
		var glow := Sprite2D.new()
		glow.texture = GameData.light_texture()
		glow.position = Vector2(sx, 230)
		glow.modulate = Color(1.0, 0.55, 0.2, 0.5)
		glow.scale = Vector2(2.2, 2.2)
		_lobby_fx.add_child(glow)
		var tw := glow.create_tween().set_loops()
		tw.tween_property(glow, "modulate:a", 0.32, 1.1).set_trans(Tween.TRANS_SINE)
		tw.tween_property(glow, "modulate:a", 0.55, 1.1).set_trans(Tween.TRANS_SINE)
	GameData.play_music("res://assets/sounds/music_menu.ogg", "res://assets/sounds/music.ogg")

func _clear_lobby_ambience() -> void:
	if _lobby_fx != null and is_instance_valid(_lobby_fx):
		_lobby_fx.queue_free()
	_lobby_fx = null
	_lobby_peer_count = -1

func _show_lobby() -> void:
	_state = State.LOBBY
	DiscordPresence.set_presence(GameData.L("rp_lobby"), GameData.L("rp_lobby_sub"))
	_ensure_lobby_ambience()
	# Sons d'arrivée / départ (comparaison du nombre de joueurs entre deux refreshes).
	var n := NetManager.peers.size()
	if _lobby_peer_count >= 0 and n != _lobby_peer_count:
		GameData.play_sfx("collect" if n > _lobby_peer_count else "hit", -4.0)
	_lobby_peer_count = n
	_clear_ui()
	var layer := _overlay()
	# Fond de l'overlay semi-transparent → laisse voir l'ambiance (braises, torches) derrière.
	for c in layer.get_children():
		if c is ColorRect:
			(c as ColorRect).color = Color(0.03, 0.03, 0.05, 0.42)
			break
	var v := layer.get_node("Back/V")
	var title := Label.new()
	title.text = GameData.L("lobby")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", UI.GOLD_L)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(title)
	# Aperçu des skins : UN emplacement par joueur, espacement régulier, reconstruit À CHAQUE
	# refresh sous _ui (queue_free'd par _clear_ui) → aucune superposition ni skin résiduel,
	# quel que soit le nombre de joueurs, les arrivées/départs, les changements de classe.
	var skins := HBoxContainer.new()
	skins.add_theme_constant_override("separation", 18)
	skins.alignment = BoxContainer.ALIGNMENT_CENTER
	_lobby_slots.clear()
	for id in NetManager.peers:
		var pr: Dictionary = NetManager.peers[id]
		var slot := _lobby_skin_slot(int(id), pr)
		_lobby_slots[int(id)] = slot
		skins.add_child(slot)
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
	# Emotes (sociales) : chaque emote joue une bulle + une fioriture sur ton perso (diffusée en coop).
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 6)
	eh.alignment = BoxContainer.ALIGNMENT_CENTER
	var en := GameData.language == GameData.Language.EN
	for ei in EMOTES.size():
		var eb := Button.new()
		eb.text = EMOTES[ei][1 if en else 0]
		eb.add_theme_font_size_override("font_size", GameData.fs(15))
		eb.custom_minimum_size = Vector2(GameData.fs(92), GameData.fs(34))
		_style_menu_button(eb)
		var idx := ei
		eb.pressed.connect(func(): NetManager.send_emote(idx))
		eh.add_child(eb)
	v.add_child(eh)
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
	# Boucle et monde de départ : réglés par l'hôte, affichés à tous.
	var loop_txt := "%s : %s" % [GameData.L("loop_lbl"), GameData.loop_world_text(NetManager.start_loop)]
	if NetManager.is_host:
		var lrow := HBoxContainer.new()
		lrow.alignment = BoxContainer.ALIGNMENT_CENTER
		lrow.add_theme_constant_override("separation", 10)
		var lb := UI.make_button(loop_txt, 360, 44, 20)
		lb.pressed.connect(func(): _nav_goto(_show_coop_loop))
		lrow.add_child(lb)
		var pt := GameData.load_coop_point()
		if not pt.is_empty() and int(pt.loop) != NetManager.start_loop:
			var cb := UI.make_button(GameData.L("coop_continue") % GameData.loop_world_text(int(pt.loop)), 360, 44, 18)
			cb.pressed.connect(func():
				NetManager.set_start_loop(int(pt.loop))
				_show_lobby())
			lrow.add_child(cb)
		v.add_child(lrow)
	else:
		var ll := Label.new()
		ll.text = loop_txt
		ll.add_theme_font_size_override("font_size", 20)
		v.add_child(ll)
	# Démarrer (hôte seulement).
	if NetManager.is_host:
		var start_btn := Button.new()
		start_btn.custom_minimum_size = Vector2(360, 50)
		start_btn.add_theme_font_size_override("font_size", 24)
		if NetManager.all_ready():
			start_btn.text = GameData.L("start")
			# Désactive dès le clic (retour visuel + anti double-lancement) puis démarre.
			start_btn.pressed.connect(func():
				start_btn.disabled = true
				start_btn.text = GameData.L("launching")
				NetManager.start_game())
		else:
			start_btn.text = GameData.L("waiting_ready")
			start_btn.disabled = true
		v.add_child(start_btn)
	var leave_btn := Button.new()
	leave_btn.text = GameData.L("leave_lobby")
	leave_btn.custom_minimum_size = Vector2(360, 46)
	leave_btn.add_theme_font_size_override("font_size", 22)
	leave_btn.pressed.connect(_nav_back)
	v.add_child(leave_btn)
	_ui = layer
	_focus_first(v)

## Un emplacement d'aperçu de joueur VIVANT : perso animé (idle + respiration + fioritures
## occasionnelles décalées), socle, halo si prêt, repère « hôte », titre de succès, nom,
## classe, état. Reconstruit à chaque refresh (pas de résidu). `pr` = données du peer.
func _lobby_skin_slot(id: int, pr: Dictionary) -> Control:
	var class_idx := int(pr.get("class", 0))
	var pname := String(pr.get("name", "?"))
	var ready := bool(pr.get("ready", false))
	var title := String(pr.get("title", ""))
	var is_host := (id == 1)
	# Panneau bordé : vert si prêt, or si hôte, neutre sinon → lecture de groupe immédiate.
	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.11, 0.10, 0.15, 0.92)
	psb.border_color = UI.OK_GREEN if ready else (UI.GOLD if is_host else Color(0.42, 0.4, 0.32, 0.7))
	psb.set_border_width_all(3 if (ready or is_host) else 2)
	psb.set_corner_radius_all(8)
	psb.set_content_margin_all(GameData.fs(8))
	panel.add_theme_stylebox_override("panel", psb)
	var slot := VBoxContainer.new()
	slot.custom_minimum_size = Vector2(150, 188)
	# Repère « hôte » (chef de groupe).
	var host_lbl := Label.new()
	host_lbl.text = GameData.L("host_tag") if is_host else " "
	host_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_lbl.add_theme_font_size_override("font_size", GameData.fs(13))
	host_lbl.add_theme_color_override("font_color", UI.GOLD_L)
	slot.add_child(host_lbl)
	# Photo de profil encadrée du joueur (identité visuelle en lobby). L'avatar CHOISI par chaque
	# joueur est transmis en réseau (entier dans les identités de pairs) -> chacun voit le bon.
	var av_id: int = int(pr.get("avatar", 0))
	var av_row := CenterContainer.new()
	av_row.add_child(GameData.build_avatar(GameData.fs(40), GameData.avatar_preset_texture(av_id), not GameData.avatar_is_character(av_id)))
	slot.add_child(av_row)
	var box := Control.new()
	box.custom_minimum_size = Vector2(150, 118)
	# Socle (ombre au sol) sous les pieds.
	var ped := ColorRect.new()
	ped.color = Color(0, 0, 0, 0.28)
	ped.size = Vector2(84, 16); ped.position = Vector2(33, 104)
	box.add_child(ped)
	# Halo VERT derrière le perso si prêt (effet visuel discret autour du sélectionné).
	if ready:
		var glow := Sprite2D.new()
		glow.texture = GameData.light_texture()
		glow.position = Vector2(75, 70)
		glow.modulate = Color(0.4, 0.95, 0.5, 0.45)
		glow.scale = Vector2(1.5, 1.5)
		box.add_child(glow)
		var gtw := glow.create_tween().set_loops()
		gtw.tween_property(glow, "scale", Vector2(1.7, 1.7), 0.8).set_trans(Tween.TRANS_SINE)
		gtw.tween_property(glow, "scale", Vector2(1.5, 1.5), 0.8).set_trans(Tween.TRANS_SINE)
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
			_animate_lobby_char(a, frames)
			panel.set_meta("sprite", a)   # pour les fioritures d'emote
	slot.add_child(box)
	var nl := Label.new()
	nl.text = pname
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.add_theme_font_size_override("font_size", GameData.fs(18))
	nl.add_theme_color_override("font_color", UI.TEXT)
	slot.add_child(nl)
	# Titre de succès (le cas échéant).
	if title != "":
		var tl := Label.new()
		tl.text = title
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", GameData.fs(12))
		tl.add_theme_color_override("font_color", Color(0.8, 0.7, 0.95))
		slot.add_child(tl)
	var cl := Label.new()
	cl.text = GameData.class_display(class_idx)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", GameData.fs(15))
	cl.add_theme_color_override("font_color", UI.AMBER)
	slot.add_child(cl)
	var st := Label.new()
	st.text = GameData.L("ready") if ready else GameData.L("not_ready")
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_font_size_override("font_size", GameData.fs(13))
	st.add_theme_color_override("font_color", UI.OK_GREEN if ready else UI.TEXT_DIM)
	slot.add_child(st)
	panel.add_child(slot)
	# Apparition : léger pop + fondu (réaction à l'arrivée / au refresh).
	panel.modulate = Color(1, 1, 1, 0)
	panel.pivot_offset = Vector2(79, 100)
	panel.scale = Vector2(0.85, 0.85)
	var ptw := panel.create_tween().set_parallel(true)
	ptw.tween_property(panel, "modulate:a", 1.0, 0.25)
	ptw.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return panel

## Donne vie à un perso du lobby : respiration (petit balancement vertical, phase aléatoire)
## + fioritures occasionnelles décalées (joue « attack » puis revient à idle), si disponible.
func _animate_lobby_char(a: AnimatedSprite2D, frames: SpriteFrames) -> void:
	var base_y := a.position.y
	var bob := a.create_tween().set_loops()
	bob.tween_interval(randf() * 1.2)                       # phase décalée → pas tous synchrones
	bob.tween_property(a, "position:y", base_y - 3.0, 1.1).set_trans(Tween.TRANS_SINE)
	bob.tween_property(a, "position:y", base_y, 1.1).set_trans(Tween.TRANS_SINE)
	if not frames.has_animation("attack"):
		return
	# Au bout de l'attaque, on repart en idle (attack est non-bouclée).
	a.animation_finished.connect(func():
		if a.animation != "idle":
			a.play("idle"))
	var t := Timer.new()
	t.one_shot = false
	t.autostart = true                                     # démarre à l'entrée dans l'arbre
	t.wait_time = randf_range(4.0, 9.0)                     # fioriture occasionnelle, décalée
	t.timeout.connect(func():
		if is_instance_valid(a) and a.animation == "idle":
			a.play("attack")
		t.wait_time = randf_range(5.0, 11.0))
	a.add_child(t)

## Affiche une emote au-dessus de l'emplacement du joueur `id` + fioriture du perso.
func _play_lobby_emote(id, e) -> void:
	if _state != State.LOBBY:
		return
	# Sécurité : l'index d'emote vient d'un RPC `any_peer` (client potentiellement malveillant).
	# Sans cette borne, un `_emote_rpc(9999)` forgé indexait EMOTES hors limites -> crash de TOUS
	# les postes (l'emote est diffusée en call_local). On ignore tout index invalide.
	var ei := int(e)
	if ei < 0 or ei >= EMOTES.size():
		GameData.sec_log("emote_oob", int(id), "e=%d" % ei)   # index forgé (aurait crashé) : ignoré
		return
	var slot = _lobby_slots.get(int(id))
	if slot == null or not is_instance_valid(slot):
		return
	GameData.play_sfx("collect", -2.0)
	var en := GameData.language == GameData.Language.EN
	var bubble := Label.new()
	bubble.top_level = true           # ignore la mise en page du conteneur → position libre
	bubble.text = EMOTES[int(e)][1 if en else 0]
	bubble.add_theme_font_size_override("font_size", GameData.fs(22))
	bubble.add_theme_color_override("font_color", EMOTES[int(e)][2])
	bubble.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	bubble.add_theme_constant_override("outline_size", 6)
	slot.add_child(bubble)
	bubble.global_position = slot.global_position + Vector2(GameData.fs(30), -GameData.fs(18))
	var tw := bubble.create_tween()
	tw.tween_property(bubble, "global_position:y", bubble.global_position.y - GameData.fs(28), 1.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(bubble, "modulate:a", 0.0, 1.0)
	tw.tween_callback(bubble.queue_free)
	# Fioriture : le perso joue « attack » une fois.
	var spr = slot.get_meta("sprite", null)
	if spr != null and is_instance_valid(spr) and spr.sprite_frames != null and spr.sprite_frames.has_animation("attack"):
		spr.play("attack")

func _on_players_changed() -> void:
	if _state == State.LOBBY and _nav.cur == Callable(self, "_show_lobby"):
		_show_lobby()

func _on_net_failed() -> void:
	if _state == State.LOBBY:
		_leave_lobby()                 # page d'où l'on tentait de rejoindre : l'adresse reste à portée
	else:
		_show_menu()
	_show_toast(GameData.L("net_failed"))

## Versions différentes. Hôte : simple bannière, le salon continue. Invité : écran qui dit quel poste
## mettre à jour, puis retour à la page d'où il rejoignait.
func _on_version_refused(theirs: String) -> void:
	var mine := NetManager.version_text()
	if NetManager.is_host:
		_show_toast(GameData.L("ver_refused_old") if theirs == "" else GameData.L("ver_refused") % [theirs, mine], 5.0)
		return
	if _state == State.LOBBY:
		_leave_lobby()
	var lines: Array = [GameData.L("ver_both") % [theirs if theirs != "" else GameData.L("ver_old"), mine],
		GameData.L("ver_help")]
	_ui = _make_screen(GameData.L("ver_title"), [
		{"text": GameData.L("back"), "cb": func():
			if _nav.cur.is_valid(): _nav.cur.call()
			else: _show_menu()},
	], false, Color(0.2, 0.1, 0.08, 0.96), lines)

## L'hôte a quitté en cours de partie : on nettoie et on affiche un message dédié.
func _on_host_left() -> void:
	_state = State.MENU
	_clear_current()
	_nav_reset_root()
	get_tree().paused = false
	_ui = _make_screen(GameData.L("host_left_title"), [
		{"text": GameData.L("multiplayer"), "cb": func(): _nav_goto(_show_multiplayer)},
		{"text": GameData.L("main_menu"), "cb": _show_menu},
	], false, Color(0.25, 0.1, 0.1, 0.9), [GameData.L("host_left_help1"), GameData.L("host_left_help2")])

func _start_coop() -> void:
	GameData.launch_step("game_started reçu -> initialisation COOP", "mode=%d peers=%d" % [NetManager.coop_mode, NetManager.peers.size()])
	_state = State.PLAYING
	_clear_ui()
	_clear_current()
	_nav.reset()
	_clear_lobby_ambience()
	get_tree().paused = false
	DiscordPresence.set_presence(GameData.L("rp_coop"), "%d %s" % [NetManager.peers.size(), GameData.L("rp_players")])
	# Route vers le mode choisi par l'hôte (synchronisé) : partagé ou énigmes.
	var scene := COOP_PUZZLE_SCENE if NetManager.coop_mode == 1 else COOP_SCENE
	_current = scene.instantiate()
	if _current != null:
		_current.name = "CoopSession"     # même chemin de nœud sur tous les postes (RPC, réplication)
	if _current == null:
		GameData.launch_step("ÉCHEC : monde COOP non instancié -> retour menu")
		_end_coop()
		return
	_current.session_ended.connect(_on_coop_finished)
	add_child(_current)
	_current.process_mode = Node.PROCESS_MODE_PAUSABLE   # coop : l'arbre n'est jamais figé -> tourne normalement
	GameData.launch_step("Monde COOP opérationnel (gameplay actif)")

## Quitter la session (menu pause).
func _end_coop() -> void:
	NetManager.leave()
	_show_menu()

## Monde coop terminé (victoire ou défaite) : retour au SALON, connexion gardée. L'hôte y trouve le
## monde suivant déjà choisi ; sans connexion, retour au menu.
func _on_coop_finished() -> void:
	if NetManager.is_host:
		NetManager.start_loop = int(GameData.load_coop_point().get("loop", 0))
	if not NetManager.back_to_lobby():
		_end_coop()
		return
	_state = State.LOBBY
	_clear_ui()
	_clear_current()
	get_tree().paused = false
	_nav.reset(_show_multiplayer)
	_nav_goto(_show_lobby)

## Salon : l'hôte choisit la boucle du groupe, parmi celles que SON profil a débloquées.
func _show_coop_loop() -> void:
	_loop_sel = clampi(NetManager.start_loop / GameData.WORLD_COUNT, 0, GameData.coop_unlocked_tier())
	_build_loop_choice(GameData.coop_unlocked_tier(), maxi(GameData.max_loop, GameData.coop_max_loop), func(t: int):
		NetManager.set_start_loop(t * GameData.WORLD_COUNT)
		_nav_back())

## Base d'overlay plein écran (fond + VBox centré) pour les écrans construits à la main.
func _overlay() -> CanvasLayer:
	_clear_ui()
	var layer := CanvasLayer.new()
	layer.set_meta("menu_screen", true)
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
var _settings_tab: int = 0     # 0=Vidéo  1=Audio  2=Gameplay (comme la version SFML)

func _show_settings() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("settings"), 11, 640.0)
	var layer: CanvasLayer = panel.layer
	var v: VBoxContainer = panel.body
	# --- Barre d'onglets Vidéo / Audio / Jeu ---
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	var tab_names := [GameData.L("tab_video"), GameData.L("tab_audio"), GameData.L("tab_gameplay"), GameData.L("tab_interface")]
	for i in 4:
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
			v.add_child(_slider_row(GameData.L("opt_master"), GameData.master_volume,
				func(val): GameData.master_volume = val; GameData.apply_audio_volumes()))
			v.add_child(_slider_row(GameData.L("music"), GameData.music_volume,
				func(val): GameData.music_volume = val; GameData.apply_audio_volumes()))
			v.add_child(_slider_row(GameData.L("sfx"), GameData.sfx_volume,
				func(val): GameData.sfx_volume = val; GameData.apply_audio_volumes()))
			v.add_child(_slider_row(GameData.L("opt_ui_volume"), GameData.ui_volume,
				func(val): GameData.ui_volume = val; GameData.play_ui()))   # aperçu sonore au glissement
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
			v.add_child(_opt_toggle(GameData.L("aim_marker"), GameData.aim_marker,
				func(): GameData.aim_marker = not GameData.aim_marker))
			v.add_child(_opt_toggle(GameData.L("opt_rumble"), GameData.rumble_enabled,
				func(): GameData.rumble_enabled = not GameData.rumble_enabled; GameData.rumble(0.4, 0.6, 0.2)))
			v.add_child(_slider_row(GameData.L("opt_shake_intensity"), GameData.shake_intensity,
				func(val): GameData.shake_intensity = val, "%", 0.0, 150.0))
			v.add_child(_slider_row(GameData.L("opt_rumble_intensity"), GameData.rumble_intensity,
				func(val): GameData.rumble_intensity = val; GameData.rumble(0.4, 0.6, 0.2), "%", 0.0, 150.0))
			v.add_child(_menu_action(GameData.L("controls"), func(): _nav_goto(_show_controls)))
			v.add_child(_menu_action(GameData.L("tuto_show"), func(): _nav_goto(_show_tutorial)))
			# Commandes TACTILES (mobile ; « Activées » permet aussi une tablette/écran tactile PC).
			v.add_child(_opt_dropdown(GameData.L("opt_touch"),
				[GameData.L("touch_auto"), GameData.L("touch_on"), GameData.L("touch_off")], GameData.touch_mode,
				func(idx): GameData.touch_mode = idx; call_deferred("_show_settings")))
			v.add_child(_menu_action(GameData.L("transfer_title"), func(): _nav_goto(_show_transfer)))
			if GameData.touch_controls_enabled():
				v.add_child(_opt_toggle(GameData.L("opt_touch_left"), GameData.touch_left_handed,
					func(): GameData.touch_left_handed = not GameData.touch_left_handed))
				v.add_child(_menu_action(GameData.L("touch_layout"), _open_touch_editor))
		3:   # ---------------- INTERFACE ----------------
			# Taille de l'interface / lisibilité.
			v.add_child(_opt_dropdown(GameData.L("opt_ui_scale"), ["85 %", "100 %", "120 %", "140 %"],
				GameData.TEXT_SCALES.find(GameData.text_scale),
				func(idx): GameData.text_scale = GameData.TEXT_SCALES[idx]; call_deferred("_show_settings")))
			v.add_child(_opt_dropdown(GameData.L("opt_colorblind"),
				[GameData.L("cb_off"), GameData.L("cb_prot"), GameData.L("cb_deut"), GameData.L("cb_trit")],
				GameData.colorblind,
				func(idx): GameData.colorblind = idx; GameData.apply_colorblind()))
			# Éléments du HUD.
			v.add_child(_opt_toggle(GameData.L("opt_damage_numbers"), GameData.damage_numbers,
				func(): GameData.damage_numbers = not GameData.damage_numbers))
			v.add_child(_opt_toggle(GameData.L("opt_minimap"), GameData.show_minimap,
				func(): GameData.show_minimap = not GameData.show_minimap))
			v.add_child(_opt_toggle(GameData.L("opt_hdchars"), GameData.hd_characters,
				func(): GameData.hd_characters = not GameData.hd_characters))
			v.add_child(_opt_toggle(GameData.L("opt_show_fps"), GameData.show_fps,
				func(): GameData.show_fps = not GameData.show_fps))
			v.add_child(_slider_row(GameData.L("opt_brightness"), GameData.brightness,
				func(val): GameData.brightness = val; GameData.apply_live_video(), "%", 70.0, 130.0))
		_:   # ---------------- VIDÉO ----------------
			_gfx_section(v)
			# Fenêtre / résolution : notions de BUREAU (sur mobile l'écran est natif et plein écran).
			if not GameData.is_mobile():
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
				func(): GameData.set_shaders(not GameData.shaders_enabled); call_deferred("_show_settings")))
			v.add_child(_opt_dropdown(GameData.L("opt_particles"),
				[GameData.gfx_name(0), GameData.gfx_name(1), GameData.gfx_name(2), GameData.gfx_name(3)], GameData.particle_level,
				func(idx): GameData.particle_level = idx; call_deferred("_show_settings")))
			v.add_child(_opt_dropdown(GameData.L("opt_lighting"),
				[GameData.L("lighting_dark"), GameData.L("lighting_full")], (0 if GameData.dark_lighting else 1),
				func(idx): GameData.dark_lighting = (idx == 0); GameData.apply_live_video()))
			v.add_child(_opt_toggle(GameData.L("opt_dynlights"), GameData.dynamic_lights,
				func(): GameData.set_dynamic_lights(not GameData.dynamic_lights); call_deferred("_show_settings")))
			v.add_child(_opt_dropdown(GameData.L("opt_torch_shadows"),
				[GameData.L("gfx_sh0"), GameData.L("gfx_sh1"), GameData.L("gfx_sh2")], GameData.torch_shadows,
				func(idx): GameData.set_torch_shadows(idx); call_deferred("_show_settings")))
			v.add_child(_opt_toggle(GameData.L("opt_hdchars"), GameData.hd_characters,
				func(): GameData.hd_characters = not GameData.hd_characters))

	# Accès au Laboratoire (options secrètes) — visible seulement une fois découvert.
	if Secret.unlocked:
		var sep2 := Control.new(); sep2.custom_minimum_size = Vector2(0, 6); v.add_child(sep2)
		var lab := UI.make_button(GameData.L("lab_btn"), 360, 44, 20)
		lab.add_theme_color_override("font_color", Color(0.75, 0.95, 0.6))
		lab.pressed.connect(func(): _nav_goto(_show_secret))
		v.add_child(lab)
	_as_back(panel.close)
	_ui = layer
	_focus_first(v)

## Haut de l'onglet Vidéo : rendu OG / NEXT, un profil pour CHACUN, ce qu'il active vraiment et les
## mesures en direct. Les réglages fins (torche, particules…) restent plus bas : y toucher affiche
## « Personnalisé ».
func _gfx_section(v: VBoxContainer) -> void:
	var rec: Dictionary = GameData.Gfx.recommend(GameData.is_mobile())
	# OG (2D d'origine) / NEXT (rendu 3D complet : campement, salles, boss, coop).
	v.add_child(_opt_dropdown(GameData.L("opt_render_mode"),
		[GameData.L("render_og"), GameData.L("render_next")], GameData.render_mode,
		func(idx): GameData.render_mode = idx; call_deferred("_show_settings")))
	if not rec.next_ok and GameData.render_mode == GameData.RenderMode.NEXT:
		v.add_child(_gfx_note(GameData.L("gfx_next_hard"), Color(1.0, 0.7, 0.4)))
	var names := [GameData.gfx_name(0), GameData.gfx_name(1), GameData.gfx_name(2), GameData.gfx_name(3)]
	var cur: int = GameData.og_profile()
	v.add_child(_opt_dropdown(GameData.L("opt_og_profile"), names + ([GameData.gfx_name(-1)] if cur < 0 else []), cur if cur >= 0 else 4,
		func(idx):
			if idx < 4:
				GameData.apply_og_profile(idx)
			call_deferred("_show_settings")))
	v.add_child(_gfx_note(GameData.gfx_details(false), Color(0.75, 0.72, 0.68)))
	v.add_child(_opt_dropdown(GameData.L("opt_next_quality"), names, GameData.next_quality,
		func(idx): GameData.next_quality = idx; call_deferred("_show_settings")))
	v.add_child(_gfx_note(GameData.gfx_details(true), Color(0.75, 0.72, 0.68)))
	v.add_child(_menu_action(GameData.L("gfx_auto"), func():
		GameData.apply_recommended_gfx()
		GameData.save_settings()
		call_deferred("_show_settings")))
	v.add_child(_gfx_note(GameData.L("gfx_auto_done") % [GameData.gfx_name(rec.og), GameData.gfx_name(rec.next)], Color(0.75, 0.72, 0.68)))
	var perf := _gfx_note(GameData.perf_line(), Color(0.6, 1.0, 0.6))
	var tm := Timer.new()
	tm.wait_time = 0.5
	tm.autostart = true
	tm.timeout.connect(func(): perf.text = GameData.perf_line())
	perf.add_child(tm)
	v.add_child(perf)

func _gfx_note(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", GameData.fs(15))
	l.add_theme_color_override("font_color", col)
	return l

## Codex : fragments de lore découverts (narration environnementale par la progression).
func _show_codex() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("codex"), 18, 720.0)
	var v: VBoxContainer = panel.body
	_as_back(panel.close)
	var prog := Label.new()
	prog.text = GameData.L("codex_progress") % [GameData.found_lore.size(), GameData.LORE_FRAGMENTS.size()]
	prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prog.add_theme_font_size_override("font_size", GameData.fs(17))
	prog.add_theme_color_override("font_color", UI.AMBER)
	v.add_child(prog)
	v.add_child(HSeparator.new())
	for id in GameData.LORE_ORDER:
		var found := GameData.has_lore(id)
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.10, 0.15, 0.9)
		sb.border_color = UI.GOLD if found else Color(0.3, 0.3, 0.36, 0.6)
		sb.set_border_width_all(1); sb.set_corner_radius_all(8); sb.set_content_margin_all(GameData.fs(10))
		card.add_theme_stylebox_override("panel", sb)
		var cv := VBoxContainer.new()
		var tl := Label.new()
		tl.text = GameData.lore_title(id) if found else "???"
		tl.add_theme_font_size_override("font_size", GameData.fs(19))
		tl.add_theme_color_override("font_color", UI.GOLD_L if found else UI.TEXT_DIM)
		cv.add_child(tl)
		var bl := Label.new()
		bl.text = GameData.lore_text(id) if found else GameData.L("lore_locked")
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.custom_minimum_size = Vector2(GameData.fs(640), 0)
		bl.add_theme_font_size_override("font_size", GameData.fs(15))
		bl.add_theme_color_override("font_color", UI.TEXT if found else Color(0.5, 0.5, 0.56))
		cv.add_child(bl)
		card.add_child(cv)
		v.add_child(card)
	_ui = panel.layer

## Écran du « Laboratoire » : options secrètes par catégorie (effets réels, isolés).
func _show_secret() -> void:
	_clear_ui()
	var panel := GameData.build_menu_panel(self, GameData.L("lab_title"), 20, 720.0)
	var layer: CanvasLayer = panel.layer
	layer.layer = 110          # au-dessus du post-traitement (95) → reste lisible
	var v: VBoxContainer = panel.body
	# Avertissement général.
	var warn := Label.new()
	warn.text = GameData.L("lab_warn")
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.custom_minimum_size = Vector2(GameData.fs(640), 0)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.add_theme_font_size_override("font_size", GameData.fs(15))
	warn.add_theme_color_override("font_color", Color(0.95, 0.7, 0.4))
	v.add_child(warn)
	# Légende des pastilles d'avertissement.
	var legend := HBoxContainer.new(); legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 18)
	legend.add_child(_warn_legend(Color(0.9, 0.35, 0.33), GameData.L("lab_warn_photo")))
	legend.add_child(_warn_legend(Color(0.45, 0.65, 0.95), GameData.L("lab_warn_audio")))
	v.add_child(legend)
	v.add_child(HSeparator.new())
	# Options par catégorie.
	for cat in Secret.CAT_ORDER:
		var ch := UI.header_label(Secret.cat_name(cat))
		v.add_child(ch)
		for id in Secret.CATALOG:
			if Secret.CATALOG[id]["cat"] == cat:
				v.add_child(_secret_row(id))
	v.add_child(HSeparator.new())
	var reset := UI.make_button(GameData.L("lab_reset"), 360, 42, 20)
	reset.add_theme_color_override("font_color", UI.DANGER)
	reset.pressed.connect(func(): Secret.reset_all(); _show_secret())
	v.add_child(reset)
	_as_back(panel.close)
	_ui = layer
	_focus_first(v)

## Pastille de légende (couleur + texte).
func _warn_legend(col: Color, txt: String) -> Control:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6)
	var dot := ColorRect.new(); dot.color = col; dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", GameData.fs(14))
	l.add_theme_color_override("font_color", UI.TEXT_DIM)
	h.add_child(l)
	return h

## Une ligne d'option du Laboratoire : pastille d'alerte + nom (+ desc en infobulle) + contrôle.
func _secret_row(id: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", GameData.fs(12))
	# Pastille d'avertissement (rouge = photo, bleu = audio, sinon vide).
	var warn: String = Secret.opt_warn(id)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = Color(0.9, 0.35, 0.33) if warn == "photo" else (Color(0.45, 0.65, 0.95) if warn == "audio" else Color(0, 0, 0, 0))
	h.add_child(dot)
	var name := Label.new()
	name.text = Secret.opt_name(id)
	name.tooltip_text = Secret.opt_desc(id)
	name.custom_minimum_size = Vector2(GameData.fs(240), 0)
	name.add_theme_font_size_override("font_size", GameData.fs(20))
	h.add_child(name)
	if Secret.CATALOG[id]["type"] == "toggle":
		var b := Button.new()
		b.custom_minimum_size = Vector2(GameData.fs(120), GameData.fs(40))
		b.add_theme_font_size_override("font_size", GameData.fs(20))
		b.text = GameData.L("on_lbl") if bool(Secret.get_val(id)) else GameData.L("off_lbl")
		_style_menu_button(b)
		b.pressed.connect(func():
			Secret.set_val(id, not bool(Secret.get_val(id)))
			b.text = GameData.L("on_lbl") if bool(Secret.get_val(id)) else GameData.L("off_lbl"))
		h.add_child(b)
	else:
		var s := HSlider.new()
		s.min_value = 0; s.max_value = 100; s.value = float(Secret.get_val(id))
		s.custom_minimum_size = Vector2(GameData.fs(240), GameData.fs(30))
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
		var vl := Label.new()
		vl.text = "%d" % int(Secret.get_val(id))
		vl.custom_minimum_size = Vector2(GameData.fs(44), 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", GameData.fs(18))
		vl.add_theme_color_override("font_color", UI.AMBER)
		s.value_changed.connect(func(val):
			Secret.set_val(id, val)
			vl.text = "%d" % int(val))
		h.add_child(vl)
	return h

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

## Bouton Retour d'un panneau : même texte, même style, même effet partout.
func _as_back(b: Button) -> void:
	b.text = GameData.L("back")
	_style_menu_button(b)
	b.pressed.connect(_nav_back)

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
	"dash": "dash_lbl", "interact": "interact_lbl", "active_item": "item_lbl", "weapon_next": "weapon_next",
	"attack": "attack_lbl", "shoot": "shoot_lbl", "block": "block_lbl", "bomb": "bomb_lbl", "inventory": "inv_lbl",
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
	# Périphérique manette connecté (détection automatique).
	var pad_name := GameData.connected_gamepad_name()
	var dev := Label.new()
	dev.text = (GameData.L("pad_connected") % pad_name) if pad_name != "" else GameData.L("pad_none")
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dev.add_theme_font_size_override("font_size", GameData.fs(17))
	dev.add_theme_color_override("font_color", UI.OK_GREEN if pad_name != "" else UI.TEXT_DIM)
	v.add_child(dev)
	# Choix MANUEL du jeu d'icônes (Auto suit la manette détectée).
	var fam_vals := ["auto", "xbox", "ps", "nintendo"]
	v.add_child(_opt_dropdown(GameData.L("opt_icon_family"),
		[GameData.L("icon_auto"), "Xbox", "PlayStation", "Nintendo"],
		maxi(0, fam_vals.find(GameData.gamepad_icon_override)),
		func(idx):
			GameData.gamepad_icon_override = fam_vals[idx]
			GameData.save_settings()
			GameData._update_gamepad_indicator()
			call_deferred("_show_controls")))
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
		# Colonne manette (ICÔNE du bouton si disponible, sinon texte).
		var jb := Button.new()
		jb.custom_minimum_size = Vector2(GameData.fs(160), GameData.fs(46))
		jb.add_theme_font_size_override("font_size", GameData.fs(19))
		_set_joy_visual(jb, action)
		_style_menu_button(jb)
		var ajoy: String = action
		jb.pressed.connect(func():
			_rebinding_joy = ajoy
			_rebinding = ""
			jb.icon = null
			jb.text = GameData.L("press_button"))
		h.add_child(jb)
		_control_joy_btns[action] = jb
		v.add_child(h)
	# --- Souris (actions fixes, affichées pour information) ---
	var mouse_l := Label.new()
	mouse_l.text = GameData.L("mouse_binds")
	mouse_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_l.add_theme_font_size_override("font_size", GameData.fs(16))
	mouse_l.add_theme_color_override("font_color", UI.TEXT_DIM)
	v.add_child(mouse_l)
	# --- Zone morte des sticks (manette) ---
	v.add_child(_slider_row(GameData.L("opt_deadzone"), GameData.stick_deadzone * 100.0,
		func(val): GameData.stick_deadzone = val / 100.0; GameData.apply_deadzone(); GameData.save_settings()))
	# --- Restaurer les commandes par défaut ---
	var reset_btn := UI.make_button(GameData.L("reset_controls"), 360, 44, 20)
	reset_btn.pressed.connect(func(): GameData.reset_controls(); _show_controls())
	v.add_child(reset_btn)
	_as_back(panel.close)
	_ui = layer
	if first_btn:
		first_btn.grab_focus()

func _input(event: InputEvent) -> void:
	# Remap CLAVIER en cours.
	if _rebinding != "" and event is InputEventKey and event.pressed and not event.echo:
		var a := _rebinding
		_rebinding = ""
		if event.keycode != KEY_ESCAPE:          # Échap = annuler
			var conflict := GameData.key_conflict(a, event.keycode)
			if conflict != "":                   # touche déjà utilisée → refus + flash rouge
				GameData.play_sfx("hit", -6.0)
				if _control_btns.has(a):
					var bb: Button = _control_btns[a]
					bb.modulate = Color(1.0, 0.4, 0.4)
					var tw := bb.create_tween()
					tw.tween_property(bb, "modulate", Color.WHITE, 0.6)
			else:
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
			_set_joy_visual(_control_joy_btns[a], a)
		get_viewport().set_input_as_handled()

func _slider_row(text: String, value: float, cb: Callable, suffix := "%", min_v := 0.0, max_v := 100.0) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(GameData.fs(220), 0)
	l.add_theme_font_size_override("font_size", GameData.fs(24))
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v; s.max_value = max_v; s.value = value; s.step = 1
	s.custom_minimum_size = Vector2(GameData.fs(300), GameData.fs(30))
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	# Indication NUMÉRIQUE live du volume (mise à jour au glissement).
	var vlabel := Label.new()
	vlabel.text = "%d%s" % [int(value), suffix]
	vlabel.custom_minimum_size = Vector2(GameData.fs(64), 0)
	vlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vlabel.add_theme_font_size_override("font_size", GameData.fs(22))
	vlabel.add_theme_color_override("font_color", UI.AMBER)
	s.value_changed.connect(func(v):
		cb.call(v)
		vlabel.text = "%d%s" % [int(v), suffix])
	h.add_child(vlabel)
	return h

# ------------------------------------------------------------------ UI en code
## Construit un écran plein cadre : fond, titre, et une pile de boutons.
func _make_screen(title: String, options: Array, is_title := false, bg := Color(0.06, 0.05, 0.08, 1.0), stat_lines: Array = [], bg_tex := "") -> CanvasLayer:
	_clear_ui()
	get_viewport().gui_release_focus()
	# Adapte boutons/espacement pour que TOUTE la liste tienne à l'écran : sinon les dernières
	# options (ex. « Quitter ») passaient SOUS le bord visible en 720p (menu à 10 entrées).
	# Hauteur LOGIQUE de conception de l'UI (stretch canvas_items -> l'UI vit en 720, quelle
	# que soit la taille de la fenêtre). On ne lit PAS la taille fenêtre (variable, trompeuse).
	var _vp_h: float = float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))
	var _hdr: float = float(GameData.fs(56 if is_title else 40)) + 26.0
	if is_title:
		_hdr += float(GameData.fs(20)) + 12.0
	_hdr += stat_lines.size() * (float(GameData.fs(24)) + 6.0) + 16.0
	var _avail: float = _vp_h - _hdr - 100.0           # marges haut/bas (confort sous le dernier bouton)
	var _n: int = options.size()
	var _bsep: int = 12
	var _bh: int = 50
	while _n > 0 and _n * _bh + (_n - 1) * _bsep > _avail and _bh > 34:
		_bh -= 2
	if _n > 0 and _n * _bh + (_n - 1) * _bsep > _avail:
		_bsep = 6
	var _bfont: int = 26 if _bh >= 44 else 22
	# Téléphone : on ne RÉTRÉCIT jamais un bouton sous la cible tactile (48 dp) ; si la liste ne
	# tient plus, elle DÉFILE (glisser au doigt, suivi du focus manette) au lieu de déborder.
	var _scroll := false
	if GameData.mobile_ui_active():
		_bh = maxi(_bh, int(GameData.touch_target_px()))
		_bsep = 12
		_bfont = 26
		_scroll = _n * _bh + (_n - 1) * _bsep > _avail
	var layer := CanvasLayer.new()
	layer.set_meta("menu_screen", true)
	layer.layer = 10
	var back := ColorRect.new()
	back.color = bg
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)
	# Fond illustré optionnel (ex. menu principal) : couvre l'écran par-dessus la couleur unie.
	if bg_tex != "" and ResourceLoader.exists(bg_tex):
		var tr := TextureRect.new()
		tr.texture = load(bg_tex)
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(tr)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", _bsep)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", GameData.fs(56 if is_title else 40))
	lbl.add_theme_color_override("font_color", UI.GOLD_L)               # titre doré (design system)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	vbox.add_child(lbl)
	if is_title:                                                        # tagline sous le titre
		var tag := Label.new()
		tag.text = GameData.L("menu_tagline")
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", GameData.fs(20))
		tag.add_theme_color_override("font_color", Color(0.72, 0.66, 0.58))
		vbox.add_child(tag)

	# Bloc de statistiques optionnel (écran de fin de run).
	for line in stat_lines:
		var sl := Label.new()
		sl.text = line
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", GameData.fs(24))
		var wide: float = get_viewport().get_visible_rect().size.x - 160.0
		if sl.get_theme_default_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, GameData.fs(24)).x > wide:
			sl.custom_minimum_size.x = wide            # trop longue pour l'écran : elle passe à la ligne
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(sl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	vbox.add_child(spacer)

	var list: Container = vbox
	if _scroll:
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(800, clampf(ceilf(_n / 2.0) * (_bh + _bsep), float(_bh) * 2.0, maxf(_avail, float(_bh) * 2.0)))
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		vbox.add_child(sc)
		# Téléphone : deux colonnes (l'écran est large et bas), tout se voit le plus souvent sans défiler.
		list = GridContainer.new()
		list.columns = 2
		list.add_theme_constant_override("h_separation", _bsep)
		list.add_theme_constant_override("v_separation", _bsep)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(list)
	var first_btn: Button = null
	for opt in options:
		var btn := Button.new()
		btn.text = opt.text
		btn.custom_minimum_size = Vector2(360, _bh)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _scroll else Control.SIZE_SHRINK_CENTER if not stat_lines.is_empty() else Control.SIZE_FILL
		btn.add_theme_font_size_override("font_size", GameData.fs(_bfont))
		btn.pressed.connect(opt.cb)
		_style_menu_button(btn)
		list.add_child(btn)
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
## Style de bouton = design system centralisé (UI.style_button : StyleBox normal/survol/pressé/
## focus/désactivé + tick + pop au focus + survol souris = focus). Un seul endroit → cohérence.
func _style_menu_button(btn: Button) -> void:
	UI.style_button(btn)

## Affiche un bouton de remap manette : ICÔNE du bouton (A/B/X/Y/LB…) si dispo, sinon le texte.
func _set_joy_visual(jb: Button, action: String) -> void:
	var tex := GameData.joy_button_icon(GameData.current_joy_button(action))
	if tex != null:
		jb.icon = tex
		jb.text = ""
		jb.expand_icon = false
	else:
		jb.icon = null
		jb.text = GameData.current_joy_name(action)
