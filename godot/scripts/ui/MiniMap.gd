extends Control
## MINI-CARTE, commune au donjon solo et au « donjon partagé », en OG comme en NEXT.
## Montre la grille du donjon, les salles découvertes (couleur du type), les liaisons entre elles,
## les salles voisines à explorer, la position du héros et le décompte. PC : coin haut-droit.
## Tactile : toujours affichée, à la place et à la taille choisies dans l'éditeur de commandes ;
## la toucher ouvre la carte détaillée (TouchControls).

const C_BG := Color(0.05, 0.035, 0.045, 0.62)
const C_FRAME := Color(0.62, 0.49, 0.3, 0.75)
const C_UNSEEN := Color(0.2, 0.19, 0.24, 0.85)
const C_NEXT := Color(0.46, 0.43, 0.5, 0.95)
const PC_SIZE := Vector2(206, 122)

var rooms: Array = []
var here := Vector2i.ZERO
var color_of := Callable()           # Dictionary -> Color (règle de couleur du monde, inchangée)
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("minimap")
	_place()

func refresh(world_rooms: Array, grid: Vector2i, cols: Callable) -> void:
	rooms = world_rooms
	here = grid
	color_of = cols
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	_place()
	if visible:
		queue_redraw()                # pastille du héros qui respire, salles visitées en direct

func _place() -> void:
	var tc = get_tree().get_first_node_in_group("touch_controls")
	if tc != null and GameData.touch_controls_enabled():
		visible = not rooms.is_empty()
		var r: Rect2 = tc.control_rect("minimap")
		var layer := get_parent() as CanvasLayer       # couche ramenée dans la zone sûre : convertir
		var inv := layer.transform.affine_inverse() if layer else Transform2D.IDENTITY
		position = inv * r.position
		size = r.size * inv.get_scale()
	else:
		visible = GameData.show_minimap and not rooms.is_empty()
		size = PC_SIZE
		position = Vector2(get_viewport_rect().size.x - size.x - 16.0, 14.0)

static func bounds(list: Array) -> Rect2i:
	var a := Vector2i(999, 999)
	var b := Vector2i(-999, -999)
	for r in list:
		a = a.min(Vector2i(r.gx, r.gy))
		b = b.max(Vector2i(r.gx, r.gy))
	return Rect2i(a, b - a + Vector2i.ONE)

static func is_door(list: Array, a: Dictionary) -> bool:
	for r in list:
		if r.get("visited", false) and absi(r.gx - a.gx) + absi(r.gy - a.gy) == 1:
			return true
	return false

func _draw() -> void:
	if rooms.is_empty():
		return
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, C_BG)
	draw_rect(full, C_FRAME, false, 1.5)
	var foot := clampf(size.y * 0.17, 12.0, 24.0)
	paint(self, rooms, here, color_of, Rect2(Vector2(6, 5), size - Vector2(12, foot + 8)), _t)
	var seen := 0
	for r in rooms:
		seen += 1 if r.get("visited", false) else 0
	var fs := int(foot * 0.78)
	draw_string(get_theme_default_font(), Vector2(0, size.y - foot * 0.28), GameData.L("map_seen") % [seen, rooms.size()],
		HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0.88, 0.84, 0.76))

## Dessin commun à la mini-carte et à la carte détaillée.
static func paint(ci: CanvasItem, list: Array, at: Vector2i, cols: Callable, area: Rect2, t: float) -> void:
	var b := bounds(list)
	var step := minf(minf(area.size.x / b.size.x, area.size.y / b.size.y), 72.0)
	var cell := step * 0.8
	var org := area.position + (area.size - Vector2(b.size) * step) * 0.5 + Vector2.ONE * step * 0.5
	var seen := {}
	for r in list:
		if r.get("visited", false):
			seen[Vector2i(r.gx, r.gy)] = true
	for r in list:
		var g := Vector2i(r.gx, r.gy)
		var c: Vector2 = org + Vector2(g - b.position) * step
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:      # passages entre salles découvertes
			if seen.has(g) and seen.has(g + d):
				ci.draw_line(c, c + Vector2(d) * step, Color(0.6, 0.55, 0.5, 0.9), maxf(1.5, step * 0.16))
	for r in list:
		var g := Vector2i(r.gx, r.gy)
		var c: Vector2 = org + Vector2(g - b.position) * step
		var box := Rect2(c - Vector2.ONE * cell * 0.5, Vector2.ONE * cell)
		if g == at:
			ci.draw_rect(box, Color(0.95, 0.93, 0.88))
			ci.draw_circle(c, cell * (0.24 + 0.06 * sin(t * 4.0)), Color(0.85, 0.16, 0.14))
			ci.draw_rect(box.grow(maxf(1.0, cell * 0.12)), Color(1.0, 0.84, 0.4), false, maxf(1.0, cell * 0.1))
		elif seen.has(g):
			ci.draw_rect(box, cols.call(r))
			ci.draw_rect(box, Color(0, 0, 0, 0.45), false, 1.0)
		elif is_door(list, r):
			ci.draw_rect(box, C_UNSEEN)
			ci.draw_rect(box.grow(-0.5), C_NEXT, false, maxf(1.0, cell * 0.09))   # voisine : à explorer
		else:
			ci.draw_rect(box, Color(C_UNSEEN.r, C_UNSEEN.g, C_UNSEEN.b, 0.5))

## Carte DÉTAILLÉE : grille en grand, légende de couleurs, fermeture au doigt, au clavier ou à la manette.
static func open_detail(list: Array, at: Vector2i, cols: Callable, on_close: Callable) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color(0.04, 0.04, 0.08, 0.9)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	layer.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var title := Label.new()
	title.text = GameData.L("map_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", GameData.fs(30))
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	v.add_child(title)
	var board := Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.draw.connect(func(): paint(board, list, at, cols, Rect2(Vector2.ZERO, board.size), 0.0))
	board.resized.connect(board.queue_redraw)
	v.add_child(board)
	var legend := HFlowContainer.new()
	legend.alignment = FlowContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("h_separation", 18)
	v.add_child(legend)
	var T := WorldGenerator.RoomType
	var names: PackedStringArray = GameData.L("map_legend").split(" · ")
	var kinds := [-2, T.BOSS, T.SHOP, T.TREASURE, T.DEVIL_DEAL, T.CURSED]
	for i in mini(names.size(), kinds.size()):
		var row := HBoxContainer.new()
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = Color(0.95, 0.93, 0.88) if i == 0 else cols.call({"gx": -99, "gy": -99, "visited": true, "type": kinds[i]})
		row.add_child(dot)
		var l := Label.new()
		l.text = names[i]
		l.add_theme_font_size_override("font_size", GameData.fs(15))
		row.add_child(l)
		legend.add_child(row)
	var close: Button = UI.make_button(GameData.L("close"), 300, 46, 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(on_close)
	var sc := Shortcut.new()
	var evs: Array = []
	for act in ["map", "pause", "ui_cancel"]:
		var e := InputEventAction.new()
		e.action = act
		evs.append(e)
	sc.events = evs
	close.shortcut = sc
	close.shortcut_in_tooltip = false
	v.add_child(close)
	layer.set_meta("close_button", close)
	return layer
