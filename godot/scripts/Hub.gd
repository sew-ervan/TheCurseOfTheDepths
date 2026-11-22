extends Node2D
## Le hub (campement). Portage de Game::initHub. Salle unique avec 3 statues pour
## choisir sa classe et une porte pour entrer dans le donjon.

signal enter_dungeon

const PLAYER_SCENE := preload("res://scenes/Player.tscn")

var _player: Node2D
var _status: Label
var _hint_label: Label
var _statues: Array = []          # [{rect, class, node, label}]
var _door_rect: Rect2
var _door_node: ColorRect
var _blacksmith_rect: Rect2
var _forge_open := false
var _class_panel: PanelContainer      # panneau d'explication de classe (proximité)
var _class_panel_label: Label
var _class_panel_portrait: TextureRect
var _class_panel_class := -1

func _ready() -> void:
	_build_environment()
	_spawn_player()
	_build_statues()
	_build_blacksmith()
	_build_door()
	_build_hud()

func _build_environment() -> void:
	var s := GameData.ROOM_SIZE
	var floor := ColorRect.new()
	floor.color = Color(0.14, 0.12, 0.16)
	floor.size = s
	floor.z_index = -10
	add_child(floor)
	var border := ColorRect.new()
	border.color = Color(0.08, 0.07, 0.1)
	border.size = Vector2(s.x, GameData.WALL_MARGIN); border.z_index = -9
	add_child(border)
	var b2 := border.duplicate(); b2.position = Vector2(0, s.y - GameData.WALL_MARGIN); add_child(b2)
	var b3 := ColorRect.new(); b3.color = border.color; b3.size = Vector2(GameData.WALL_MARGIN, s.y); b3.z_index = -9
	add_child(b3)
	var b4 := b3.duplicate(); b4.position = Vector2(s.x - GameData.WALL_MARGIN, 0); add_child(b4)
	# Feu de camp central (repère visuel).
	# Feu de camp : bûches (caisse) + halo lumineux orange (au lieu d'un carré plat).
	var fpos := GameData.ROOM_SIZE * 0.5
	var logs := Sprite2D.new()
	logs.texture = GameData.crate_texture()
	logs.position = fpos
	logs.scale = Vector2(0.9, 0.6)
	logs.modulate = Color(0.4, 0.28, 0.16)
	logs.z_index = -8
	add_child(logs)
	var glow := Sprite2D.new()
	glow.texture = GameData.light_texture()
	glow.position = fpos - Vector2(0, 10)
	glow.scale = Vector2(1.4, 1.4)
	glow.modulate = Color(1.0, 0.55, 0.15, 0.8)
	glow.z_index = -7
	add_child(glow)
	var tw := glow.create_tween().set_loops()
	tw.tween_property(glow, "scale", Vector2(1.6, 1.6), 0.7)
	tw.tween_property(glow, "scale", Vector2(1.4, 1.4), 0.7)

func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_player.global_position = Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.65)
	var cam := _player.get_node("Camera2D") as Camera2D
	var s := GameData.ROOM_SIZE
	cam.limit_left = 0; cam.limit_top = 0
	cam.limit_right = int(s.x); cam.limit_bottom = int(s.y)

