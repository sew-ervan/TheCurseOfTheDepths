extends Node2D
## Le donjon jouable (une "run"). Extrait de l'ancien Main.gd.
## Génère la carte, gère joueur/salles/portes, et signale mort ou victoire (boss vaincu).

signal died
signal completed

const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const ROOM_SCENE := preload("res://scenes/Room.tscn")

var _gen := WorldGenerator.new()
var _world: Array = []
var _grid := Vector2i(0, 0)
var _player: Node2D
var _room: Node2D
var _hp_label: Label
var _room_label: Label
var _intro_label: Label
var _toast_label: Label
var _hud_layer: CanvasLayer
var _hud: Control                     # (PB8) HUD dessiné commun (scripts/ui/GameHud.gd)
const GAME_HUD := preload("res://scripts/ui/GameHud.gd")
var _minimap: Control
var _obj_label: Label
var _item_label: Label
var _combo_label: Label
var _fade: ColorRect
var _boss_bar: Control
var _boss_bar_fill: ColorRect
var _boss_bar_label: Label
var _lowhp: TextureRect
var _lowhp_t := 0.0
var _hurt_flash_t := 0.0        # flash rouge bref à chaque dégât subi
var _shop_open := false
var _inventory_layer: CanvasLayer
var _map_layer: CanvasLayer

func _ready() -> void:
	add_to_group("world")          # pour le hot-swap des réglages vidéo
	_world_start_ms = Time.get_ticks_msec()                   # chrono du monde (succès Sprinteur)
	GameData.register_class_played(GameData.selected_class)   # succès classes
	GameData.register_world_reached(GameData.current_world()) # succès progression/exploration
	if GameData.is_curse_cycle():
		GameData.meta_mark("curse_cycle_seen")               # succès secret « La malédiction »
	_build_hud()
	if GameData.nightmare_mode:
		_world = _nightmare_map()      # arène nocturne unique : Le Reflet
	else:
		_gen.legacy_boss = not GameData.pending_run.is_empty() and int(GameData.pending_run.get("gen", 1)) < 2
		_world = _gen.generate_world(GameData.current_world(), GameData.difficulty, GameData.run_seed)
	_fresh = GameData.carried_loadout.is_empty() and GameData.pending_run.is_empty()
	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_player.health_changed.connect(_on_health_changed)
	_player.died.connect(func(): died.emit())
	if not GameData.combo_milestone.is_connected(_on_combo_milestone):
		GameData.combo_milestone.connect(_on_combo_milestone)
	_setup_lighting()
	var _biome := 6 if GameData.nightmare_mode else GameData.current_world()
	if GameData.world_fx():
		_post_layer = GameData.build_post_layer(_biome)
		add_child(_post_layer)
		_fog_layer = GameData.build_fog_layer(_biome)
		add_child(_fog_layer)
	if GameData.high_particles:
		add_child(GameData.build_ambient_particles(_biome))   # ambiance vivante par biome
	# Salle d'entrée : reprise de run -> salle sauvegardée ; sinon salle de départ.
	# (BUG « monde vide », corrigé : le bloc des présages avait été inséré ENTRE ce `if` et son `else`,
	# qui était devenu le `else` du présage -> avec un présage actif (40 % des runs neuves) AUCUNE
	# salle n'était chargée, et une reprise de run était renvoyée en salle (0, 0).)
	if not GameData.pending_run.is_empty():
		_apply_run(GameData.pending_run)
		GameData.pending_run = {}
	else:
		_load_room(Vector2i(0, 0), GameData.ROOM_SIZE * 0.5)
	_ensure_world_loaded()
	# Présage de run : annonce (une fois) + relique de départ éventuelle (« Famine »).
	if not GameData.run_omen.is_empty() and not GameData.omen_relic_given:
		GameData.omen_relic_given = true
		_toast("✦ " + GameData.omen_text())
		if GameData.omen_start_relic() and _player != null:
			_player.grant_relic(GameData.random_relic(_player.relics, _player.capped_relics()))
	if GameData.start_relics() > 0 and _fresh and not GameData.nightmare_mode:
		_toast(GameData.L("loop_bonus_toast") % [GameData.tier_name(GameData.ngplus_tier()), GameData.start_relics()])
	_entering = true
	_save_run()                  # présage et reliques de départ compris
	_entering = false
	_on_health_changed(_player.health, _player.max_health)
	if GameData.nightmare_mode:
		_enter_nightmare()
	elif GameData.is_curse_cycle():
		_show_curse_intro()
	ready_ok = _world_load_problem() == ""   # DERNIÈRE ligne : si _ready s'interrompt, Main le voit

## Vrai seulement quand _ready est allé AU BOUT et que le monde est jouable (contrôlé par Main : un
## chargement interrompu par une erreur ne laisse plus le joueur dans une carte vide).
var ready_ok := false
var _fresh := false              # premier monde d'une descente (ni reprise, ni équipement conservé)
var _entering := false           # la salle vient d'être chargée : photographie complète
var _watch_t := 1.0
## Garde-fou PERMANENT : si la salle disparaît en cours de partie (changement de salle raté, nœud
## libéré), on la recharge aussitôt au lieu de laisser le joueur dans le vide.
func _watch_world(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0 or not ready_ok:
		return
	_watch_t = 1.0
	var why := _world_load_problem()
	if why != "":
		GameData.launch_step("Salle perdue en cours de partie -> rechargement", why)
		push_warning("World : %s -> rechargement de la salle %s" % [why, str(_grid)])
		_load_room(_grid if not _find_room(_grid).is_empty() else Vector2i.ZERO, GameData.ROOM_SIZE * 0.5)

# ------------------------------------------------------------------ « Le Reflet » (monde nocturne)
## Carte du monde nocturne : une unique arène de boss (Le Reflet), pas de donjon à explorer.
func _nightmare_map() -> Array:
	return [{
		"gx": 0, "gy": 0, "type": WorldGenerator.RoomType.BOSS,
		"name": GameData.reflet_name(), "cleared": false, "visited": true,
		"north": false, "south": false, "east": false, "west": false,
	}]

## Entrée dans le monde nocturne : ambiance froide + dialogue ouvert + répliques de phase.
func _enter_nightmare() -> void:
	_amb_base = Color(0.26, 0.28, 0.5)         # nuit sans étoiles
	if _amb:
		_amb.color = _amb_base
	var boss = _room.get_active_boss() if (_room and _room.has_method("get_active_boss")) else null
	if boss and boss.has_signal("phase_changed") and not boss.phase_changed.is_connected(_on_reflet_phase):
		boss.phase_changed.connect(_on_reflet_phase)
	_show_reflet_dialogue()

func _on_reflet_phase(phase: int) -> void:
	if _bdlg_closed:
		return
	_toast(GameData.reflet_taunt(phase))

var _dlg_layer: CanvasLayer
var _dlg_lines: Array = []
var _dlg_idx := 0

## Dialogue OUVERT d'avant-combat (pause le jeu ; avance au clic/entrée ; choix libres).
var _dlg_letterbox: CanvasLayer
func _show_reflet_dialogue() -> void:
	_dlg_lines = GameData.reflet_dialogue()
	_dlg_idx = 0
	get_tree().paused = true
	_dlg_letterbox = GameData.show_letterbox(self, 0.13)   # bandes ciné pendant le dialogue
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.layer = 30
	_dlg_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_dlg_layer)
	_dlg_show_current()

func _dlg_advance() -> void:
	_dlg_idx += 1
	_dlg_show_current()

