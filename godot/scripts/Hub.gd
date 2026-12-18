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
# --- Forgeron (menu catégorisé) ---
var _forge_layer: CanvasLayer
var _forge_cat := 0
var _forge_cat_btns: Array = []
var _forge_content: VBoxContainer
var _forge_header: Label
var _forge_res: Label
var _forge_root: Control
var _anvil_sparks: CPUParticles2D
var _anvil_glow: Sprite2D
const FORGE_CATS := ["weapons", "reforge", "upgrades", "recipes", "unlocks", "forge"]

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
	# Lueur de forge chaude qui pulse derrière l'enclume (foyer vivant).
	_anvil_glow = Sprite2D.new()
	_anvil_glow.texture = GameData.light_texture()
	_anvil_glow.position = anvil.position + Vector2(0, -6)
	_anvil_glow.scale = Vector2(0.8, 0.8)
	_anvil_glow.modulate = Color(1.0, 0.5, 0.18, 0.55)
	_anvil_glow.z_index = -1
	add_child(_anvil_glow)
	var gtw := _anvil_glow.create_tween().set_loops()
	gtw.tween_property(_anvil_glow, "modulate:a", 0.30, 0.9)
	gtw.tween_property(_anvil_glow, "modulate:a", 0.60, 0.9)
	# Étincelles d'ambiance qui jaillissent de l'enclume (légères, non intrusives).
	if GameData.high_particles:
		_anvil_sparks = CPUParticles2D.new()
		_anvil_sparks.position = anvil.position + Vector2(0, -14)
		_anvil_sparks.amount = 14
		_anvil_sparks.lifetime = 0.8
		_anvil_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_anvil_sparks.emission_sphere_radius = 6.0
		_anvil_sparks.direction = Vector2(0, -1)
		_anvil_sparks.spread = 42.0
		_anvil_sparks.gravity = Vector2(0, 220)
		_anvil_sparks.initial_velocity_min = 60.0
		_anvil_sparks.initial_velocity_max = 150.0
		_anvil_sparks.scale_amount_min = 1.0
		_anvil_sparks.scale_amount_max = 2.2
		_anvil_sparks.color = Color(1.0, 0.75, 0.3, 0.9)
		_anvil_sparks.z_index = 1
		add_child(_anvil_sparks)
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
	_blacksmith_rect = Rect2(pos - Vector2(85, 85), Vector2(180, 225))   # descend sous le socle solide (PB5-B)
	GameData.add_npc_blocker(self, pos + Vector2(0, 62), Vector2(130, 44))   # socle + enclume solides (PB5-B)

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
	layer.layer = 5          # couche HUD : visible en NEXT et ramenée dans la zone sûre sur mobile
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

# ================================================================ forgeron (menu catégorisé)
const FORGE_INPUT := preload("res://scripts/ForgeInput.gd")

