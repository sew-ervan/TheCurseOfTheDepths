extends Control
## HUD SPATIAL du NEXT Mode : tout ce qui se lit DANS la scène 3D (projeté par sa caméra), en
## complément du HUD d'écran (GameHud) :
##   - barres de vie au-dessus des monstres blessés et des élites, des alliés en coop (« à terre ») ;
##   - anneau au pied du héros : recharge du dash, pulsation rouge quand la vie est basse ;
##   - état du boss au-dessus de sa tête (invulnérable pendant une transition, vulnérable après) ;
##   - textes brefs du monde : garde parfaite, or ramassé, énigme (GameData.next_texts) ;
##   - flèches de bord d'écran vers le boss, les alliés et les sorties hors du cadre.
## Lecture seule : ne touche jamais la simulation. Vit dans la couche -1, SOUS le HUD et les menus.

const Bridge := preload("res://scripts/next/NextBridge.gd")

var stage: Node = null
var snap := {}
var _t := 0.0
var _chip := {}          # clé -> fraction de vie affichée (traînée des dégâts)
var _font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()

func feed(s: Dictionary, delta: float) -> void:
	snap = s
	_t += delta
	var alive := {}
	for e in s.entities:
		if e.kind == "proj":
			continue
		alive[e.key] = true
		var f: float = e.get("hp", 1.0)
		_chip[e.key] = maxf(f, move_toward(float(_chip.get(e.key, f)), f, delta * 0.6))
	for k in _chip.keys():
		if not alive.has(k):
			_chip.erase(k)
	queue_redraw()

func _draw() -> void:
	if stage == null or snap.is_empty():
		return
	var cam: Camera3D = stage._cam
	if cam == null or not is_instance_valid(cam):
		return
	for e in snap.entities:
		if e.kind == "proj":
			continue
		var a = stage._actors.get(e.key)
		if a == null or not is_instance_valid(a):
			continue
		var foot: Vector3 = a.position
		var head: Vector3 = foot + Vector3(0, float(a._height) * a.scale.y + 0.35, 0)
		match str(e.kind):
			"enemy":
				if cam.is_position_behind(head):
					continue
				if float(e.hp) < 0.999 or bool(e.get("elite", false)):
					_life(cam.unproject_position(head), e, bool(e.get("elite", false)), Color(0.85, 0.2, 0.18))
			"boss":
				_boss_state(cam, head, e)
				_pointer(cam, foot, Color(1.0, 0.35, 0.25), 13.0)
			"player":
				if bool(e.get("local", false)):
					_hero_ring(cam, foot, e)
				elif not stage._hub_mode:
					_life(cam.unproject_position(head), e, false, Color(0.35, 0.8, 0.45))
					if bool(e.get("downed", false)):
						_label(cam.unproject_position(head) - Vector2(0, 12), GameData.L("hud_downed"), Color(1.0, 0.4, 0.35), 15)
					_pointer(cam, foot, Color(0.45, 0.9, 0.55), 11.0)
	var r3 = stage._room3d
	if r3 != null and is_instance_valid(r3):
		for sg in r3._signs:
			if sg.visible:
				_pointer(cam, sg.get_meta("base"), Color(0.4, 1.0, 0.55, 0.55), 8.0)

	_texts(cam)

## Textes du monde : montent et s'effacent. Deux textes au même endroit s'empilent au lieu de se couvrir.
func _texts(cam: Camera3D) -> void:
	var now := Time.get_ticks_msec()
	var used: Array[Rect2] = []
	var list: Array = GameData.next_texts
	for i in range(list.size() - 1, -1, -1):
		var q: Dictionary = list[i]
		var f := float(now - int(q.t)) / float(GameData.NEXT_TEXT_MS)
		var at := Bridge.to_3d(q.pos, 1.7)
		if f >= 1.0 or cam.is_position_behind(at):
			continue
		var fs := int(clampi(int(q.size), 18, 34) * clampf(GameData.text_scale, 0.85, 1.4))
		var w := _font.get_string_size(q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := cam.unproject_position(at) - Vector2(0, 44.0 * (1.0 - pow(1.0 - f, 2.0)))
		var r := Rect2(p - Vector2(w * 0.5, fs), Vector2(w, fs * 1.15))
		for u in used:
			if r.intersects(u):
				r.position.y = u.position.y - r.size.y
		used.append(r)
		var a := clampf((1.0 - f) / 0.35, 0.0, 1.0)
		var base := r.position + Vector2(0, fs)
		draw_string_outline(_font, base, q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.85 * a))
		draw_string(_font, base, q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(q.color.r, q.color.g, q.color.b, a))

