extends CanvasLayer

## #11 — Écran de fin DÉDIÉ du cycle-malédiction : « LA BOUCLE ».
## Affiché après le dernier monde vaincu en cycle-malédiction (NG+2 et plus), à la place d'une
## simple bannière. Mise en scène : fond qui s'assombrit vers le violet, le portrait du héros
## et son REFLET (miroir corrompu) qui se rapprochent, puis le texte révélé ligne à ligne.
## Toute touche / clic / bouton accélère : 1er appui = tout afficher, ensuite les choix.
## Les deux issues restent celles du jeu : affronter le Reflet (la boucle continue) ou le menu.

signal choice(face_reflection: bool)

const LINE_KEYS := ["curse_end_l1", "curse_end_l2", "curse_end_l3", "curse_end_l4", "curse_end_l5", "curse_end_l6"]
const LINE_DELAY := 2.4          # secondes entre deux lignes
const FIRST_DELAY := 2.2         # après l'apparition du titre et des portraits
const VIOLET := Color(0.42, 0.18, 0.6)

var _lines: Array[Label] = []
var _choices: HBoxContainer
var _footer: Label
var _hero: TextureRect
var _mirror: TextureRect
var _seq: Tween
var _all_shown := false
var _choices_shown := false

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS      # l'arbre est en pause pendant l'écran
	_build()
	_play()

# ------------------------------------------------------------------ construction
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.name = "Bg"
	add_child(bg)
	# Halo violet central, qui « respire » (la corruption).
	var glow := TextureRect.new()
	glow.name = "Glow"
	glow.texture = GameData.light_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.modulate = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.0)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var root := VBoxContainer.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 10)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var title := Label.new()
	title.name = "Title"
	title.text = GameData.L("curse_end_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", GameData.fs(60))
	title.add_theme_color_override("font_color", Color(0.86, 0.72, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(0.25, 0.05, 0.35, 0.9))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.modulate.a = 0.0
	root.add_child(title)

	# Le héros et son reflet : même portrait, le second en miroir, corrompu.
	var faces := HBoxContainer.new()
	faces.name = "Faces"
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 160)
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(faces)
	var tex: Texture2D = null
	var pp := GameData.class_portrait_path(GameData.selected_class)
	if ResourceLoader.exists(pp):
		tex = load(pp)
	var side := float(GameData.fs(150))
	_hero = _face(tex, false, Color(1, 1, 1, 0.0))
	_mirror = _face(tex, true, Color(0.62, 0.36, 0.9, 0.0))
	_hero.custom_minimum_size = Vector2(side, side)
	_mirror.custom_minimum_size = Vector2(side, side)
	faces.add_child(_hero)
	faces.add_child(_mirror)

	var text_box := VBoxContainer.new()
	text_box.name = "Lines"
	text_box.add_theme_constant_override("separation", 6)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(text_box)
	for k in LINE_KEYS:
		var l := Label.new()
		l.text = GameData.L(k)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(900, 0)
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		l.add_theme_font_size_override("font_size", GameData.fs(22))
		l.add_theme_color_override("font_color", Color(0.88, 0.85, 0.94))
		l.modulate.a = 0.0
		text_box.add_child(l)
		_lines.append(l)
	# La dernière ligne (l'issue) ressort davantage.
	_lines[_lines.size() - 1].add_theme_color_override("font_color", Color(0.86, 0.72, 1.0))

	_footer = Label.new()
	_footer.name = "Footer"
	_footer.text = footer_text()
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.add_theme_font_size_override("font_size", GameData.fs(16))
	_footer.add_theme_color_override("font_color", UI.TEXT_DIM)
	_footer.modulate.a = 0.0
	root.add_child(_footer)

	_choices = HBoxContainer.new()
	_choices.name = "Choices"
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation", 24)
	_choices.visible = false
	root.add_child(_choices)
	var face_btn := UI.make_button(GameData.L("curse_end_face"), 380, 52, 24)
	face_btn.name = "Face"
	face_btn.pressed.connect(func(): _pick(true))
	_choices.add_child(face_btn)
	var menu_btn := UI.make_button(GameData.L("main_menu"), 300, 52, 24)
	menu_btn.name = "Menu"
	menu_btn.pressed.connect(func(): _pick(false))
	_choices.add_child(menu_btn)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = GameData.L("curse_end_skip")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -36; hint.offset_bottom = -12
	hint.add_theme_font_size_override("font_size", GameData.fs(14))
	hint.add_theme_color_override("font_color", Color(0.55, 0.5, 0.62, 0.7))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