func _open_forge() -> void:
	_forge_open = true
	_forge_cat = 0
	get_tree().paused = true
	GameData.play_sfx("sfx_shield", -5.0)          # « clang » métallique d'ouverture
	_forge_layer = CanvasLayer.new()
	_forge_layer.layer = 20
	_forge_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_forge_layer)
	var back := ColorRect.new()
	back.color = Color(0.04, 0.03, 0.06, 0.96)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_forge_layer.add_child(back)
	# Capteur d'entrées (Échap/B = fermer ; LB/RB, Q/E = changer de catégorie) actif en pause.
	var input := FORGE_INPUT.new()
	input.cancel.connect(_close_forge)
	input.cycle.connect(_forge_cycle_cat)
	_forge_layer.add_child(input)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_forge_layer.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.12, 0.99)
	sb.border_color = Color(0.82, 0.60, 0.28)
	sb.set_border_width_all(2); sb.set_corner_radius_all(12); sb.set_content_margin_all(GameData.fs(18))
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", GameData.fs(10))
	panel.add_child(outer)
	# En-tête : titre (palier) + barre de ressources (or + éclats).
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", GameData.fs(20))
	_forge_header = Label.new()
	_forge_header.add_theme_font_size_override("font_size", GameData.fs(30))
	_forge_header.add_theme_color_override("font_color", Color(0.96, 0.84, 0.5))
	_forge_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_forge_header)
	_forge_res = Label.new()
	_forge_res.add_theme_font_size_override("font_size", GameData.fs(22))
	_forge_res.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_forge_res)
	if GameData.mobile_ui_active():          # écran bas : « Fermer » dans l'en-tête laisse la hauteur aux listes
		var x := Button.new()
		x.text = GameData.L("close")
		x.custom_minimum_size.x = GameData.fs(120)
		x.add_theme_font_size_override("font_size", GameData.fs(18))
		x.pressed.connect(_close_forge)
		head.add_child(x)
	outer.add_child(head)
	outer.add_child(HSeparator.new())
	# Corps : deux volets [catégories | contenu].
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", GameData.fs(16))
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(cols)
	var catcol := VBoxContainer.new()
	catcol.add_theme_constant_override("separation", GameData.fs(6))
	catcol.custom_minimum_size = Vector2(GameData.fs(210), 0)
	cols.add_child(catcol)
	_forge_cat_btns.clear()
	for i in FORGE_CATS.size():
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(0, GameData.fs(46))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_font_size_override("font_size", GameData.fs(20))
		cb.text = "  " + _forge_cat_title(i)
		cb.add_theme_color_override("font_color", _forge_cat_color(i))
		var idx := i
		cb.focus_entered.connect(func(): GameData.play_ui(); _forge_select_cat(idx))
		cb.pressed.connect(func(): _forge_select_cat(idx); _forge_focus_content())
		cb.mouse_entered.connect(cb.grab_focus)
		catcol.add_child(cb)
		_forge_cat_btns.append(cb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vh := 720.0
	if get_viewport(): vh = get_viewport().get_visible_rect().size.y
	# Place réelle de l'en-tête, de l'aide et de « Fermer » (48 dp au doigt) : rien ne sort de l'écran.
	var touch: bool = GameData.mobile_ui_active()
	var rest := GameData.fs(30 + 36 + 40) + 50.0 + (GameData.touch_target_px() if touch else float(GameData.fs(44 + 30)))
	scroll.custom_minimum_size = Vector2(GameData.fs(560), minf(GameData.fs(520), vh - rest))
	cols.add_child(scroll)
	_forge_content = VBoxContainer.new()
	_forge_content.add_theme_constant_override("separation", GameData.fs(10))
	_forge_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_forge_content)
	# Aide de navigation + Fermer.
	var nav := Label.new()
	nav.text = GameData.L("forge_nav_hint")
	nav.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_theme_font_size_override("font_size", GameData.fs(14))
	nav.add_theme_color_override("font_color", Color(0.6, 0.58, 0.52))
	outer.add_child(nav)
	nav.visible = not touch                  # aide clavier/manette : inutile au doigt
	var close := Button.new()
	close.text = GameData.L("close")
	close.custom_minimum_size = Vector2(0, GameData.fs(44))
	close.add_theme_font_size_override("font_size", GameData.fs(20))
	close.mouse_entered.connect(close.grab_focus)
	close.pressed.connect(_close_forge)
	outer.add_child(close)
	close.visible = not touch
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	_forge_select_cat(0)
	_forge_cat_btns[0].grab_focus()

## Retour / Échap reviennent à la forge tant qu'elle est ouverte.
func close_overlay() -> bool:
	if _forge_open:
		_close_forge()
		return true
	return false

func _close_forge() -> void:
	if _forge_layer and is_instance_valid(_forge_layer):
		_forge_layer.queue_free()
	_forge_layer = null
	_forge_open = false
	get_tree().paused = false

func _forge_cycle_cat(dir: int) -> void:
	var n := FORGE_CATS.size()
	_forge_cat = (_forge_cat + dir + n) % n
	_forge_cat_btns[_forge_cat].grab_focus()       # focus_entered -> _forge_select_cat

func _forge_select_cat(i: int) -> void:
	_forge_cat = i
	for j in _forge_cat_btns.size():
		_forge_cat_btns[j].modulate = Color(1.3, 1.15, 0.75) if j == i else Color(0.7, 0.7, 0.75)
	_forge_build_content()
	_forge_refresh_header()

func _forge_focus_content() -> void:
	for c in _forge_content.get_children():
		var b := c.find_child("ActBtn", true, false)
		if b and not b.disabled:
			b.grab_focus(); return

