extends RefCounted
## PB7 — Éléments du mode coop « Énigmes (salles croisées) », dessinés (aucun rectangle de
## couleur provisoire) et LISIBLES : chaque levier et la herse qu'il ouvre partagent une COULEUR
## de rune et le NOM du joueur concerné (« → Léa » sur le levier, « ← Tom » sur la herse).
## Rendu purement local (la logique reste dans CoopWorld, hôte-autoritaire) ; les positions
## et tailles exposées (`position`, `size`) restent celles que lit le pont 3D NEXT.

## Couleurs de paires levier ↔ herse (distinctes, lisibles sur sol sombre et pour la plupart
## des daltonismes : on varie aussi la LUMINOSITÉ et la forme du symbole).
const PAIR := [Color(0.38, 0.62, 1.0), Color(1.0, 0.72, 0.25), Color(0.78, 0.48, 1.0),
	Color(0.3, 0.9, 0.75), Color(1.0, 0.42, 0.45), Color(0.62, 0.95, 0.35)]

static func pair_color(room: int, k: int) -> Color:
	return PAIR[posmod(room * 2 + k, PAIR.size())]

## Base commune : outils de dessin (rune de paire, étiquette de nom).
class _Base extends Node2D:
	func _font() -> Font:
		return ThemeDB.fallback_font

	func _rune(c: Vector2, r: float, col: Color, shape: int) -> void:
		# symbole de la paire : losange / cercle / triangle (forme ≠ couleur seule)
		match shape % 3:
			0:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
			1:
				draw_circle(c, r * 0.85, col)
			_:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.95, r * 0.7), c + Vector2(-r * 0.95, r * 0.7)]), col)

	func _tag(pos: Vector2, text: String, col: Color) -> void:
		if text == "":
			return
		var f := _font()
		var fs := 18
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := Rect2(pos - Vector2(w * 0.5 + 8, 13), Vector2(w + 16, 24))
		draw_rect(r, Color(0.05, 0.04, 0.06, 0.78))
		draw_rect(r, Color(col.r, col.g, col.b, 0.85), false, 1.5)
		draw_string_outline(f, Vector2(r.position.x + 8, pos.y + 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(r.position.x + 8, pos.y + 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.96, 0.92, 0.84))


# ------------------------------------------------------------------ levier
class Lever extends _Base:
	var color := Color.WHITE
	var shape := 0
	var label := ""          # « → Nom » : à qui ce levier ouvre la herse
	var pulled := false:
		set(v):
			if v and not pulled:
				_flash = 1.0
			pulled = v
	var _arm := -0.6         # angle courant (anime vers ±0,6)
	var _t := 0.0
	var _flash := 0.0

	func _ready() -> void:
		z_index = -5

	func _process(delta: float) -> void:
		_t += delta
		_arm = move_toward(_arm, 0.6 if pulled else -0.6, delta * 5.0)
		_flash = maxf(0.0, _flash - delta * 1.6)
		queue_redraw()

	func _draw() -> void:
		var stone := Color(0.32, 0.3, 0.34)
		# ombre + socle de pierre
		draw_circle(Vector2(0, 22), 30, Color(0, 0, 0, 0.3))
		draw_rect(Rect2(-30, 4, 60, 26), stone.darkened(0.25))
		draw_rect(Rect2(-26, 0, 52, 22), stone)
		draw_rect(Rect2(-26, 0, 52, 22), stone.lightened(0.25), false, 2.0)
		draw_rect(Rect2(-5, 6, 10, 10), Color(0.08, 0.07, 0.08))           # fente
		# bras (bois + pommeau de fer), pivot au centre du socle
		var piv := Vector2(0, 10)
		var tip := piv + Vector2(sin(_arm), -cos(_arm)) * 52.0
		draw_line(piv, tip, Color(0.18, 0.11, 0.06), 9.0)
		draw_line(piv, tip, Color(0.5, 0.33, 0.18), 5.0)
		draw_circle(tip, 8.0, Color(0.55, 0.56, 0.6))
		draw_circle(tip + Vector2(-2, -2), 3.0, Color(0.85, 0.86, 0.9))
		# gemme-rune de la paire : pulse tant que non tiré (« utilise-moi »), pleine une fois tiré
		var pulse := 0.55 + 0.45 * sin(_t * 4.0)
		var a := 1.0 if pulled else 0.45 + 0.55 * pulse
		var gc := Color(color.r, color.g, color.b, a)
		if not pulled:
			draw_circle(Vector2(0, -2), 26 + 6 * pulse, Color(color.r, color.g, color.b, 0.12 * pulse))
		draw_circle(Vector2(0, 30), 9, Color(0.06, 0.05, 0.06))
		_rune(Vector2(0, 30), 7.0, gc, shape)
		if _flash > 0.0:
			draw_arc(Vector2(0, 14), 30 + 40 * (1.0 - _flash), 0, TAU, 32, Color(color.r, color.g, color.b, _flash), 3.0)
		_tag(Vector2(0, -62), label, color)

# ------------------------------------------------------------------ herse
class Portcullis extends _Base:
	var size := Vector2(30, 600)   # (position = coin haut-gauche ; lu par le pont NEXT)
	var color := Color.WHITE
	var shape := 0
	var label := ""          # « ← Nom » : qui doit tirer le levier
	var open := false
	var _lift := 0.0         # 0 = fermée, 1 = relevée
	var _t := 0.0

	func _ready() -> void:
		z_index = -4

	func _process(delta: float) -> void:
		_t += delta
		_lift = move_toward(_lift, 1.0 if open else 0.0, delta * 1.4)
		visible = _lift < 0.999
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y * (1.0 - _lift)          # se relève vers le haut (dans le linteau)
		var iron := Color(0.36, 0.37, 0.42)
		# rainures (restent visibles) — montants de pierre haut/bas
		draw_rect(Rect2(-6, -10, w + 12, 14), Color(0.22, 0.2, 0.24))
		draw_rect(Rect2(-6, size.y - 4, w + 12, 14), Color(0.22, 0.2, 0.24))
		if h <= 2.0:
			return
		draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.02, 0.03, 0.35))
		# barreaux verticaux + traverses
		for x in [w * 0.2, w * 0.5, w * 0.8]:
			draw_line(Vector2(x, 0), Vector2(x, h), Color(0.12, 0.12, 0.14), 7.0)
			draw_line(Vector2(x, 0), Vector2(x, h), iron, 4.0)
		var y := 30.0
		while y < h - 8.0:
			draw_rect(Rect2(-3, y - 4, w + 6, 8), Color(0.12, 0.12, 0.14))
			draw_rect(Rect2(-2, y - 3, w + 4, 5), iron.lightened(0.1))
			y += 70.0
		# pointes en bas de la herse
		for x in [w * 0.2, w * 0.5, w * 0.8]:
			draw_colored_polygon(PackedVector2Array([Vector2(x - 4, h - 6), Vector2(x + 4, h - 6), Vector2(x, h + 8)]), iron.lightened(0.2))
		# blason de la paire (centre de la partie visible) + nom du joueur qui détient le levier
		var cy := minf(size.y * 0.5, h - 30.0)
		if cy > 20.0:
			var pulse := 0.7 + 0.3 * sin(_t * 3.0)
			draw_circle(Vector2(w * 0.5, cy), 17, Color(0.05, 0.04, 0.06))
			draw_arc(Vector2(w * 0.5, cy), 17, 0, TAU, 24, Color(color.r, color.g, color.b, 0.9), 2.0)
			_rune(Vector2(w * 0.5, cy), 11.0, Color(color.r, color.g, color.b, pulse), shape)
			if _lift < 0.05:
				_tag(Vector2(w * 0.5, cy - 44), label, color)