func _build_statues() -> void:
	var n := GameData.CLASS_COUNT
	var spacing := 260.0
	var center_x := GameData.ROOM_SIZE.x * 0.5
	for i in n:
		var pos := Vector2(center_x + (i - (n - 1) * 0.5) * spacing, 260)
		# Socle en pierre.
		var ped := ColorRect.new()
		ped.color = Color(0.2, 0.19, 0.24)
		ped.size = Vector2(96, 26)
		ped.position = pos + Vector2(-48, 58)
		add_child(ped)
		# Figurine de la classe = vrai sprite DESSINÉ animé (idle), même source que le joueur et
		# le lobby (GameData.class_char_set). Normalisée sur la boîte englobante, pieds sur le socle.
		var node := AnimatedSprite2D.new()
		var set_name := GameData.class_char_set(i)
		if GameData.has_char_set(set_name):
			var frames := GameData.build_char_frames(set_name)
			if frames != null:
				node.sprite_frames = frames
				node.animation = "idle"
				node.play("idle")
				node.centered = false
				var ft := frames.get_frame_texture("idle", 0)
				if ft != null:
					var img := ft.get_image()
					var used := img.get_used_rect()
					var sc := 150.0 / maxf(1.0, float(used.size.y))   # figurine ~150 px de haut
					node.scale = Vector2(sc, sc)
					node.position = pos + Vector2(
						-(float(used.position.x) + float(used.size.x) * 0.5) * sc,
						58.0 - float(used.position.y + used.size.y) * sc)  # pieds sur le socle
		node.position = node.position if node.sprite_frames != null else pos
		add_child(node)
		var label := Label.new()
		label.text = GameData.class_display(i)
		label.position = pos + Vector2(-55, 90)
		label.add_theme_font_size_override("font_size", GameData.fs(20))
		add_child(label)
		# Icône de classe (vrai art vectoriel) flottant au-dessus de la statue.
		var icon := Sprite2D.new()
		var itex := load(GameData.class_icon_path(i)) as Texture2D
		if itex:
			icon.texture = itex
			icon.scale = Vector2(0.34, 0.34)   # ~87px
			icon.position = pos + Vector2(0, -118)
			add_child(icon)
		_statues.append({
			"rect": Rect2(pos - Vector2(70, 90), Vector2(140, 210)),
			"class": i, "node": node, "icon": icon, "icon_base": icon.position.y,
		})

func _build_blacksmith() -> void:
	var pos := Vector2(240, GameData.ROOM_SIZE.y * 0.5)
	# Socle + enclume (caisse en bois) + figure du forgeron (marchand teinté « forge »).
	var ped := ColorRect.new()
	ped.color = Color(0.2, 0.19, 0.24)
	ped.size = Vector2(110, 26)
	ped.position = pos + Vector2(-55, 58)
	add_child(ped)
	# Enclume dessinée (assets/textures/anvil.png) — remplace l'ancienne caisse teintée en gris.
	var anvil := Sprite2D.new()
	anvil.texture = load("res://assets/textures/anvil.png")
	anvil.position = pos + Vector2(40, 34)
	anvil.scale = Vector2(1.6, 1.6)
	add_child(anvil)
	# Forgeron = sprite DESSINÉ (set soldier) teinté forge, au lieu du vieux strip player_knight.
	# Normalisé sur la boîte englobante (~128 px) → proportionné à l'enclume, pieds au sol.
	var smith := AnimatedSprite2D.new()
	if GameData.has_char_set("soldier"):
		var sf := GameData.build_char_frames("soldier")
		if sf != null:
			smith.sprite_frames = sf
			smith.animation = "idle"
			smith.play("idle")
			smith.centered = false
			smith.modulate = Color(0.78, 0.56, 0.5)   # teinte forge chaude sombre
			var ft := sf.get_frame_texture("idle", 0)
			if ft != null:
				var img := ft.get_image()
				var used := img.get_used_rect()
				var sc := 128.0 / maxf(1.0, float(used.size.y))
				smith.scale = Vector2(sc, sc)
				smith.position = pos + Vector2(
					-34.0 - (float(used.position.x) + float(used.size.x) * 0.5) * sc,
					58.0 - float(used.position.y + used.size.y) * sc)
			add_child(smith)
	var label := Label.new()
	label.text = GameData.L("forge")
	label.position = pos + Vector2(-45, 90)
	label.add_theme_font_size_override("font_size", GameData.fs(20))
	add_child(label)
	_blacksmith_rect = Rect2(pos - Vector2(85, 85), Vector2(180, 180))