func _dlg_show_current() -> void:
	if _dlg_layer == null or not is_instance_valid(_dlg_layer):
		return
	for c in _dlg_layer.get_children():
		c.queue_free()
	if _dlg_idx >= _dlg_lines.size():
		_dlg_layer.queue_free()
		_dlg_layer = null
		GameData.hide_letterbox(_dlg_letterbox)
		_dlg_letterbox = null
		get_tree().paused = false
		return
	var line: Dictionary = _dlg_lines[_dlg_idx]
	var back := ColorRect.new()
	back.color = Color(0.02, 0.02, 0.06, 0.55)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_layer.add_child(back)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.08; panel.anchor_right = 0.92
	panel.anchor_top = 0.62; panel.anchor_bottom = 0.93
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.11, 0.98)
	sb.border_color = Color(0.55, 0.35, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(GameData.fs(22))
	panel.add_theme_stylebox_override("panel", sb)
	_dlg_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", GameData.fs(12))
	panel.add_child(v)
	if line.get("who", "") == "choice":
		var q := Label.new()
		q.text = "…"
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.add_theme_font_size_override("font_size", GameData.fs(20))
		q.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
		v.add_child(q)
		var first_btn: Button = null
		for choice in line.get("choices", []):
			var b := Button.new()
			b.text = choice
			b.add_theme_font_size_override("font_size", GameData.fs(21))
			b.pressed.connect(_dlg_advance)
			v.add_child(b)
			if first_btn == null:
				first_btn = b
		if first_btn:
			first_btn.grab_focus()
	else:
		var who := Label.new()
		who.text = str(line.get("who", ""))
		who.add_theme_font_size_override("font_size", GameData.fs(20))
		who.add_theme_color_override("font_color", Color(0.8, 0.5, 1.0))
		v.add_child(who)
		var txt := Label.new()
		txt.text = str(line.get("text", ""))
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(GameData.fs(680), 0)
		txt.add_theme_font_size_override("font_size", GameData.fs(22))
		txt.add_theme_color_override("font_color", Color(0.92, 0.9, 0.96))
		v.add_child(txt)
		var cont := Button.new()
		cont.text = "▶"
		cont.custom_minimum_size = Vector2(GameData.fs(120), GameData.fs(42))
		cont.size_flags_horizontal = Control.SIZE_SHRINK_END
		cont.pressed.connect(_dlg_advance)
		var sc := Shortcut.new()
		var ea := InputEventAction.new(); ea.action = "interact"
		sc.events = [ea]
		cont.shortcut = sc
		v.add_child(cont)
		cont.grab_focus()

## #11 — Révélation du twist à l'entrée du donjon (dernier cycle).
func _show_curse_intro() -> void:
	if _intro_label == null:
		return
	_intro_label.text = GameData.curse_banner(GameData.current_world())
	_intro_label.add_theme_color_override("font_color", Color(0.8, 0.4, 1.0))
	_intro_label.visible = true
	await get_tree().create_timer(6.0).timeout
	if is_instance_valid(_intro_label):
		_intro_label.visible = false
		_intro_label.remove_theme_color_override("font_color")

## Restaure une partie sauvegardée (le monde est déjà régénéré via la même graine).
func _apply_run(d: Dictionary) -> void:
	var cleared: Array = d.get("cleared", [])
	var visited: Array = d.get("visited", [])
	for r in _world:
		var key := "%d,%d" % [r.gx, r.gy]
		r.cleared = key in cleared
		r.visited = key in visited
	_player.health = d.get("player_hp", _player.health)
	_player.gold = d.get("player_gold", 0)
	_player.keys = d.get("player_keys", 0)
	var lo: Dictionary = GameData.loadout_from_run(d)     # valeurs bornées (sauvegarde modifiée à la main)
	for x in lo.get("weapons", []):
		_player.set_weapon_type(int(x))
	_player.equip_weapon(0)
	var w: int = int(lo.get("weapon", clampi(int(d.get("player_weapon", 0)), 0, GameData.WEAPON_IDS.size() - 1)))
	if w != 0:
		_player.set_weapon_type(w)
	_player.set_active_item(d.get("player_item", 0))
	_player._revive_ready = _player._revive_ready and str(d.get("player_revive", true)) == "true"   # déjà consommée ?
	if d.has("player_bombs"):
		_player.bombs = clampi(int(d["player_bombs"]), 0, 99)
	if d.has("player_armor"):
		_player.armor = clampi(int(d["player_armor"]), 0, _player.max_armor)
	var g := Vector2i(d.get("grid_x", 0), d.get("grid_y", 0))
	var at: Vector2 = GameData.ROOM_SIZE * 0.5
	# Position exacte seulement dans une salle DÉJÀ nettoyée (ailleurs les ennemis reviennent à l'entrée).
	if "%d,%d" % [g.x, g.y] in cleared and d.get("player_pos", null) is Vector2 and (d["player_pos"] as Vector2).is_finite():
		at = (d["player_pos"] as Vector2).clamp(Vector2(90, 90), GameData.ROOM_SIZE - Vector2(90, 90))
	_player.health = clampi(int(d.get("player_hp", _player.max_health)), 1, _player.max_health)
	_load_room(g, at)

## Photographie de la partie. Salle NON nettoyée : on garde l'état pris à son ENTRÉE (elle sera rejouée
## en entier), avec les PV actuels ; sinon quitter en plein combat rapporterait deux fois le butin.
var _entry_save: Dictionary = {}
func _save_run() -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _player.health <= 0:
		return
	if not _entering and _entry_save.get("at", null) == _grid and not bool(_find_room(_grid).get("cleared", false)):
		var e := _entry_save.duplicate()
		e.erase("at")
		e["player_hp"] = mini(int(e["player_hp"]), _player.health)
		GameData.save_run(e)
		return
	var cleared: Array = []
	var visited: Array = []
	for r in _world:
		var key := "%d,%d" % [r.gx, r.gy]
		if r.get("cleared", false): cleared.append(key)
		if r.get("visited", false): visited.append(key)
	var snap := {
		"stage": "reflet" if GameData.nightmare_mode else "world",
		"player_armor": _player.armor, "player_pos": _player.position, "player_revive": _player._revive_ready,
		"loop": GameData.loop_count, "difficulty": int(GameData.difficulty),
		"class": int(GameData.selected_class), "seed": GameData.run_seed,
		"gen": 1 if _gen.legacy_boss else 2,      # version de la génération (reprise : même carte)
		"grid_x": _grid.x, "grid_y": _grid.y,
		"cleared": cleared, "visited": visited,
		"player_hp": _player.health, "player_gold": _player.gold, "player_keys": _player.keys,
		"player_weapon": _player.weapon_type, "player_weapons": _player.weapons.duplicate(),
		"player_shields": _player.shields.duplicate(), "player_shield": _player.shield_id, "player_item": _player.active_item,
		# Stuff de run (avant : perdu à la reprise — reliques et bombes non sauvegardées).
		"player_relics": _player.relics.duplicate(), "player_bombs": _player.bombs,
		"curse_taint": GameData.curse_taint,   # #11 : corruption du monde en cours (sinon remise à 0 à la reprise)
	}
	snap.merge(GameData.run_extras())
	_entry_save = snap.duplicate()
	_entry_save["at"] = _grid
	GameData.save_run(snap)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5           # AU-DESSUS du post (3) et de la brume (2) : HUD net, non étalonné
	add_child(layer)
	_hud_layer = layer
	# Vignette (ambiance) sous les textes du HUD.
	var vig := TextureRect.new()
	vig.texture = GameData.vignette(0.5)
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vig)
	# (PB8) HUD refondu : PV/ressources/actions/boss/alertes dessinés (cf. GameHud.gd).
	_hud = GAME_HUD.new()
	layer.add_child(_hud)
	var col := GameData.hud_column(layer)    # lignes empilées (aucun chevauchement)
	_hud.column = col               # (sa hauteur suit la mise en page OG / NEXT)
	col.position.y = 12.0 + _hud.panel_height()     # objectif SOUS le panneau PV/ressources
	_room_label = Label.new()
	_room_label.add_theme_font_size_override("font_size", GameData.fs(26))
	col.add_child(_room_label)
	_hp_label = Label.new()
	_hp_label.add_theme_font_size_override("font_size", GameData.fs(22))
	col.add_child(_hp_label)
	# (PB8) lieu et PV/ressources : désormais dessinés par GameHud (barre, icônes) ; les libellés
	# texte restent tenus à jour (accessibilité / tests) mais ne s'affichent plus en double.
	_room_label.visible = false
	_hp_label.visible = false
	# Compteur de combo de kills (centre-haut, apparaît à partir de x3).
	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo_label.offset_top = 126                  # sous la barre de boss (PB8)
	_combo_label.offset_left = -200
	_combo_label.offset_right = 200
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.add_theme_constant_override("outline_size", 6)
	_combo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_combo_label.visible = false
	layer.add_child(_combo_label)
	# Panneau d'objectif (sous les PV).
	_obj_label = Label.new()
	_obj_label.add_theme_font_size_override("font_size", GameData.fs(20))
	_obj_label.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	col.add_child(_obj_label)
	# Indicateur d'objet actif équipé (touche R) + état (prêt / recharge).
	_item_label = Label.new()
	_item_label.add_theme_font_size_override("font_size", GameData.fs(20))
	col.add_child(_item_label)
	_item_label.visible = false                     # (PB8) emplacement d'action dédié (bas-centre)
	# Bandeau d'intro de boss (bas de l'écran, disparaît tout seul).
	_intro_label = Label.new()
	_intro_label.anchor_left = 0.08; _intro_label.anchor_right = 0.92
	_intro_label.anchor_top = 0.72; _intro_label.anchor_bottom = 0.95
	_intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_label.add_theme_font_size_override("font_size", 24)
	_intro_label.add_theme_color_override("font_color", Color(1, 0.85, 0.6))
	_intro_label.visible = false
	layer.add_child(_intro_label)
	# Bandeau de message court (butin, achats).
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.2; _toast_label.anchor_right = 0.8
	_toast_label.anchor_top = 0.15; _toast_label.anchor_bottom = 0.21   # sous la barre de boss (PB8)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 24)
	_toast_label.add_theme_color_override("font_color", Color(0.8, 1, 0.8))
	_toast_label.visible = false
	layer.add_child(_toast_label)
	# Barre de vie de BOSS (haut-centre, visible seulement pendant un combat de boss).
	_boss_bar = Control.new()
	_boss_bar.anchor_left = 0.5; _boss_bar.anchor_right = 0.5
	_boss_bar.offset_left = -320; _boss_bar.offset_right = 320
	_boss_bar.offset_top = 24; _boss_bar.offset_bottom = 58
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	var bbg := ColorRect.new()
	bbg.color = Color(0.08, 0.04, 0.05, 0.85)
	bbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_child(bbg)
	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.color = Color(0.85, 0.2, 0.22)
	_boss_bar_fill.anchor_bottom = 1.0
	_boss_bar_fill.anchor_right = 1.0
	_boss_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_child(_boss_bar_fill)
	_boss_bar_label = Label.new()
	_boss_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_bar_label.add_theme_font_size_override("font_size", GameData.fs(18))
	_boss_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_child(_boss_bar_label)
	layer.add_child(_boss_bar)
	# Vignette rouge « PV bas » (pulsante, cachée par défaut).
	_lowhp = TextureRect.new()
	_lowhp.texture = GameData.red_vignette()
	_lowhp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lowhp.stretch_mode = TextureRect.STRETCH_SCALE
	_lowhp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lowhp.modulate = Color(1, 1, 1, 0.0)
	layer.add_child(_lowhp)
	# Minimap (haut-droite) : reconstruite à chaque changement de salle.
	_minimap = Control.new()
	_minimap.anchor_left = 1.0; _minimap.anchor_right = 1.0
	_minimap.offset_left = -230; _minimap.offset_top = 20
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.visible = GameData.show_minimap     # option Interface : affichage de la mini-carte
	layer.add_child(_minimap)
	# Fondu de transition (par-dessus tout), joué à chaque changement de salle.
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Couche PROPRE juste au-dessus du HUD (5) : même ordre d'affichage qu'avant (le fondu couvre
	# monde + HUD, sous les dialogues/menus), mais plein écran même quand le HUD est ramené dans
	# la zone sûre d'un téléphone à encoche.
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 6
	fade_layer.set_meta("fullscreen_fx", true)
	add_child(fade_layer)
	fade_layer.add_child(_fade)

func _refresh_minimap() -> void:
	if _minimap == null:
		return
	for c in _minimap.get_children():
		c.queue_free()
	if _world.is_empty():
		return
	var minx := 999; var miny := 999
	for r in _world:
		minx = mini(minx, r.gx); miny = mini(miny, r.gy)
	var cell := 14.0; var gap := 3.0
	for r in _world:
		var rc := ColorRect.new()
		rc.size = Vector2(cell, cell)
		rc.position = Vector2((r.gx - minx) * (cell + gap), (r.gy - miny) * (cell + gap))
		rc.color = _map_color(r)
		_minimap.add_child(rc)

## Couleur d'une salle sur la carte/minimap (actuelle / type visité / brouillard).
func _map_color(r: Dictionary) -> Color:
	if r.gx == _grid.x and r.gy == _grid.y:
		return Color.WHITE                                   # salle actuelle
	if r.get("visited", false):
		match r.get("type", -1):
			WorldGenerator.RoomType.BOSS: return Color(0.85, 0.3, 0.3)
			WorldGenerator.RoomType.SHOP: return Color(0.9, 0.8, 0.3)
			WorldGenerator.RoomType.TREASURE: return Color(0.95, 0.75, 0.2)
			WorldGenerator.RoomType.DEVIL_DEAL: return Color(0.6, 0.15, 0.3)
			WorldGenerator.RoomType.CURSED: return Color(0.55, 0.3, 0.7)
			_: return Color(0.6, 0.6, 0.65)
	return Color(0.18, 0.18, 0.22)                           # non visitée (brouillard)

## Carte plein écran (M) : vue d'ensemble du donjon exploré. Met le jeu en pause.
func _toggle_map() -> void:
	if _map_layer and is_instance_valid(_map_layer):
		_map_layer.queue_free()
		_map_layer = null
		get_tree().paused = false
		return
	if _world.is_empty():
		return
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color(0.04, 0.04, 0.08, 0.94)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.09, 0.14, 0.98)
	sb.border_color = Color(0.82, 0.66, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(GameData.fs(22))
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", GameData.fs(12))
	panel.add_child(v)
	var title := Label.new()
	title.text = GameData.L("map_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", GameData.fs(34))
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	v.add_child(title)
	# Grille de salles (brouillard : seules les visitées sont colorées).
	var minx := 999; var miny := 999; var maxx := -999; var maxy := -999
	for r in _world:
		minx = mini(minx, r.gx); miny = mini(miny, r.gy)
		maxx = maxi(maxx, r.gx); maxy = maxi(maxy, r.gy)
	var cell := GameData.fs(40); var gap := GameData.fs(8)
	var grid := Control.new()
	grid.custom_minimum_size = Vector2((maxx - minx + 1) * (cell + gap), (maxy - miny + 1) * (cell + gap))
	for r in _world:
		var rc := ColorRect.new()
		rc.size = Vector2(cell, cell)
		rc.position = Vector2((r.gx - minx) * (cell + gap), (r.gy - miny) * (cell + gap))
		rc.color = _map_color(r)
		grid.add_child(rc)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(GameData.fs(560), grid.custom_minimum_size.y)
	holder.add_child(grid)
	v.add_child(holder)
	var legend := Label.new()
	legend.text = GameData.L("map_legend")
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", GameData.fs(15))
	legend.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	v.add_child(legend)
	var close := Button.new()
	close.text = GameData.L("close")
	close.custom_minimum_size = Vector2(GameData.fs(300), GameData.fs(46))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_toggle_map)
	var sc := Shortcut.new()
	var e1 := InputEventAction.new(); e1.action = "map"
	var e2 := InputEventAction.new(); e2.action = "pause"
	sc.events = [e1, e2]
	close.shortcut = sc
	close.shortcut_in_tooltip = false
	v.add_child(close)
	add_child(layer)
	_map_layer = layer
	close.grab_focus()