# ------------------------------------------------------------------ autel-sceau (zone d'arrivée)
class Seal extends _Base:
	var size := Vector2(190, 240)
	var occupied := false
	var _t := 0.0
	var _glow := 0.0

	func _ready() -> void:
		z_index = -8

	func _process(delta: float) -> void:
		_t += delta
		_glow = move_toward(_glow, 1.0 if occupied else 0.0, delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var base := Color(0.35, 0.85, 0.5).lerp(Color(1.0, 0.85, 0.4), _glow)
		var pulse := 0.6 + 0.4 * sin(_t * 2.4)
		draw_circle(c, r + 10, Color(0, 0, 0, 0.35))
		draw_circle(c, r, Color(base.r, base.g, base.b, 0.08 + 0.12 * _glow))
		draw_arc(c, r, 0, TAU, 48, Color(base.r, base.g, base.b, 0.55 + 0.35 * pulse), 3.0)
		draw_arc(c, r * 0.72, 0, TAU, 40, Color(base.r, base.g, base.b, 0.4 + 0.3 * pulse), 2.0)
		# 8 runes en couronne, qui tournent lentement (plus vite quand quelqu'un s'y tient)
		for i in 8:
			var ang := _t * (0.25 + 0.9 * _glow) + TAU * float(i) / 8.0
			var p := c + Vector2(cos(ang), sin(ang)) * r * 0.86
			_rune(p, 5.0, Color(base.r, base.g, base.b, 0.8), i)
		# étoile centrale
		var pts := PackedVector2Array()
		for i in 10:
			var rr := r * (0.36 if i % 2 == 0 else 0.15)
			var ang2 := -PI / 2 + TAU * float(i) / 10.0 - _t * 0.3
			pts.append(c + Vector2(cos(ang2), sin(ang2)) * rr)
		draw_colored_polygon(pts, Color(base.r, base.g, base.b, 0.35 + 0.4 * _glow))
		if _glow > 0.01:
			draw_circle(c, r * (0.5 + 0.5 * _glow), Color(1.0, 0.9, 0.55, 0.1 * _glow))