func _build_door() -> void:
	var s := GameData.ROOM_SIZE
	var pos := Vector2(s.x - 200, s.y * 0.5)
	_door_node = ColorRect.new()
	_door_node.color = Color(0.25, 0.15, 0.1)
	_door_node.size = Vector2(90, 140)
	_door_node.position = pos - Vector2(45, 70)
	add_child(_door_node)
	var tex := load("res://assets/textures/door.png") as Texture2D
	if tex:
		# door.png fait 669×373 avec de grandes marges → on le met à une taille propre
		# (~200 px de haut) au lieu de l'échelle 2 (≈1338 px, démesuré).
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.position = pos
		var target_h := 220.0
		spr.scale = Vector2(target_h / tex.get_height(), target_h / tex.get_height())
		add_child(spr)
		# Halo vert « sortie franchissable » au pied de la porte (cohérent avec les portes de salle).
		var glow := Sprite2D.new()
		glow.texture = GameData.light_texture()
		glow.position = pos
		glow.scale = Vector2(1.8, 1.8)
		glow.modulate = Color(0.3, 0.9, 0.4, 0.35)
		glow.z_index = -1
		add_child(glow)
		_door_node.visible = false
	_door_rect = Rect2(pos - Vector2(80, 110), Vector2(160, 220))

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint_label = Label.new()
	_hint_label.position = Vector2(20, 14)
	_hint_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_hint_label)
	_refresh_hint()
	_status = Label.new()
	_status.position = Vector2(20, 46)
	_status.add_theme_font_size_override("font_size", 22)
	layer.add_child(_status)
	# Panneau d'explication de classe (ancré en bas, visible près d'une statue).
	_class_panel = PanelContainer.new()
	_class_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_class_panel.offset_left = -320
	_class_panel.offset_right = 320
	_class_panel.offset_top = -190
	_class_panel.offset_bottom = -20
	_class_panel.visible = false
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	# Portrait de classe (illustration IA locale) à gauche du texte.
	_class_panel_portrait = TextureRect.new()
	_class_panel_portrait.custom_minimum_size = Vector2(150, 150)
	_class_panel_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_class_panel_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(_class_panel_portrait)
	_class_panel_label = Label.new()
	_class_panel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_class_panel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_class_panel_label.add_theme_font_size_override("font_size", 20)
	hb.add_child(_class_panel_label)
	_class_panel.add_child(hb)
	layer.add_child(_class_panel)
	_refresh_status()

## Affiche l'explication détaillée de la classe dont le joueur est proche (sinon masque).
func _update_class_panel() -> void:
	if _class_panel == null:
		return
	var p := _player.global_position
	var near := -1
	for st in _statues:
		if st.rect.grow(60.0).has_point(p):
			near = st.class
			break
	# État visuel de l'icône : survol (proche) ou classe choisie -> icône agrandie,
	# surélevée, légèrement flottante et éclaircie (états de sélection, Partie 3).
	var tt := Time.get_ticks_msec() / 1000.0
	for st in _statues:
		if st.get("icon") == null:
			continue
		var hot: bool = (st.class == near) or (st.class == GameData.selected_class)
		var ts := 0.46 if hot else 0.34
		st.icon.scale = st.icon.scale.lerp(Vector2(ts, ts), 0.18)
		var bob := (sin(tt * 3.2) * 6.0 - 12.0) if hot else 0.0
		st.icon.position.y = lerpf(st.icon.position.y, st.icon_base + bob, 0.18)
		st.icon.modulate = st.icon.modulate.lerp(Color(1.35, 1.35, 1.35) if hot else Color.WHITE, 0.18)
	if near == -1:
		_class_panel.visible = false
		_class_panel_class = -1
		return
	if near != _class_panel_class:
		_class_panel_class = near
		_class_panel_label.text = GameData.class_desc(near)
		# Illustration IA locale de la classe (si générée).
		if _class_panel_portrait != null:
			if GameData.has_class_portrait(near):
				_class_panel_portrait.texture = load(GameData.class_portrait_path(near))
				_class_panel_portrait.visible = true
			else:
				_class_panel_portrait.visible = false
	_class_panel.visible = true

func _refresh_status() -> void:
	_status.text = GameData.L("class_chosen") + GameData.class_display(GameData.selected_class)
	for st in _statues:
		st.node.modulate = Color(1.4, 1.4, 1.4) if st.class == GameData.selected_class else Color.WHITE