func _forge_rebuild_keep() -> void:
	_forge_build_content()
	_forge_refresh_header()
	for c in _forge_content.get_children():
		var b := c.find_child("ActBtn", true, false)
		if b and not b.disabled:
			b.grab_focus(); return
	if _forge_cat < _forge_cat_btns.size():
		_forge_cat_btns[_forge_cat].grab_focus()

func _forge_refresh_header() -> void:
	_forge_header.text = "%s — %s" % [GameData.L("forge"), GameData.forge_tier_label(GameData.forge_tier)]
	_forge_res.text = "%s : %d     %s : %d" % [GameData.L("gold"), GameData.meta_gold, GameData.L("shards"), GameData.meta_shards]

func _forge_cat_title(i: int) -> String:
	return GameData.L("forge_cat_" + String(FORGE_CATS[i]))

func _forge_cat_color(i: int) -> Color:
	match FORGE_CATS[i]:
		"weapons": return Color(0.90, 0.55, 0.42)
		"reforge": return Color(0.74, 0.55, 0.95)
		"upgrades": return Color(0.52, 0.78, 0.95)
		"recipes": return Color(0.62, 0.88, 0.58)
		"unlocks": return Color(0.95, 0.80, 0.48)
		_: return Color(0.90, 0.64, 0.34)

func _forge_build_content() -> void:
	if _forge_content == null: return
	for c in _forge_content.get_children():
		c.queue_free()
	var cat: String = FORGE_CATS[_forge_cat]
	var desc := Label.new()
	desc.text = GameData.L("forge_desc_" + cat)
	desc.add_theme_font_size_override("font_size", GameData.fs(16))
	desc.add_theme_color_override("font_color", Color(0.72, 0.70, 0.62))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forge_content.add_child(desc)
	match cat:
		"weapons": _forge_cat_weapons()
		"reforge": _forge_cat_reforge()
		"upgrades": _forge_cat_upgrades()
		"recipes": _forge_cat_recipes()
		"unlocks": _forge_cat_unlocks()
		"forge": _forge_cat_forge()

func _forge_lock_note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", GameData.fs(18))
	l.add_theme_color_override("font_color", Color(0.72, 0.6, 0.5))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forge_content.add_child(l)

## Carte d'élément. state : 0 abordable, 1 ressources insuffisantes, 2 verrouillé, 3 possédé/max.
func _forge_card(title: String, lines: Array, cost_text: String, action_text: String, state: int, accent: Color, on_press: Callable) -> void:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.11, 0.15, 0.98) if state != 2 else Color(0.09, 0.085, 0.11, 0.98)
	sb.border_color = accent.darkened(0.1) if state == 0 else (Color(0.3, 0.6, 0.35) if state == 3 else Color(0.3, 0.3, 0.34))
	sb.set_border_width_all(1); sb.border_width_left = 5
	sb.set_corner_radius_all(8); sb.set_content_margin_all(GameData.fs(12))
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GameData.fs(14))
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", GameData.fs(2))
	row.add_child(info)
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", GameData.fs(21))
	tl.add_theme_color_override("font_color", accent.lightened(0.15) if state != 2 else Color(0.6, 0.6, 0.64))
	info.add_child(tl)
	for ln in lines:
		var l := Label.new()
		l.text = String(ln)
		l.add_theme_font_size_override("font_size", GameData.fs(16))
		l.add_theme_color_override("font_color", Color(0.84, 0.84, 0.88) if state != 2 else Color(0.62, 0.6, 0.58))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(l)
	var acol := VBoxContainer.new()
	acol.add_theme_constant_override("separation", GameData.fs(4))
	acol.custom_minimum_size = Vector2(GameData.fs(180), 0)
	row.add_child(acol)
	if cost_text != "":
		var cl := Label.new()
		cl.text = cost_text
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_font_size_override("font_size", GameData.fs(16))
		cl.add_theme_color_override("font_color", Color(0.95, 0.5, 0.42) if state == 1 else Color(0.92, 0.84, 0.52))
		acol.add_child(cl)
	var b := Button.new()
	b.name = "ActBtn"
	b.text = action_text
	b.custom_minimum_size = Vector2(0, GameData.fs(40))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", GameData.fs(18))
	b.disabled = (state != 0)
	if state == 0:
		b.focus_mode = Control.FOCUS_ALL
		b.focus_entered.connect(func(): b.modulate = Color(1.25, 1.2, 1.0))
		b.focus_exited.connect(func(): b.modulate = Color.WHITE)
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func():
			var ok: bool = on_press.is_valid() and bool(on_press.call())
			if ok:
				GameData.play_sfx("sfx_coin", -3.0)
				_spark_anvil()
			else:
				GameData.play_sfx("sfx_blip", -7.0)
			_forge_rebuild_keep())
	acol.add_child(b)
	_forge_content.add_child(card)