func _find_room(grid: Vector2i) -> Dictionary:
	for r in _world:
		if r.gx == grid.x and r.gy == grid.y:
			return r
	return {}

func _load_room(grid: Vector2i, spawn: Vector2) -> void:
	var data := _find_room(grid)
	if data.is_empty():
		return
	_grid = grid
	_bdlg_cancel(false)            # on quitte la salle : aucune réplique ne suit le joueur
	data["visited"] = true
	_room_no_dmg = true            # nouvelle salle : suivi « sans dégât » réarmé
	_apply_room_ambient(data)
	GameData.rfx.begin(GameData.rfx.of_room(data))   # AVANT l'apparition des ennemis (ils le lisent)
	if _room and is_instance_valid(_room):
		_room.queue_free()
	_room = ROOM_SCENE.instantiate()
	_room.setup(data, _player)
	add_child(_room)
	_room.door_entered.connect(_on_door_entered)
	_room.room_cleared.connect(_on_room_cleared.bind(data))
	_player.global_position = spawn
	_player.projectile_parent = _room.get_node("Projectiles")
	_set_camera_limits()
	# Affiche le MONDE courant (numéro + biome) et le nom de la salle.
	var wi := GameData.current_world()
	var tier := int(GameData.loop_count / GameData.WORLD_COUNT)
	var wtxt := "%s %d/%d — %s" % [GameData.L("world_lbl"), wi + 1, GameData.WORLD_COUNT, GameData.biome_name(wi)]
	if tier > 0:
		wtxt += " (%s %d)" % [GameData.L("ngplus"), tier]
	_room_label.text = "%s   ·   %s" % [wtxt, str(data.name)]
	if _hud:
		_hud.world_line = _room_label.text
		_hud.show_location(str(data.name))         # (PB8) nom du lieu à l'entrée de la salle
	_refresh_minimap()
	var is_boss: bool = data.get("type", -1) == WorldGenerator.RoomType.BOSS
	if is_boss:
		GameData.play_music(GameData.boss_music(GameData.current_world()), "res://assets/sounds/music_boss.ogg", true, 0.7)  # entrée boss : fondu vif
	else:
		GameData.play_music(GameData.biome_music(GameData.current_world()), "res://assets/sounds/music_world.ogg")
	# Le boss est DORMANT à l'entrée : l'intro et le combat se lancent quand le joueur
	# le défie (E), pas automatiquement. (cf. dispatch d'interaction "boss_start").
	_update_objective()
	_fade_in()
	_entering = true
	_save_run()   # auto-sauvegarde à chaque salle (reprise possible)
	_entering = false