func _refresh_hint() -> void:
	if _hint_label:
		var k := GameData.prompt_key("interact")
		_hint_label.text = GameData.L("hub_hint") % [k, k, k]

func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _forge_open:
		return
	_refresh_hint()   # touche adaptée au périphérique actif (clavier/manette)
	# Panneau d'explication : affiché tant que le joueur est près d'une statue (chaque frame).
	_update_class_panel()
	if not Input.is_action_just_pressed("interact"):
		return
	var p := _player.global_position
	for st in _statues:
		if st.rect.has_point(p):
			GameData.selected_class = st.class
			_player.call_deferred("_apply_class_stats")
			_player.call_deferred("_setup_sprite")
			_refresh_status()
			return
	if _blacksmith_rect.has_point(p):
		_open_forge()
		return
	if _door_rect.has_point(p):
		enter_dungeon.emit()

# ------------------------------------------------------------------ forgeron
func _open_forge() -> void:
	_forge_open = true
	get_tree().paused = true
	var est := 4 + 1 + GameData.UNLOCK_ORDER.size() + 1      # upgrades + titre + déblocages
	var panel := GameData.build_menu_panel(self, "", est, 600.0)
	var layer: CanvasLayer = panel.layer
	var v: VBoxContainer = panel.body
	var title: Label = panel.title
	var rows: Array = []
	# Améliorations de stats (niveaux cumulables).
	for key in ["health", "damage", "armor", "speed"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, GameData.fs(42))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", GameData.fs(20))
		_style_forge_btn(b)
		b.pressed.connect(func():
			if GameData.buy_upgrade(key):
				_refresh_forge(title, rows))
		v.add_child(b)
		rows.append({"type": "up", "key": key, "btn": b})
	# Arbre de déblocages (perks permanents à prérequis).
	var utitle := Label.new()
	utitle.text = GameData.L("unlocks_title")
	utitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	utitle.add_theme_font_size_override("font_size", GameData.fs(22))
	utitle.add_theme_color_override("font_color", Color(0.82, 0.7, 0.4))
	v.add_child(utitle)
	for id in GameData.UNLOCK_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, GameData.fs(40))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", GameData.fs(19))
		_style_forge_btn(b)
		b.pressed.connect(func():
			if GameData.buy_unlock(id):
				_refresh_forge(title, rows))
		v.add_child(b)
		rows.append({"type": "unlock", "id": id, "btn": b})
	panel.close.pressed.connect(func():
		layer.queue_free()
		_forge_open = false
		get_tree().paused = false)
	_refresh_forge(title, rows)
	if not rows.is_empty():
		rows[0].btn.grab_focus()

## Retour visuel de focus (navigation manette) sur un bouton du forgeron.
func _style_forge_btn(b: Button) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.focus_entered.connect(func(): b.modulate = Color(1.2, 1.2, 1.05); GameData.play_ui())
	b.focus_exited.connect(func(): b.modulate = Color.WHITE)
	b.mouse_entered.connect(b.grab_focus)

func _refresh_forge(title: Label, rows: Array) -> void:
	title.text = "%s   —   %s : %d" % [GameData.L("forge"), GameData.L("gold"), GameData.meta_gold]
	for r in rows:
		if r.type == "up":
			var lvl: int = GameData.meta_upgrades[r.key]
			r.btn.text = "%s  [%s %d]  —  %d %s" % [
				GameData.upgrade_label(r.key), GameData.L("level"), lvl,
				GameData.upgrade_cost(r.key), GameData.L("gold")]
		else:
			var id: String = r.id
			if GameData.is_unlocked(id):
				r.btn.text = GameData.L("unlock_owned") + GameData.unlock_label(id)
				r.btn.disabled = true
			elif not GameData.unlock_available(id):
				var pre: String = GameData.UNLOCK_DEFS[id]["prereq"]
				r.btn.text = "%s%s" % [GameData.L("unlock_locked"), GameData.unlock_label(pre)]
				r.btn.disabled = true
			else:
				r.btn.disabled = false
				r.btn.text = "%s  —  %d %s" % [GameData.unlock_label(id), GameData.unlock_cost(id), GameData.L("gold")]