func _face(tex: Texture2D, flip: bool, mod: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.flip_h = flip
	t.modulate = mod
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Pied de page : cycle atteint + total de créatures dévorées (méta) — chiffres du joueur.
static func footer_text() -> String:
	# Affiché APRÈS l'incrément de fin de monde : le cycle achevé est le palier précédent.
	var tier: int = maxi(GameData.ngplus_tier() - 1, 1)
	var dev: int = int(GameData.meta_stats.get("curse_devoured", 0))
	return GameData.L("curse_end_footer") % [tier, dev]

# ------------------------------------------------------------------ séquence
func _play() -> void:
	var title: Label = get_node("Root/Title")
	var glow: TextureRect = get_node("Glow")
	var bg: ColorRect = get_node("Bg")
	_seq = create_tween()
	_seq.set_parallel(true)
	_seq.tween_property(bg, "color", Color(0.05, 0.02, 0.08, 1.0), 2.5)
	_seq.tween_property(glow, "modulate:a", 0.28, 3.0)
	_seq.tween_property(title, "modulate:a", 1.0, 1.6)
	_seq.tween_property(_hero, "modulate:a", 1.0, 2.0).set_delay(0.6)
	_seq.tween_property(_mirror, "modulate:a", 0.85, 2.6).set_delay(1.2)
	var t := FIRST_DELAY
	for l in _lines:
		_seq.tween_property(l, "modulate:a", 1.0, 1.2).set_delay(t)
		t += LINE_DELAY
	_seq.tween_property(_footer, "modulate:a", 1.0, 1.0).set_delay(t)
	_seq.chain().tween_callback(_on_sequence_done)
	# Respiration du halo + le reflet qui « vacille » (boucle infinie, indépendante).
	var breathe := create_tween().set_loops()
	breathe.tween_property(glow, "modulate:a", 0.4, 2.2).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(glow, "modulate:a", 0.22, 2.2).set_trans(Tween.TRANS_SINE)

func _on_sequence_done() -> void:
	_all_shown = true
	_show_choices()

## Accélère : 1er appui = tout afficher d'un coup ; le choix se fait ensuite aux boutons.
func skip() -> void:
	if _choices_shown:
		return
	if _seq and _seq.is_valid():
		_seq.kill()
	get_node("Root/Title").modulate.a = 1.0
	get_node("Bg").color = Color(0.05, 0.02, 0.08, 1.0)
	_hero.modulate.a = 1.0
	_mirror.modulate.a = 0.85
	for l in _lines:
		l.modulate.a = 1.0
	_footer.modulate.a = 1.0
	_all_shown = true
	_show_choices()

func _show_choices() -> void:
	if _choices_shown:
		return
	_choices_shown = true
	_choices.visible = true
	_choices.modulate.a = 0.0
	create_tween().tween_property(_choices, "modulate:a", 1.0, 0.6)
	var hint := get_node_or_null("Hint")
	if hint:
		hint.visible = false
	(_choices.get_node("Face") as Button).grab_focus()

func choices_visible() -> bool:
	return _choices_shown

func _input(event: InputEvent) -> void:
	if _choices_shown:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		skip()
		get_viewport().set_input_as_handled()

func _pick(face: bool) -> void:
	choice.emit(face)