## GARDE-FOU de démarrage : jamais de partie dans un monde vide. Vérifie que la carte est générée,
## qu'une salle est instanciée et que le joueur y est placé. Échec -> diagnostic + nouvelle
## tentative (salle de départ, puis régénération avec une autre graine) ; échec définitif -> message
## et retour au menu (signal load_failed), au lieu d'une carte vide silencieuse.
signal load_failed(reason: String)
func _ensure_world_loaded() -> void:
	var why := _world_load_problem()
	if why == "":
		return
	GameData.launch_step("Monde incomplet au démarrage", why)
	push_warning("World : démarrage incomplet (%s) -> nouvelle tentative" % why)
	if not _world.is_empty() and not _find_room(Vector2i.ZERO).is_empty():
		_load_room(Vector2i.ZERO, GameData.ROOM_SIZE * 0.5)        # salle sauvegardée introuvable
		why = _world_load_problem()
	var tries := 0
	while why != "" and tries < 3 and not GameData.nightmare_mode:
		tries += 1
		GameData.run_seed = hash([GameData.run_seed, tries])
		_world = _gen.generate_world(GameData.current_world(), GameData.difficulty, GameData.run_seed)
		_load_room(Vector2i.ZERO, GameData.ROOM_SIZE * 0.5)
		why = _world_load_problem()
		GameData.launch_step("Régénération du monde (essai %d)" % tries, why if why != "" else "OK")
	if why != "":
		push_error("World : chargement impossible (%s)" % why)
		GameData.launch_step("ÉCHEC définitif du chargement du monde", why)
		load_failed.emit.call_deferred(why)

## "" si le monde est jouable, sinon la raison (diagnostic lisible).
func _world_load_problem() -> String:
	if _world.is_empty():
		return "carte non générée (0 salle)"
	if not GameData.nightmare_mode:
		var bad := _gen.problem(_world)
		if bad != "":
			return bad
	if _find_room(Vector2i.ZERO).is_empty():
		return "salle de départ (0,0) absente de la carte"
	if _room == null or not is_instance_valid(_room) or not _room.is_inside_tree():
		return "aucune salle instanciée"
	if _room.get_child_count() == 0:
		return "salle instanciée vide"
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return "joueur absent"
	return ""

## Fondu depuis le noir (transition douce à l'entrée d'une salle).
func _fade_in() -> void:
	if _fade == null or not is_instance_valid(_fade):
		return
	_fade.color = Color(0, 0, 0, 1)
	var tw := _fade.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # une pause à cet instant laissait l'écran NOIR
	tw.tween_property(_fade, "color:a", 0.0, 0.25)

## Objectif dynamique : explorer -> trouver l'antre -> vaincre le Gardien.
func _update_objective() -> void:
	if _obj_label == null:
		return
	var total := 0
	var cleared := 0
	var boss_visited := false
	var boss_down := false             # (PB3) boss vaincu -> portail ouvert, quelle que soit la salle
	for r in _world:
		if r.get("type", -1) == WorldGenerator.RoomType.BOSS:
			if r.get("cleared", false):
				boss_down = true
			if r.get("visited", false):
				boss_visited = true
			continue
		if r.get("type", -1) == WorldGenerator.RoomType.START:
			continue
		total += 1
		if r.get("cleared", false):
			cleared += 1
	var in_boss: bool = _find_room(_grid).get("type", -1) == WorldGenerator.RoomType.BOSS
	var line := ""
	if boss_down:
		line = GameData.L("obj_portal") % GameData.prompt_key("interact") if in_boss else GameData.L("obj_return_portal")
	elif in_boss and _room and _room.has_method("boss_dormant") and _room.boss_dormant():
		line = GameData.L("obj_challenge") % GameData.prompt_key("interact")   # défie-le (E/X)
	elif in_boss:
		line = GameData.L("obj_fight_boss")
	elif boss_visited:
		line = GameData.L("obj_find_boss")
	else:
		line = "%s  (%s %d/%d)" % [GameData.L("obj_explore"), GameData.L("obj_rooms"), cleared, total]
	_obj_label.text = "▶ " + GameData.L("objective") + " : " + line
	# Défi quotidien : objectif suivi avec progression (actualisé aux événements de salle).
	if GameData.daily_mode:
		var ds := GameData.daily_obj_state()
		if not ds.is_empty():
			if bool(ds.get("done", false)):
				_obj_label.text += "\n★ " + GameData.L("daily_obj_hud_done") % ds.get("name", "")
			else:
				_obj_label.text += "\n★ " + GameData.L("daily_obj_hud") % [ds.get("name", ""), int(ds.get("cur", 0)), int(ds.get("target", 1))]

func get_run_gold() -> int:
	return _player.gold if (_player and is_instance_valid(_player)) else 0

## Raccourcis de test (DEV, build debug + GameData.dev_run seulement) : équipe le joueur selon
## le profil et, si demandé, le place directement à l'entrée de la salle du boss (les autres
## salles restent intactes : on peut revenir en arrière). Renvoie false si refusé/impossible.
func dev_apply(profile: int, weapon: int, to_boss: bool) -> bool:
	if not GameData.dev_run or _player == null or not is_instance_valid(_player):
		return false
	for id in GameData.dev_profile_relics(profile):
		_player.grant_relic(id)
	if weapon > 0:
		_player.set_weapon_type(weapon)
	_player.health = _player.max_health
	_on_health_changed(_player.health, _player.max_health)
	if not to_boss or GameData.nightmare_mode:
		return true
	for r in _world:
		if r.get("type", -1) == WorldGenerator.RoomType.BOSS:
			var s := GameData.ROOM_SIZE
			_load_room(Vector2i(r.gx, r.gy), Vector2(s.x * 0.5, s.y - 220))
			return true
	return false

## Grille de la salle courante + type (diagnostic des raccourcis DEV / tests headless).
func dev_current_room_type() -> int:
	return int(_find_room(_grid).get("type", -1))

## Capture le stuff du joueur pour le conserver au monde suivant (même run).
func capture_loadout() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	GameData.carried_loadout = _player.loadout()

## Ambiance sombre (la torche est portée par le joueur lui-même, cf. Player).
## Réglage « Éclairage » : Sombre (assombri, torche) vs Complet (aucun assombrissement).
var _amb: CanvasModulate
var _glow_env: WorldEnvironment
var _amb_base := Color.WHITE
var _post_layer: CanvasLayer          # couche de post-traitement (shaders) — null si désactivé
var _fog_layer: CanvasLayer           # couche de brume volumétrique (shaders)
## Couleur ambiante du monde = base (sombre/clair) × luminosité réglable (70..130 %).
func _world_ambient() -> Color:
	var bf := clampf(GameData.brightness / 100.0, 0.6, 1.4)
	var base := Color(0.68, 0.68, 0.78) if GameData.dark_lighting else Color.WHITE
	return Color(base.r * bf, base.g * bf, base.b * bf, 1.0)

func _setup_lighting() -> void:
	_amb = CanvasModulate.new()
	_amb_base = _world_ambient()
	_amb.color = _amb_base
	add_child(_amb)
	if GameData.world_fx():
		_glow_env = GameData.build_glow_env()
		add_child(_glow_env)
		if get_viewport(): get_viewport().use_hdr_2d = true
	elif get_viewport():
		get_viewport().use_hdr_2d = false   # réinitialise l'état viewport laissé par une autre scène