func _life(at: Vector2, e: Dictionary, elite: bool, col: Color) -> void:
	var w := 66.0 if elite else 46.0
	var h := 7.0 if elite else 5.0
	var r := Rect2(at - Vector2(w * 0.5, h), Vector2(w, h))
	draw_rect(r.grow(2.0), Color(0, 0, 0, 0.7))
	if elite:
		draw_rect(r.grow(2.5), Color(1.0, 0.78, 0.3), false, 1.5)
	draw_rect(Rect2(r.position, Vector2(w * float(_chip.get(e.key, 1.0)), h)), Color(1.0, 0.75, 0.55, 0.8))
	draw_rect(Rect2(r.position, Vector2(w * float(e.hp), h)), col)
	draw_rect(Rect2(r.position, Vector2(w * float(e.hp), h * 0.4)), Color(1, 1, 1, 0.22))

func _label(at: Vector2, txt: String, col: Color, fs: int) -> void:
	var p := at - Vector2(150, 0)
	draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 300, fs, 5, Color(0, 0, 0, 0.85))
	draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 300, fs, col)

func _boss_state(cam: Camera3D, head: Vector3, e: Dictionary) -> void:
	if cam.is_position_behind(head):
		return
	var en := int(GameData.language) == 1
	if bool(e.get("shift", false)):
		_label(cam.unproject_position(head), "INVULNERABLE" if en else "INVULNÉRABLE", Color(1.0, 0.85, 0.5), 16)
	elif bool(e.get("exposed", false)):
		_label(cam.unproject_position(head), "EXPOSED!" if en else "VULNÉRABLE !", Color(0.5, 0.85, 1.0, 0.7 + 0.3 * sin(_t * 12.0)), 20)

## Cercle au sol (projeté) : arc = dash disponible, rouge pulsé sous 25 % de vie.
func _hero_ring(cam: Camera3D, foot: Vector3, e: Dictionary) -> void:
	var low: bool = float(e.hp) < 0.25 and not bool(e.get("dead", false))
	var ready: float = float(e.get("dash", 1.0))
	var pts := PackedVector2Array()
	for i in 33:
		var an := TAU * i / 32.0
		var p := foot + Vector3(sin(an) * 0.62, 0.05, -cos(an) * 0.62)
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
	var base := Color(1.0, 0.25, 0.2, 0.45 + 0.4 * sin(_t * 8.0)) if low else Color(0.9, 0.9, 1.0, 0.16)
	draw_polyline(pts, base, 2.5, true)
	if bool(e.get("can_dash", false)):
		var n := int(32 * clampf(ready, 0.0, 1.0)) + 1
		if n > 1:
			draw_polyline(pts.slice(0, n), Color(0.45, 0.9, 1.0, 0.75 if ready >= 1.0 else 0.4), 3.0, true)

## Flèche au bord de l'écran quand le point est hors champ.
func _pointer(cam: Camera3D, at: Vector3, col: Color, r: float) -> void:
	var behind := cam.is_position_behind(at)
	var p := cam.unproject_position(at)
	var box := Rect2(Vector2.ZERO, size).grow(-26.0)
	if not behind and box.has_point(p):
		return
	var c := size * 0.5
	var d := (p - c).normalized()
	if behind:
		d = -d
	if d == Vector2.ZERO:
		return
	var m := box.size * 0.5
	var q := c + d * minf(m.x / maxf(absf(d.x), 0.001), m.y / maxf(absf(d.y), 0.001))
	var n := d.orthogonal()
	var tri := PackedVector2Array([q + d * r, q - d * r * 0.6 + n * r * 0.8, q - d * r * 0.6 - n * r * 0.8])
	draw_colored_polygon(tri, Color(col.r, col.g, col.b, col.a * (0.75 + 0.25 * sin(_t * 5.0))))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.7), 1.5)
