extends Node2D
## Camp de départ d'un monde (salle de départ) : feu, tapis, tentes, coffres de voyage. Dessiné
## (aucun asset) et sans collision. La salle de départ était entièrement NUE : au lancement elle
## ressemblait à une carte vide. Rendu NEXT : NextRoom._build_camp (mêmes positions).

const FIRE := Vector2(0, 0)
const TENTS := [Vector2(-300, -120), Vector2(300, -120)]
const PACKS := [Vector2(-170, 40), Vector2(190, 60), Vector2(120, -190)]
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	# tapis usé sous le feu
	draw_circle(FIRE, 128.0, Color(0.1, 0.07, 0.06, 0.55))
	draw_arc(FIRE, 124.0, 0, TAU, 48, Color(0.55, 0.4, 0.22, 0.7), 4.0)
	for i in 12:
		draw_circle(FIRE + Vector2.from_angle(TAU * i / 12.0) * 108.0, 4.0, Color(0.55, 0.4, 0.22, 0.6))
	# lueur du foyer
	for i in 4:
		var r := 150.0 - 32.0 * i + 6.0 * sin(_t * 7.0 + i)
		draw_circle(FIRE, r, Color(1.0, 0.5, 0.15, 0.05))
	for i in 9:
		var p := FIRE + Vector2.from_angle(TAU * i / 9.0) * 40.0
		draw_circle(p + Vector2(0, 3), 13.0, Color(0, 0, 0, 0.35))
		draw_circle(p, 12.0, Color(0.32, 0.31, 0.33))
		draw_circle(p + Vector2(-3, -4), 5.0, Color(0.45, 0.44, 0.46))
	for a in [0.35, -0.35, 1.4]:
		var d := Vector2.from_angle(a) * 32.0
		draw_line(FIRE - d, FIRE + d, Color(0.26, 0.15, 0.08), 11.0)
	for i in 5:
		var h := 46.0 + 16.0 * sin(_t * (8.0 + i) + i * 1.7) - absf(i - 2) * 12.0
		var x := (i - 2) * 10.0
		var pts := PackedVector2Array([FIRE + Vector2(x - 11, 6), FIRE + Vector2(x + 4 * sin(_t * 6.0 + i), -h), FIRE + Vector2(x + 11, 6)])
		draw_colored_polygon(pts, Color(1.0, 0.42 + 0.06 * i, 0.12, 0.85))
	draw_circle(FIRE + Vector2(0, -6), 13.0 + 2.0 * sin(_t * 11.0), Color(1.0, 0.9, 0.5, 0.9))
	for i in 6:   # étincelles
		var f := fposmod(_t * 0.6 + i * 0.17, 1.0)
		draw_circle(FIRE + Vector2(sin(i * 4.0 + _t * 2.0) * 22.0, -30.0 - f * 90.0), 2.2 * (1.0 - f), Color(1.0, 0.7, 0.3, 1.0 - f))
	for c in TENTS:
		var pos: Vector2 = c
		draw_colored_polygon(PackedVector2Array([pos + Vector2(-96, 62), pos + Vector2(0, -72), pos + Vector2(96, 62)]), Color(0.3, 0.2, 0.16))
		draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -72), pos + Vector2(96, 62), pos + Vector2(34, 62)]), Color(0.4, 0.27, 0.2))
		draw_colored_polygon(PackedVector2Array([pos + Vector2(-26, 62), pos + Vector2(0, -22), pos + Vector2(26, 62)]), Color(0.07, 0.05, 0.05))
		draw_polyline(PackedVector2Array([pos + Vector2(-96, 62), pos + Vector2(0, -72), pos + Vector2(96, 62)]), Color(0.6, 0.45, 0.28), 4.0)
	for c in PACKS:
		var pos: Vector2 = c
		draw_rect(Rect2(pos - Vector2(24, 18), Vector2(48, 36)), Color(0.34, 0.22, 0.12))
		draw_rect(Rect2(pos - Vector2(24, 18), Vector2(48, 9)), Color(0.44, 0.3, 0.16))
		draw_rect(Rect2(pos - Vector2(4, 12), Vector2(8, 10)), Color(0.85, 0.68, 0.3))