## Modificateur « salle obscure » : certaines salles normales (monde 3+) sont assombries
## (atmosphère + légère difficulté, la torche du joueur prend son importance). Déterministe.
func _apply_room_ambient(data: Dictionary) -> void:
	if _amb == null:
		return
	var dark := false
	var fog := false
	if data.get("type", -1) == WorldGenerator.RoomType.NORMAL and GameData.current_world() >= 1:
		if not data.has("dark"):
			var rng := RandomNumberGenerator.new()
			rng.seed = int(data.get("gx", 0)) * 73856093 ^ int(data.get("gy", 0)) * 19349663 ^ (GameData.current_world() + 1)
			# Salle obscure (monde 3+) OU embrumée (monde 2+), mutuellement exclusives.
			var roll := rng.randf()
			data["dark"] = GameData.current_world() >= 2 and roll < 0.22
			data["fog"] = not data["dark"] and GameData.current_world() >= 1 and roll >= 0.80
		dark = data.get("dark", false)
		fog = data.get("fog", false)
	# Événement de salle « Ténèbres » : force l'obscurité (identité de la rencontre).
	if data.get("event", "") == "dark":
		dark = true
		fog = false
	_amb.color = _amb_base.darkened(0.3) if dark else _amb_base   # salle obscure adoucie (lisibilité)
	# #11 (approfondi) : dans le cycle-malédiction, la salle se corrompt à ton passage
	# (de plus en plus sombre et violacée). La corruption monte à chaque salle traversée.
	if GameData.is_curse_cycle():
		GameData.add_curse_taint(2)
		_amb.color = GameData.curse_ambient(_amb.color)
	_set_fog(fog)
	if dark:
		_toast(GameData.L("room_dark"))
	elif fog:
		_toast(GameData.L("room_fog"))

## Voile de brouillard (écran) : baisse le contraste et l'horizon visuel. Déterministe,
## exclusif avec « salle obscure ». Nettoyé/rétabli à chaque changement de salle.
var _fog: CanvasLayer
func _set_fog(on: bool) -> void:
	if on and _fog == null:
		# Nappes de brume mouvantes, SOUS l'interface (couche 2) : l'ancien voile gris uni passait
		# par-dessus le HUD et blanchissait tout l'écran. En NEXT, NextStage épaissit la brume 3D.
		_fog = GameData.build_fog_layer(6 if GameData.nightmare_mode else GameData.current_world())
		add_child(_fog)
		var mat: ShaderMaterial = (_fog.get_child(0) as ColorRect).material
		# Fondu en valeurs linéaires quand l'écran est HDR : la même opacité y paraît bien plus forte.
		var thick := 0.3 if GameData.world_fx() else 0.7
		mat.set_shader_parameter("density", 0.0)
		var tw := _fog.create_tween()
		tw.tween_method(func(v: float): mat.set_shader_parameter("density", v), 0.0, thick, 2.2)
	elif not on and _fog != null:
		_fog.queue_free()
		_fog = null

## Ré-applique en direct Éclairage + Shaders (hot-swap depuis les Réglages en pause).
func apply_video_settings() -> void:
	if _amb:
		_amb_base = _world_ambient()
		_amb.color = _amb_base
	if GameData.world_fx() and _glow_env == null:
		_glow_env = GameData.build_glow_env()
		add_child(_glow_env)
		if get_viewport(): get_viewport().use_hdr_2d = true
	elif not GameData.world_fx() and _glow_env != null:
		_glow_env.queue_free()
		_glow_env = null
		if get_viewport(): get_viewport().use_hdr_2d = false   # sinon la scène reste écrasée en noir
	# Couche de post-traitement : apparaît/disparaît avec le réglage Shaders.
	if GameData.world_fx() and _post_layer == null:
		var biome := 6 if GameData.nightmare_mode else GameData.current_world()
		_post_layer = GameData.build_post_layer(biome)
		add_child(_post_layer)
		_fog_layer = GameData.build_fog_layer(biome)
		add_child(_fog_layer)
	elif not GameData.world_fx() and _post_layer != null:
		_post_layer.queue_free()
		_post_layer = null
		if _fog_layer != null:
			_fog_layer.queue_free()
			_fog_layer = null

func _show_boss_intro() -> void:
	# La "boucle" NG+ = nombre de cycles complets (pas l'index de monde) : ainsi chaque boss
	# montre son intro UNIQUE à la 1re descente, puis les répliques NG+ aux cycles suivants.
	# (PB1) L'intro passe par la MÊME bannière que les répliques du boss, en file d'attente : avant,
	# le bandeau d'intro et la réplique de classe s'affichaient en même temps, superposés.
	var intro := GameData.get_boss_intro(GameData.current_world(), int(GameData.loop_count / GameData.WORLD_COUNT))
	var cut := intro.find(" — ")
	if cut > 0:
		_boss_say(intro.substr(0, cut), intro.substr(cut + 3), true, true)
	else:
		_boss_say("", intro, true, true)

func _set_camera_limits() -> void:
	var cam := _player.get_node("Camera2D") as Camera2D
	var s := GameData.ROOM_SIZE
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(s.x)
	cam.limit_bottom = int(s.y)

func _on_room_cleared(data: Dictionary) -> void:
	GameData.stat_add("rooms")
	if _room_no_dmg:
		GameData.stat_add("flawless_rooms")   # salle nettoyée sans subir de dégât (succès)
	_update_objective()   # progression (salles nettoyées) mise à jour
	if data.get("type", -1) == WorldGenerator.RoomType.BOSS:
		# Boss vaincu : un PORTAIL apparaît. Le joueur doit s'y rendre et appuyer sur E
		# pour descendre au monde suivant (plus d'enchaînement automatique).
		if _obj_label:
			_obj_label.text = "▶ " + GameData.L("objective") + " : " + GameData.L("obj_portal") % GameData.prompt_key("interact")
	else:
		# Feedback de salle nettoyée (les portes passent au vert en +).
		GameData.play_sfx("collect", -3.0)
		_toast(GameData.L("room_cleared_toast"))

func _on_door_entered(direction: String) -> void:
	var s := GameData.ROOM_SIZE
	var new_grid := _grid
	var spawn := _player.global_position
	match direction:
		"north": new_grid.y -= 1; spawn = Vector2(s.x * 0.5, s.y - 220)
		"south": new_grid.y += 1; spawn = Vector2(s.x * 0.5, 220)
		"east": new_grid.x += 1; spawn = Vector2(220, s.y * 0.5)
		"west": new_grid.x -= 1; spawn = Vector2(s.x - 220, s.y * 0.5)
	if not _find_room(new_grid).is_empty():
		_load_room(new_grid, spawn)

var _room_no_dmg: bool = true     # vrai tant que le joueur n'a pas été touché dans la salle courante
var _world_start_ms: int = 0      # horodatage d'entrée dans le monde (succès « Sprinteur »)
var _last_hp: int = -1
func _on_health_changed(hp: int, max_hp: int) -> void:
	if _last_hp >= 0 and hp < _last_hp:
		_room_no_dmg = false      # dégât subi : la salle n'est plus « sans dégât »
	# Comptage des dégâts subis (pour l'écran de fin de run).
	if _last_hp >= 0 and hp < _last_hp:
		GameData.stat_add("damage", _last_hp - hp)
		_hurt_flash_t = 0.35            # flash rouge à l'écran sur dégât
	_last_hp = hp
	_refresh_hud()

## Compteur de combo (apparaît à x3, grossit et vire à l'orange/rouge avec la valeur).
func _update_combo_label() -> void:
	if _combo_label == null:
		return
	if GameData.combo < 3:
		_combo_label.visible = false
		return
	_combo_label.visible = true
	_combo_label.text = "COMBO x%d" % GameData.combo
	var t: float = clampf((GameData.combo - 3) / 12.0, 0.0, 1.0)
	_combo_label.add_theme_font_size_override("font_size", GameData.fs(int(lerp(26.0, 46.0, t))))
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35).lerp(Color(1.0, 0.35, 0.2), t))

## Palier de combo (tous les 10 kills enchaînés) : petit soin bonus + son + pulsation du
## label. Récompense l'agressivité maîtrisée sans trivialiser (soin modeste, perdu si touché).
func _on_combo_milestone(n: int) -> void:
	GameData.play_sfx("collect", 5.0)
	if _player and is_instance_valid(_player) and _player.has_method("heal"):
		_player.heal(4)
	_toast("COMBO x%d !" % n)
	if _combo_label and _combo_label.visible:
		var tw := _combo_label.create_tween()
		tw.tween_property(_combo_label, "scale", Vector2(1.4, 1.4), 0.12)
		tw.tween_property(_combo_label, "scale", Vector2(1.0, 1.0), 0.18)