# --- Catégorie : Armes (maîtrise permanente par type) ---
func _forge_cat_weapons() -> void:
	var cap := GameData.weapon_mastery_cap()
	for wt in GameData.forge_weapons():
		var w := int(wt)
		var lvl := GameData.weapon_mastery_level(w)
		var maxed := GameData.weapon_mastery_maxed(w)
		var arrow_d := "" if maxed else " → +%d%%" % ((lvl + 1) * 8)
		var arrow_r := "" if maxed else " → +%d%%" % ((lvl + 1) * 5)
		var arrow_c := "" if maxed else " → +%d" % ((lvl + 1) * 2)
		var lines := [
			"%s %d/%d" % [GameData.L("level"), lvl, cap],
			"%s : +%d%%%s" % [GameData.L("forge_dmg"), lvl * 8, arrow_d],
			"%s : +%d%%%s" % [GameData.L("forge_rate"), lvl * 5, arrow_r],
			"%s : +%d%s" % [GameData.L("forge_crit"), lvl * 2, arrow_c],
			GameData.L("forge_rune_cur") % GameData.rune_label(GameData.weapon_rune_id(w)),
		]
		var c := GameData.weapon_mastery_cost(w)
		var state := 3 if maxed else (0 if GameData.can_master_weapon(w) else 1)
		var cost_text := "" if maxed else GameData.L("forge_cost") % [int(c["gold"]), int(c["shards"])]
		var act := GameData.L("forge_maxed") if maxed else GameData.L("forge_buy")
		_forge_card(GameData.weapon_label(w), lines, cost_text, act, state, _forge_cat_color(0),
			func() -> bool: return GameData.buy_weapon_mastery(w))

# --- Catégorie : Reforge (rune de spécialisation par arme) ---
func _forge_cat_reforge() -> void:
	if GameData.forge_tier < 1:
		_forge_lock_note(GameData.L("forge_locked_tier") % GameData.forge_tier_label(1))
		return
	var c := GameData.reforge_cost(0)
	for wt in GameData.forge_weapons():
		var w := int(wt)
		var lines := [GameData.L("forge_rune_cur") % GameData.rune_label(GameData.weapon_rune_id(w))]
		var state := 0 if GameData.can_reforge(w) else 1
		var cost_text := GameData.L("forge_cost") % [int(c["gold"]), int(c["shards"])]
		_forge_card(GameData.weapon_label(w), lines, cost_text, GameData.L("forge_reforge"), state, _forge_cat_color(1),
			func() -> bool: return GameData.reforge_weapon(w) != "")

# --- Catégorie : Stats (bonus permanents, or) ---
func _forge_cat_upgrades() -> void:
	for key in ["health", "damage", "armor", "speed", "guard"]:
		var k := String(key)
		var lvl := int(GameData.meta_upgrades[k])
		var mx := GameData.upgrade_cap()
		var at_max := GameData.upgrade_at_max(k)
		var cost := GameData.upgrade_cost(k)
		var lines := [
			"%s %d / %d" % [GameData.L("level"), mini(lvl, mx), mx],
			("%s +%d  (MAX)" % [GameData.L("forge_cur"), GameData.meta_bonus(k)]) if at_max
				else ("%s +%d  →  %s +%d" % [GameData.L("forge_cur"), GameData.meta_bonus(k), GameData.L("forge_next"), GameData.upgrade_bonus_at(k, lvl + 1)]),
		]
		if at_max:
			lines.append(GameData.L("upgrade_cap_hint") % (mx + GameData.UPGRADE_STEP))
		# État : 2 = indisponible (plafond atteint), 1 = or insuffisant, 0 = achetable.
		var state := 2 if at_max else (0 if GameData.can_buy_upgrade(k) else 1)
		var sh := GameData.upgrade_shards(k)
		var cost_text := "MAX" if at_max else ("%d %s" % [cost, GameData.L("gold")] if sh == 0 else GameData.L("forge_cost") % [cost, sh])
		_forge_card(GameData.upgrade_label(k), lines, cost_text, GameData.L("forge_buy"), state, _forge_cat_color(2),
			func() -> bool: return GameData.buy_upgrade(k))

