extends Node
## === DESIGN SYSTEM UI CENTRALISÉ ===============================================
## Palette, styles de boutons/panneaux et composants communs à TOUTES les interfaces
## (menu, paramètres, lobby, pause, inventaire, succès). Un seul endroit = cohérence.
## Thème : donjon maudit — sombre + accents or, bordures nettes, coins arrondis.

# --- Palette --------------------------------------------------------------------
const BG        := Color(0.055, 0.05, 0.075, 1.0)
const PANEL     := Color(0.11, 0.10, 0.14, 0.96)
const PANEL_2   := Color(0.14, 0.13, 0.18, 0.96)
const BORDER    := Color(0.30, 0.30, 0.37, 0.75)
const GOLD      := Color(0.90, 0.72, 0.32)
const GOLD_L    := Color(1.0, 0.88, 0.5)
const AMBER     := Color(0.95, 0.78, 0.35)
const BLUE      := Color(0.58, 0.76, 0.95)
const TEXT      := Color(0.90, 0.90, 0.94)
const TEXT_DIM  := Color(0.62, 0.62, 0.70)
const DANGER    := Color(0.90, 0.35, 0.33)
const OK_GREEN  := Color(0.45, 0.85, 0.5)

## Le survol ne prend le focus que si la souris vient VRAIMENT de bouger : un curseur posé au milieu
## de l'écran volait le focus à chaque page ouverte, et Entrée / A validait alors un autre bouton.
var _mouse_ms := -1000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(e: InputEvent) -> void:
	if (e is InputEventMouseMotion and e.relative.length() > 1.0) or e is InputEventMouseButton:
		_mouse_ms = Time.get_ticks_msec()

func mouse_active() -> bool:
	return Time.get_ticks_msec() - _mouse_ms < 400

func _sb(bg: Color, border: Color, bw: int, radius: int, ml := 16, mt := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = ml; s.content_margin_right = ml
	s.content_margin_top = mt; s.content_margin_bottom = mt
	return s

## StyleBox de panneau/fenêtre (bordure or discrète, coins arrondis).
func panel_box(gold := false) -> StyleBoxFlat:
	return _sb(PANEL, GOLD if gold else BORDER, 2, 10, 18, 14)

## Applique le style « bouton du design system » (états normal/survol/pressé/focus/désactivé)
## + son de navigation + survol souris = focus. Remplace l'ancien style par couleur seule.
func style_button(btn: Button, big := false) -> void:
	var r := 8
	var normal := _sb(Color(0.15, 0.14, 0.19, 0.95), BORDER, 2, r)
	var hover := _sb(Color(0.24, 0.19, 0.12, 0.98), GOLD, 2, r)
	var pressed := _sb(Color(0.10, 0.09, 0.12, 1.0), GOLD_L, 2, r)
	var disabled := _sb(Color(0.10, 0.10, 0.13, 0.55), Color(0.25, 0.25, 0.3, 0.4), 1, r)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", GOLD_L)
	btn.add_theme_color_override("font_focus_color", GOLD_L)
	btn.add_theme_color_override("font_pressed_color", GOLD_L)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.56))
	btn.focus_mode = Control.FOCUS_ALL
	# tick sonore + léger pop au focus (feedback d'interaction)
	if not btn.has_meta("_ui_styled"):
		btn.set_meta("_ui_styled", true)
		btn.focus_entered.connect(func():
			var t := btn.create_tween()
			t.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.08)
			GameData.play_ui())                     # tick de navigation
		btn.focus_exited.connect(func():
			var t := btn.create_tween()
			t.tween_property(btn, "scale", Vector2.ONE, 0.08))
		btn.mouse_entered.connect(func(): if mouse_active(): btn.grab_focus())
		btn.pivot_offset = btn.custom_minimum_size * 0.5
	# « Laboratoire » : gigotement + arc-en-ciel (effets interface absurdes).
	if Secret.jiggle():
		btn.pivot_offset = btn.custom_minimum_size * 0.5
		var jt := btn.create_tween().set_loops()
		jt.tween_property(btn, "rotation", 0.045, 0.12).set_trans(Tween.TRANS_SINE)
		jt.tween_property(btn, "rotation", -0.045, 0.12).set_trans(Tween.TRANS_SINE)
	if Secret.rainbow_ui():
		_rainbow_loop(btn)

## Boucle arc-en-ciel infinie sur le modulate d'un contrôle (titres/boutons du Laboratoire).
func _rainbow_loop(ctrl: Control) -> void:
	var t := ctrl.create_tween().set_loops()
	for h in [0.0, 0.16, 0.33, 0.5, 0.66, 0.83]:
		t.tween_property(ctrl, "modulate", Color.from_hsv(h, 0.55, 1.0), 0.35)

## Fabrique un bouton stylé prêt à l'emploi.
func make_button(text: String, w := 360, h := 50, font := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(GameData.fs(w), GameData.fs(h))
	b.add_theme_font_size_override("font_size", GameData.fs(font))
	style_button(b)
	return b

## Titre d'écran (grand, doré).
func title_label(text: String, size := 48) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", GameData.fs(size))
	l.add_theme_color_override("font_color", GOLD_L)
	if Secret.rainbow_ui():
		_rainbow_loop(l)
	return l

## En-tête de section (bleu, plus petit).
func header_label(text: String, size := 22) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", GameData.fs(size))
	l.add_theme_color_override("font_color", BLUE)
	return l

## Barre de séparation fine dorée.
func separator(width := 520) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(GameData.fs(width), GameData.fs(2))
	var line := ColorRect.new()
	line.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.35)
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(line)
	return c