func _refresh_hud() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_hp_label.text = "%s %d/%d   %s %d   %s %d   %s %d   %s %d" % [
		GameData.L("hp_short"), _player.health, _player.max_health,
		GameData.L("gold"), _player.gold,
		GameData.L("keys_short"), _player.keys,
		GameData.L("bombs_short"), _player.bombs,
		GameData.L("relics_short"), _player.relics.size()]
	_update_combo_label()
	# Objet actif équipé : nom + touche adaptée (R / Y) + état (✓ prêt / recharge).
	if _item_label:
		var ik := GameData.prompt_key("active_item")
		if _player.active_item == Player.ActiveItem.NONE:
			_item_label.text = ""
		elif _player.active_item_ready():
			_item_label.text = "%s (%s) : %s  ✓" % [GameData.L("inv_item"), ik, GameData.item_name(_player.active_item)]
			_item_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.55))
		else:
			_item_label.text = "%s (%s) : %s  (%ds)" % [GameData.L("inv_item"), ik, GameData.item_name(_player.active_item), _player.active_item_cooldown()]
			_item_label.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))

func _process(_delta: float) -> void:
	if _hud and _player and is_instance_valid(_player):
		_hud.set_player(GAME_HUD.player_state(_player))   # (PB8) HUD : état du joueur à chaque image
	# Inventaire (TAB) : ouvre/ferme un panneau récapitulatif (met le jeu en pause).
	if Input.is_action_just_pressed("inventory") and not _shop_open:
		_toggle_inventory()
		return
	if Input.is_action_just_pressed("map") and not _shop_open:
		_toggle_map()
		return
	_watch_world(_delta)
	if _player != null and is_instance_valid(_player) and GameData.rfx.tick(_delta, _player):
		_fx_hazard()
	if _shop_open or _room == null or not is_instance_valid(_room):
		return
	_refresh_hud()
	_update_boss_bar()
	_update_lowhp(_delta)
	if Input.is_action_just_pressed("interact"):
		var res: Dictionary = _room.interact(_player.global_position)
		match res.get("type", ""):
			"chest": _open_chest(res)
			"merchant": _open_shop()
			"relic": _grant_free_relic()
			"devil": _devil_pact()
			"casino": _play_casino()
			"portal":
				if Time.get_ticks_msec() - _world_start_ms < 240000:
					GameData.meta_mark("fastest_world_ok")   # monde bouclé < 4 min (succès Sprinteur)
				completed.emit()      # boss vaincu : descendre au monde suivant
			"boss_start":                   # défier le Gardien : réveille le boss + intro
				if _room.activate_boss():
					_bdlg_cancel(false)          # nouveau combat : la file repart propre et ouverte
					var _bk = _room.get_active_boss()
					if _bk != null and not _bk.died.is_connected(_on_boss_killed):
						_bk.died.connect(_on_boss_killed)
					_player.shake(13.0)
					GameData.rumble(0.5, 0.9, 0.5)
					GameData.play_sfx("hit")
					_show_boss_intro()
					_update_objective()
					var _b = _room.get_active_boss() if _room.has_method("get_active_boss") else null
					if _b != null and _b.has_signal("boss_say") and not _b.boss_say.is_connected(_boss_say):
						_b.boss_say.connect(_boss_say)

## Inventaire (TAB) : panneau récapitulatif du stuff du joueur ; met le jeu en pause.
func _toggle_inventory() -> void:
	if _inventory_layer and is_instance_valid(_inventory_layer):
		_inventory_layer.queue_free()
		_inventory_layer = null
		get_tree().paused = false
		return
	if _player == null or not is_instance_valid(_player):
		return
	get_tree().paused = true
	# Source unique partagée avec le coop (GameData) → inventaire identique solo/multi.
	var layer := GameData.build_inventory_panel(_player, _toggle_inventory)
	add_child(layer)
	_inventory_layer = layer
	var btn = layer.get_meta("close_button", null)
	if btn and is_instance_valid(btn):
		btn.grab_focus()

## Barre de vie du boss (visible pendant le combat).
func _update_boss_bar() -> void:
	# (PB8) barre de boss dessinée par GameHud (nom, repères de phase, traînée, rage) ; l'ancienne
	# barre rouge (qui recouvrait la 1re ligne du HUD) reste masquée.
	if _boss_bar:
		_boss_bar.visible = false
	if _hud == null or _room == null or not is_instance_valid(_room):
		return
	var boss = _room.get_active_boss() if _room.has_method("get_active_boss") else null
	if boss and is_instance_valid(boss):
		_hud.set_boss({"name": str(boss.boss_name), "hp": int(boss.health), "max": int(boss.max_health),
			"phase": int(boss.phase), "enraged": bool(boss.get("_enraged")), "form": boss.form, "forms": boss.form_count()})
	else:
		_hud.set_boss({})

## Vignette rouge pulsante quand les PV sont critiques (< 25%).
func _update_lowhp(delta: float) -> void:
	if _lowhp == null or _player == null or not is_instance_valid(_player):
		return
	var frac := float(_player.health) / maxf(1.0, _player.max_health)
	var base := 0.0
	if frac < 0.25 and _player.health > 0:
		_lowhp_t += delta
		base = 0.22 + 0.22 * absf(sin(_lowhp_t * 4.5))
	if _hurt_flash_t > 0.0:
		_hurt_flash_t -= delta
		var flash: float = clampf(_hurt_flash_t / 0.35, 0.0, 1.0) * 0.5
		_lowhp.modulate.a = maxf(base, flash)
	else:
		_lowhp.modulate.a = move_toward(_lowhp.modulate.a, base, delta * 3.0)

## Bandit manchot (port SFML) : parier 10 or → aléatoire (dégât / rien / jackpot / soin).
func _play_casino() -> void:
	if _player.gold < 10:
		_toast(GameData.L("not_enough"))
		return
	_player.add_gold(-10)
	GameData.play_sfx("collect")
	var r := randi() % 100
	var pos := _player.global_position
	if r < 25:
		_player.take_damage(20, Vector2.ZERO)
		GameData.spawn_floating_text(self, pos, GameData.L("casino_ouch"), Color(1, 0.3, 0.3))
	elif r < 50:
		GameData.spawn_floating_text(self, pos, GameData.L("casino_nothing"), Color(0.8, 0.8, 0.8))
	elif r < 85:
		_player.add_gold(30)
		GameData.meta_add("jackpots")              # succès secret « Flambeur »
		GameData.spawn_floating_text(self, pos, GameData.L("casino_jackpot"), Color(1, 0.9, 0.2))
	else:
		_player.heal(30)
		GameData.spawn_floating_text(self, pos, GameData.L("casino_heal"), Color(0.4, 1, 0.5))
	_refresh_hud()

func _toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(_toast_label):
		_toast_label.visible = false

# --- Bannière de dialogue de boss (mise en scène, non bloquante) ---
var _bdlg: CanvasLayer
var _bdlg_panel: PanelContainer
var _bdlg_name: Label
var _bdlg_text: Label
var _bdlg_portrait: TextureRect
var _bdlg_tw: Tween
func _build_boss_dialog() -> void:
	_bdlg = CanvasLayer.new(); _bdlg.layer = 16
	add_child(_bdlg)
	_bdlg_panel = PanelContainer.new()
	_bdlg_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bdlg_panel.offset_left = -380; _bdlg_panel.offset_right = 380
	_bdlg_panel.offset_top = -170; _bdlg_panel.offset_bottom = -40
	# Si le contenu dépasse : grandit vers le HAUT et des deux côtés (reste centré, jamais hors écran).
	_bdlg_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bdlg_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.09, 0.92)
	sb.border_color = Color(0.85, 0.3, 0.3, 0.9)
	sb.set_border_width_all(2); sb.set_corner_radius_all(10); sb.set_content_margin_all(14)
	_bdlg_panel.add_theme_stylebox_override("panel", sb)
	_bdlg.add_child(_bdlg_panel)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 14)
	_bdlg_portrait = TextureRect.new()
	_bdlg_portrait.custom_minimum_size = Vector2(96, 96)
	# (PB1) Sans IGNORE_SIZE, la taille minimale = celle de l'IMAGE du portrait (grande illustration)
	# -> bannière démesurée, poussée hors de l'écran, portrait coupé en bas.
	_bdlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bdlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bdlg_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_bdlg_portrait)
	var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bdlg_name = Label.new()
	_bdlg_name.add_theme_font_size_override("font_size", 22)
	_bdlg_name.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
	vb.add_child(_bdlg_name)
	_bdlg_text = Label.new()
	_bdlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bdlg_text.custom_minimum_size = Vector2(600, 0)
	_bdlg_text.add_theme_font_size_override("font_size", 19)
	_bdlg_text.add_theme_color_override("font_color", Color(0.92, 0.9, 0.95))
	vb.add_child(_bdlg_text)
	hb.add_child(vb)
	_bdlg_panel.add_child(hb)