# --- Catégorie : Recettes (effets permanents) ---
func _forge_cat_recipes() -> void:
	for id in GameData.RECIPE_ORDER:
		var rid := String(id)
		var d: Dictionary = GameData.RECIPE_DEFS[rid]
		var maxed := GameData.recipe_maxed(rid)
		var avail := GameData.recipe_available(rid)
		var state := 0
		if maxed: state = 3
		elif not avail: state = 2
		elif not GameData.can_craft(rid): state = 1
		var lines := []
		if not avail:
			lines.append(GameData.L("forge_locked_tier") % GameData.forge_tier_label(int(d["tier"])))
		var cost_text := GameData.L("forge_cost") % [int(d["gold"]), int(d["shards"])]
		var act := GameData.L("forge_owned") if maxed else GameData.L("forge_craft")
		_forge_card(GameData.recipe_label(rid), lines, cost_text, act, state, _forge_cat_color(3),
			func() -> bool: return GameData.craft_recipe(rid))

# --- Catégorie : Déblocages (arbre de perks) ---
func _forge_cat_unlocks() -> void:
	for id in GameData.UNLOCK_ORDER:
		var uid := String(id)
		var owned := GameData.is_unlocked(uid)
		var avail := GameData.unlock_available(uid)
		var state := 0
		var lines := []
		if owned:
			state = 3
		elif not avail:
			state = 2
			lines.append(GameData.L("unlock_locked") + GameData.unlock_label(GameData.UNLOCK_DEFS[uid]["prereq"]))
		elif not GameData.can_buy_unlock(uid):
			state = 1
		var cost_text := "" if owned else "%d %s" % [GameData.unlock_cost(uid), GameData.L("gold")]
		var act := GameData.L("forge_owned") if owned else GameData.L("forge_buy")
		_forge_card(GameData.unlock_label(uid), lines, cost_text, act, state, _forge_cat_color(4),
			func() -> bool: return GameData.buy_unlock(uid))

# --- Catégorie : Forge (progression de l'atelier par paliers) ---
func _forge_cat_forge() -> void:
	if GameData.forge_is_max_tier():
		_forge_card(GameData.forge_tier_label(GameData.forge_tier), [GameData.L("forge_maxed")],
			"", GameData.L("forge_maxed"), 3, _forge_cat_color(5), func() -> bool: return false)
		return
	var nt := GameData.forge_tier_next()
	var need_boss := int(GameData.FORGE_TIER_DEFS[nt].get("boss", 0))
	var boss_ok := GameData.forge_tier_boss_ok()
	var cst := GameData.forge_tier_cost()
	var lines := [GameData.L("forge_tier_cur") % GameData.forge_tier_label(GameData.forge_tier)]
	var state := 0
	if not boss_ok:
		state = 2
		lines.append(GameData.L("forge_need_boss") % need_boss + "  (%d/%d)" % [GameData.bosses_beaten(), need_boss])
	elif not GameData.can_upgrade_forge():
		state = 1
	var cost_text := GameData.L("forge_cost") % [int(cst["gold"]), int(cst["shards"])]
	_forge_card(GameData.forge_tier_label(nt), lines, cost_text, GameData.L("forge_buy"), state, _forge_cat_color(5),
		func() -> bool: return GameData.upgrade_forge())

## Petit jet d'étincelles sur l'enclume (retour visuel d'une amélioration réussie).
func _spark_anvil() -> void:
	if _anvil_sparks and is_instance_valid(_anvil_sparks):
		_anvil_sparks.restart()
		_anvil_sparks.emitting = true
	GameData.play_sfx("sfx_impact_light", -4.0)    # coup de marteau