## Affiche une réplique de boss (portrait + nom + texte), fondu, non bloquant. Les répliques passent
## par une FILE : jamais deux bannières superposées (intro puis réplique de classe, phases…).
## `raw` : texte déjà entre guillemets ; `first` : prioritaire (intro, passe devant la file).
var _bdlg_queue: Array = []
var _bdlg_busy := false
var _bdlg_closed := false        # boss mort : plus aucune réplique (ré-ouvert au prochain défi)
func _boss_say(bname: String, text: String, raw := false, first := false) -> void:
	if _bdlg_closed:
		return
	var line := [bname, text if raw else "« %s »" % text]
	if first:
		_bdlg_queue.push_front(line)
	else:
		_bdlg_queue.append(line)
	while _bdlg_queue.size() > 4:            # rafale : on garde les plus récentes
		_bdlg_queue.remove_at(1)
	_bdlg_pump()

## ANNULATION FIABLE des dialogues (mort du boss, sortie de salle) : réplique en cours coupée net, file
## vidée, bannière et portrait masqués, dialogue plein écran fermé, pause/focus rendus. Les minuteries
## encore en vol retombent sur _bdlg_closed / file vide : aucune réplique ne peut plus sortir.
func _bdlg_cancel(close := true) -> void:
	_bdlg_closed = close
	_bdlg_queue.clear()
	if _bdlg_tw != null and _bdlg_tw.is_valid():
		_bdlg_tw.kill()
	_bdlg_tw = null
	_bdlg_busy = false
	if _bdlg != null and is_instance_valid(_bdlg):
		_bdlg_panel.modulate.a = 0.0
		_bdlg.visible = false
		_bdlg_portrait.texture = null
	if _dlg_layer != null and is_instance_valid(_dlg_layer):     # dialogue ouvert (Le Reflet)
		_dlg_lines = []
		_dlg_layer.queue_free()
		_dlg_layer = null
		get_tree().paused = false
	if _dlg_letterbox != null:
		GameData.hide_letterbox(_dlg_letterbox)
		_dlg_letterbox = null

var _gear_given := false
func _on_boss_killed(_pos: Vector2 = Vector2.ZERO) -> void:
	_bdlg_cancel(true)
	# Boss vaincu en NG+ : équipement garanti tant qu'il en reste à découvrir.
	if GameData.ngplus_tier() > 0 and not GameData.nightmare_mode and not _gear_given:
		_gear_given = true
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if _player != null and is_instance_valid(_player) and not _player.is_dead:
				_give_gear())
	if _toast_label != null and is_instance_valid(_toast_label):
		_toast_label.visible = false        # provocation du Reflet affichée en bandeau

func _bdlg_pump() -> void:
	if _bdlg_closed or _bdlg_busy or _bdlg_queue.is_empty():
		return
	# Pendant la cinématique d'éveil (carte portrait + nom en bas à gauche, ~2,6 s), on patiente :
	# les deux cartes occupaient le même bas d'écran.
	var ab = _room.get_active_boss() if (_room and is_instance_valid(_room) and _room.has_method("get_active_boss")) else null
	if ab != null and bool(ab.get("_in_intro")):
		get_tree().create_timer(0.3).timeout.connect(_bdlg_pump)
		return
	_bdlg_busy = true
	var line: Array = _bdlg_queue.pop_front()
	if _bdlg == null or not is_instance_valid(_bdlg):
		_build_boss_dialog()
	_bdlg_name.text = str(line[0])
	_bdlg_name.visible = str(line[0]) != ""
	_bdlg_text.text = str(line[1])
	# Portrait discret : illustration dédiée du boss (lisible en petit) sinon repli sur le sprite.
	var b = _room.get_active_boss() if (_room and _room.has_method("get_active_boss")) else null
	if b != null:
		var wi: int = int(b.world_idx) if b.get("world_idx") != null else -1
		if wi >= 0 and GameData.has_boss_portrait(wi):
			_bdlg_portrait.texture = load(GameData.boss_portrait_path(wi))
		elif b.get("_sprite") != null:
			_bdlg_portrait.texture = b._sprite.texture
	_bdlg.visible = true
	_bdlg_panel.modulate.a = 0.0
	if _bdlg_tw != null and _bdlg_tw.is_valid():
		_bdlg_tw.kill()
	_bdlg_tw = create_tween()
	_bdlg_tw.tween_property(_bdlg_panel, "modulate:a", 1.0, 0.25)
	# Durée de lecture proportionnelle au texte (intro longue ≈ 7 s, réplique courte ≈ 3,6 s).
	_bdlg_tw.tween_interval(clampf(1.2 + _bdlg_text.text.length() / 22.0, 3.6, 9.0))
	_bdlg_tw.tween_property(_bdlg_panel, "modulate:a", 0.0, 0.4)
	_bdlg_tw.tween_callback(func():
		if is_instance_valid(_bdlg): _bdlg.visible = false
		_bdlg_busy = false
		_bdlg_pump())

func _grant_free_relic() -> void:
	var relic := GameData.random_relic(_player.relics, _player.capped_relics())
	_player.grant_relic(relic)
	_relic_popup(relic)
	_refresh_hud()

## Carte de relique acquise (par-dessus le jeu, s'estompe toute seule).
func _relic_popup(id: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.offset_top = GameData.fs(120)
	center.offset_left = -400; center.offset_right = 400
	layer.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.15, 0.96)
	sb.border_color = Color(0.7, 0.5, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(GameData.fs(18))
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", GameData.fs(6))
	panel.add_child(v)
	var head := Label.new()
	head.text = "✦ " + GameData.L("relic_new") + " ✦"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", GameData.fs(20))
	head.add_theme_color_override("font_color", Color(0.85, 0.7, 1.0))
	v.add_child(head)
	var nm := Label.new()
	nm.text = GameData.relic_name(id)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", GameData.fs(28))
	nm.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	v.add_child(nm)
	GameData.play_sfx("collect")
	panel.modulate = Color(1, 1, 1, 0)
	panel.scale = Vector2(0.8, 0.8)
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(panel, "scale", Vector2(1, 1), 0.25)
	tw.tween_interval(1.9)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)

func _devil_pact() -> void:
	_player.max_health = maxi(20, _player.max_health - 20)
	if _player.health > _player.max_health:
		_player.health = _player.max_health
	_player.grant_relic(GameData.random_relic(_player.relics, _player.capped_relics()))
	_player.grant_relic(GameData.random_relic(_player.relics, _player.capped_relics()))
	_toast(GameData.L("devil_done"))
	_refresh_hud()

func _open_chest(info: Dictionary = {}) -> void:
	GameData.meta_add("chests_opened")                      # succès exploration
	_player.add_gold(randi_range(10, 30))
	if info.get("rare", false):
		GameData.meta_add("gold_chests_opened")
		_player.add_gold(randi_range(10, 20))              # coffre rare : butin un peu meilleur
	var r := randi() % 100
	if r < 45:                                   # relique passive (build)
		var relic := GameData.random_relic(_player.relics, _player.capped_relics())
		_player.grant_relic(relic)
		_relic_popup(relic)
	elif r < 72:
		# Arme ou bouclier PAS ENCORE possédé ; si on a tout, une relique à la place.
		if not _give_gear():
			var rel := GameData.random_relic(_player.relics, _player.capped_relics())
			_player.grant_relic(rel)
			_relic_popup(rel)
	elif r < 90:
		var it: int = [Player.ActiveItem.MEDKIT, Player.ActiveItem.SHIELD, Player.ActiveItem.OVERDRIVE, Player.ActiveItem.BLINK][randi() % 4]
		_player.set_active_item(it)
		_toast(GameData.L("chest_item"))
	else:
		_player.heal(20)
		_toast(GameData.L("chest_gold_heal"))
	_refresh_hud()

## Pièce d'équipement tirée au sort selon la boucle et le monde (cf. Arsenal). Faux si tout est déjà là.
func _give_gear() -> bool:
	var g: Dictionary = Player.ARS.pick(Player.ARS.pool(_player.weapons, _player.shields, GameData.ngplus_tier(), GameData.current_world()))
	if g.is_empty():
		return false
	if g.kind == "weapon":
		_player.set_weapon_type(int(g.id))
		_toast("%s (%s · %s)  —  %s" % [GameData.L("chest_weapon"), GameData.weapon_name(g.id), GameData.rarity_name(Player.ARS.rarity(g.id)),
			GameData.L("weapon_hint") % GameData.prompt_key("weapon_next")])
	else:
		_player.obtain_shield(int(g.id))
		_toast("%s%s (%s)  —  %s" % [GameData.L("chest_shield"), GameData.shield_name(g.id), GameData.rarity_name(Player.ARS.rarity(g.id, true)), GameData.prompt_key("block")])
	GameData.play_sfx("sfx_powerup", -2.0)
	return true

# ------------------------------------------------------------------ boutique
func _open_shop() -> void:
	_shop_open = true
	get_tree().paused = true
	var items := [
		{"label": GameData.L("shop_full_heal"), "cost": 30, "tip": GameData.L("shop_full_heal"), "cb": func(): _player.heal(9999)},
		{"label": GameData.L("shop_maxhp"), "cost": 55, "tip": GameData.L("shop_maxhp"), "cb": func(): _player.max_health += 30; _player.heal(30)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_shotgun"), "cost": 60, "wpn": Player.Weapon.SHOTGUN, "tip": GameData.weapon_desc(Player.Weapon.SHOTGUN), "cb": func(): _player.set_weapon_type(Player.Weapon.SHOTGUN)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_laser"), "cost": 60, "wpn": Player.Weapon.LASER, "tip": GameData.weapon_desc(Player.Weapon.LASER), "cb": func(): _player.set_weapon_type(Player.Weapon.LASER)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_boomerang"), "cost": 55, "wpn": Player.Weapon.BOOMERANG, "tip": GameData.weapon_desc(Player.Weapon.BOOMERANG), "cb": func(): _player.set_weapon_type(Player.Weapon.BOOMERANG)},
		{"label": GameData.L("shop_item") + GameData.L("item_medkit"), "cost": 40, "tip": GameData.item_desc(Player.ActiveItem.MEDKIT), "cb": func(): _player.set_active_item(Player.ActiveItem.MEDKIT)},
		{"label": GameData.L("shop_item") + GameData.L("item_shield"), "cost": 45, "tip": GameData.item_desc(Player.ActiveItem.SHIELD), "cb": func(): _player.set_active_item(Player.ActiveItem.SHIELD)},
		{"label": GameData.L("shop_item") + GameData.L("item_overdrive"), "cost": 65, "tip": GameData.item_desc(Player.ActiveItem.OVERDRIVE), "cb": func(): _player.set_active_item(Player.ActiveItem.OVERDRIVE)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_piercer"), "cost": 70, "wpn": Player.Weapon.PIERCER, "tip": GameData.weapon_desc(Player.Weapon.PIERCER), "cb": func(): _player.set_weapon_type(Player.Weapon.PIERCER)},
		{"label": GameData.L("shop_item") + GameData.L("item_blink"), "cost": 50, "tip": GameData.item_desc(Player.ActiveItem.BLINK), "cb": func(): _player.set_active_item(Player.ActiveItem.BLINK)},
		{"label": GameData.L("shop_bombs"), "cost": 25, "tip": GameData.L("shop_bombs"), "cb": func(): _player.bombs += 3},
	]
	# Équipement de la boucle : le marchand propose jusqu'à trois pièces que l'on n'a pas encore.
	var extra: Array = Player.ARS.pool(_player.weapons, _player.shields, GameData.ngplus_tier(), GameData.current_world()) \
		.filter(func(e): return e.kind == "shield" or int(e.id) > 4)
	extra.shuffle()
	for e in extra.slice(0, 3):
		var gid: int = int(e.id)
		var rar: int = Player.ARS.rarity(gid, e.kind == "shield")
		if e.kind == "shield":
			items.append({"label": "%s%s (%s)" % [GameData.L("shop_shield"), GameData.shield_name(gid), GameData.rarity_name(rar)], "cost": 55 + 35 * rar,
				"shd": gid, "tip": GameData.shield_desc(gid), "cb": func(): _player.obtain_shield(gid)})
		else:
			items.append({"label": "%s%s (%s)" % [GameData.L("shop_weapon"), GameData.weapon_name(gid), GameData.rarity_name(rar)], "cost": 60 + 45 * rar,
				"wpn": gid, "tip": GameData.weapon_desc(gid), "cb": func(): _player.set_weapon_type(gid)})
	# Modificateur NG+ « Cupidité » : prix majorés.
	if GameData.has_ng_mod("greed"):
		for it in items:
			it.cost = int(it.cost * 1.25)
	var panel := GameData.build_menu_panel(self, "", items.size(), 560.0)
	var layer: CanvasLayer = panel.layer
	var vbox: VBoxContainer = panel.body
	var title: Label = panel.title
	title.text = "%s  —  %s : %d" % [GameData.L("merchant"), GameData.L("gold"), _player.gold]
	var first_btn: Button = null
	for it in items:
		var b := Button.new()
		b.text = "%s  (%d %s)" % [it.label, it.cost, GameData.L("gold")]
		if int(it.get("wpn", 0)) in _player.weapons:
			b.text = "%s  (%s)" % [it.label, GameData.L("weapon_owned")]
		b.tooltip_text = it.get("tip", "")
		b.custom_minimum_size = Vector2(0, GameData.fs(48))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", GameData.fs(20))
		b.focus_mode = Control.FOCUS_ALL
		b.focus_entered.connect(func(): b.modulate = Color(1.2, 1.2, 1.05); GameData.play_ui())
		b.focus_exited.connect(func(): b.modulate = Color.WHITE)
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func():
			if int(it.get("wpn", 0)) in _player.weapons:
				_player.equip_weapon(int(it.wpn))          # déjà possédée : équipée, jamais repayée
				_toast(it.label)
			elif int(it.get("shd", 0)) in _player.shields:
				_player.equip_shield(int(it.shd))
				_toast(it.label)
			elif _player.gold >= it.cost:
				_player.add_gold(-it.cost)
				it.cb.call()
				if it.has("wpn") or it.has("shd"):
					b.text = "%s  (%s)" % [it.label, GameData.L("weapon_owned")]
				title.text = "%s  —  %s : %d" % [GameData.L("merchant"), GameData.L("gold"), _player.gold]
				_toast(GameData.L("bought") + it.label)
			else:
				_toast(GameData.L("not_enough")))
		vbox.add_child(b)
		if first_btn == null:
			first_btn = b
	# (PB5-A) Échap / Start / B ferment la BOUTIQUE (et seulement elle). Sans ce raccourci, la
	# touche remontait jusqu'à Main._unhandled_input -> le menu pause s'ouvrait par-dessus.
	var evs: Array = []
	for act in ["pause", "ui_cancel"]:
		var ev := InputEventAction.new(); ev.action = act
		evs.append(ev)
	var sc := Shortcut.new()
	sc.events = evs
	panel.close.shortcut = sc
	panel.close.shortcut_in_tooltip = false
	panel.close.pressed.connect(func():
		layer.queue_free()
		_shop_open = false
		get_tree().paused = false
		_refresh_hud())
	if first_btn:
		first_btn.grab_focus()

## Effet de salle « Braises » : zone télégraphiée sous le joueur (même lecture que celles des boss).
func _fx_hazard() -> void:
	if _room == null or not is_instance_valid(_room):
		return
	var pos: Vector2 = _player.global_position
	var dmg := 8 + 3 * GameData.current_world()
	GameData.spawn_hazard_telegraph(_room, pos, 105.0, 1.1, Color(1.0, 0.45, 0.15))
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if _player != null and is_instance_valid(_player) and not _player.is_invincible() \
				and GameData.rfx.active() and _player.global_position.distance_to(pos) <= 105.0:
			_player.take_damage(dmg, Vector2.ZERO, _player.HIT_ZONE))
