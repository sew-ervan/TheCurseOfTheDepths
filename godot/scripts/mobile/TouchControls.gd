extends CanvasLayer
## Commandes TACTILES (version mobile) — pensées pour le pouce, pas un clavier posé sur l'écran.
##  - Joystick FLOTTANT : il naît sous le pouce n'importe où dans la moitié gauche (pas de cible à
##    viser) ; force analogique transmise aux actions move_* (déplacement fin possible).
##  - Pad d'ATTAQUE (grand, sous le pouce droit) : TAP = visée automatique sur l'ennemi le plus
##    proche ; GLISSER = viser dans la direction voulue (et maintenir = attaque continue).
##    Pad de TIR séparé, affiché seulement si le héros a une arme à distance.
##  - Boutons contextuels en arc autour du pad : esquive, objet actif (grisé en recharge), bombe
##    (compteur), interaction (mis en avant). Pause / carte / inventaire en haut, hors zone de jeu.
##  - Tailles calculées en MILLIMÈTRES réels depuis le DPI de l'écran (même confort sur 6" et 11").
##  - Gaucher (miroir), taille, opacité et position de chaque commande personnalisables (éditeur
##    intégré), sauvegardés dans settings.cfg (section [touch]).
## N'injecte que des actions EXISTANTES (InputEventAction) : aucune règle de jeu n'est dupliquée.
## Attaque/tir passent par GameData.touch_* (voir Player : filtre du clic souris émulé par Android).

signal editor_closed

const DEFAULTS := {
	"stick": Vector2(0.15, 0.72),
	"attack": Vector2(0.87, 0.75),
	"shoot": Vector2(0.73, 0.64),
	"dash": Vector2(0.72, 0.86),
	"item": Vector2(0.82, 0.50),
	"bomb": Vector2(0.94, 0.52),
	"weapon": Vector2(0.94, 0.34),
	"block": Vector2(0.62, 0.70),
	"interact": Vector2(0.58, 0.86),
	"pause": Vector2(0.96, 0.08),
	"map": Vector2(0.89, 0.08),
	"inv": Vector2(0.82, 0.08),
}
# Diamètre de chaque commande en millimètres physiques (≥ 9 mm = cible tactile confortable).
const SIZE_MM := {
	"stick": 24.0, "attack": 17.0, "shoot": 12.5, "dash": 11.0, "item": 11.0, "bomb": 10.0, "weapon": 10.0, "block": 12.0,
	"interact": 11.0, "pause": 8.5, "map": 8.5, "inv": 8.5,
}
const ACTION := {"dash": "dash", "item": "active_item", "bomb": "bomb", "weapon": "weapon_next", "block": "block", "interact": "interact",
	"pause": "pause", "map": "map", "inv": "inventory"}
const STICK_ZONE_X := 0.45      # moitié gauche (hors bandeau du haut) = zone du joystick flottant
const STICK_DEAD := 0.18

var main: Node = null           # Main (pour savoir si l'on est en jeu)
var editing := false

var _canvas: Control
var _touch_owner := {}          # index du doigt -> id de commande
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _stick_active := false
var _pad_origin := Vector2.ZERO
var _pad_id := ""
var _pressed := {}              # id -> true (boutons maintenus, pour le rendu)
var _drag_id := ""              # éditeur : commande en cours de déplacement
var _edit_bar: HBoxContainer = null

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	visible = false

# ------------------------------------------------------------------ état
func _in_gameplay() -> bool:
	if main == null or not is_instance_valid(main):
		return false
	var st := int(main.get("_state"))
	if st != 2 and st != 3:                 # HUB ou JEU (le hub se parcourt aussi au doigt)
		return false
	if get_tree().paused:
		return false
	var ui = main.get("_ui")
	return ui == null or not is_instance_valid(ui)

func _process(_delta: float) -> void:
	var show_it: bool = editing or (GameData.touch_controls_enabled() and _in_gameplay())
	if show_it != visible:
		visible = show_it
		if not show_it:
			_release_all()
	GameData.touch_live = visible and not editing
	if visible:
		_canvas.queue_redraw()

# ------------------------------------------------------------------ géométrie
## Pixels logiques par millimètre physique (le canvas est étiré : on convertit via le DPI réel).
func _px_per_mm() -> float:
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = 160.0
	var phys_h := float(DisplayServer.screen_get_size().y)
	var logical_h := _canvas.size.y if _canvas.size.y > 0.0 else 720.0
	if phys_h <= 0.0:
		phys_h = logical_h
	var mm_on_screen := phys_h / dpi * 25.4
	# Bornes : écran géant (TV) ou DPI farfelu -> tailles toujours raisonnables à l'écran.
	return clampf(logical_h / maxf(mm_on_screen, 1.0), 2.2, 9.0)

func _radius(id: String) -> float:
	return SIZE_MM[id] * 0.5 * _px_per_mm() * GameData.touch_scale

func _pos(id: String) -> Vector2:
	var n: Vector2 = GameData.touch_layout.get(id, DEFAULTS[id])
	if GameData.touch_left_handed and not GameData.touch_layout.has(id):
		n.x = 1.0 - n.x
	var s := _safe_rect()
	return s.position + Vector2(n.x * s.size.x, n.y * s.size.y)

## Zone SÛRE de l'écran (hors encoche / coins arrondis / barre gestuelle), en coordonnées du canvas.
## Les positions normalisées des commandes s'y rapportent -> aucun bouton sous une encoche.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, _canvas.size)
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return full
	var k := _canvas.size / win
	var r := Rect2(safe.position * k, safe.size * k).intersection(full)
	# Zone sûre aberrante (API non fiable sur certains appareils) -> écran entier.
	if r.size.x < full.size.x * 0.6 or r.size.y < full.size.y * 0.6:
		return full
	return r

func _player() -> Node:
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_multiplayer_authority():
			return p
	return null

func _shown(id: String) -> bool:
	if editing:
		return true
	var p := _player()
	match id:
		"shoot":
			return p != null and bool(p.get("has_ranged"))
		"block":
			return p != null and int(p.get("shield_id")) != 0
		"item":
			return p != null and int(p.get("active_item")) != 0
		"bomb":
			return p != null and int(p.get("bombs")) > 0
		"weapon":
			return p != null and not (p.get("weapons") as Array).is_empty()
		"map":
			return main != null and int(main.get("_state")) == 3
	return true

func _hit(pos: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id in DEFAULTS:
		if id == "stick" or not _shown(id):
			continue
		var d := pos.distance_to(_pos(id))
		# Zone de toucher un peu plus large que le dessin (pouce imprécis).
		if d <= _radius(id) * 1.25 and d < best_d:
			best_d = d
			best = id
	return best

func _in_stick_zone(pos: Vector2) -> bool:
	var s := _safe_rect()
	var x := (pos.x - s.position.x) / maxf(s.size.x, 1.0)
	var y := (pos.y - s.position.y) / maxf(s.size.y, 1.0)
	var in_x := (x > 1.0 - STICK_ZONE_X) if GameData.touch_left_handed else (x < STICK_ZONE_X)
	return in_x and y > 0.18

# ------------------------------------------------------------------ entrées
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if editing:
			_edit_touch(event)
		elif event.pressed:
			_on_down(event.index, event.position)
		else:
			_on_up(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if editing:
			if _drag_id != "":
				var s := _safe_rect()
				var n := Vector2(clampf((event.position.x - s.position.x) / s.size.x, 0.03, 0.97),
					clampf((event.position.y - s.position.y) / s.size.y, 0.04, 0.96))
				GameData.touch_layout[_drag_id] = n
		else:
			_on_move(event.index, event.position)
		get_viewport().set_input_as_handled()

func _on_down(idx: int, pos: Vector2) -> void:
	var id := _hit(pos)
	if id == "" and _in_stick_zone(pos) and not _stick_active:
		_touch_owner[idx] = "stick"
		_stick_active = true
		_stick_origin = pos
		_stick_vec = Vector2.ZERO
		return
	if id == "":
		return
	_touch_owner[idx] = id
	_buzz()
	if id == "attack" or id == "shoot":
		_pad_id = id
		_pad_origin = _pos(id)
		GameData.touch_aim = Vector2.ZERO          # tap = visée auto
		GameData.touch_aim_active = true
		if id == "attack":
			GameData.touch_attack = true
		else:
			GameData.touch_shoot = true
	else:
		_pressed[id] = true
		_send(ACTION[id], true)

func _on_move(idx: int, pos: Vector2) -> void:
	var id: String = _touch_owner.get(idx, "")
	if id == "stick":
		var max_r := _radius("stick")
		var d := pos - _stick_origin
		if d.length() > max_r:
			# Le joystick SUIT le pouce au-delà du bord (pas de « décrochage » en pleine fuite).
			_stick_origin = pos - d.normalized() * max_r
			d = d.normalized() * max_r
		_stick_vec = d / max_r
		_apply_stick()
	elif id == _pad_id and id != "":
		var d := pos - _pad_origin
		GameData.touch_aim = (d / _radius(id)) if d.length() > _radius(id) * 0.25 else Vector2.ZERO

func _on_up(idx: int) -> void:
	var id: String = _touch_owner.get(idx, "")
	_touch_owner.erase(idx)
	if id == "stick":
		_stick_active = false
		_stick_vec = Vector2.ZERO
		_apply_stick()
	elif id == _pad_id and id != "":
		_pad_id = ""
		GameData.touch_aim_active = false
		GameData.touch_aim = Vector2.ZERO
		GameData.touch_attack = false
		GameData.touch_shoot = false
	elif id != "":
		_pressed.erase(id)
		_send(ACTION[id], false)

func _apply_stick() -> void:
	var v := _stick_vec if _stick_vec.length() > STICK_DEAD else Vector2.ZERO
	_send_axis("move_right", maxf(v.x, 0.0))
	_send_axis("move_left", maxf(-v.x, 0.0))
	_send_axis("move_down", maxf(v.y, 0.0))
	_send_axis("move_up", maxf(-v.y, 0.0))

func _send(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)

func _send_axis(action: String, strength: float) -> void:
	var pressed := strength > 0.0
	if not pressed and not Input.is_action_pressed(action):
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength
	Input.parse_input_event(ev)

func _release_all() -> void:
	for id in _pressed.keys():
		_send(ACTION[id], false)
	_pressed.clear()
	_touch_owner.clear()
	_stick_active = false
	_stick_vec = Vector2.ZERO
	_apply_stick()
	_pad_id = ""
	GameData.touch_aim_active = false
	GameData.touch_attack = false
	GameData.touch_shoot = false

func _buzz() -> void:
	if GameData.rumble_enabled and GameData.is_mobile():
		Input.vibrate_handheld(12)

# ------------------------------------------------------------------ rendu
func _draw_controls() -> void:
	var a := GameData.touch_opacity
	var ink := Color(0.95, 0.92, 0.85, a)
	var fill := Color(0.08, 0.06, 0.1, a * 0.55)
	# Joystick : repos discret à sa place, ou sous le pouce quand actif.
	var so := _stick_origin if _stick_active else _pos("stick")
	var sr := _radius("stick")
	_canvas.draw_circle(so, sr, Color(fill.r, fill.g, fill.b, fill.a * (1.0 if _stick_active else 0.5)))
	_canvas.draw_arc(so, sr, 0.0, TAU, 48, Color(ink.r, ink.g, ink.b, ink.a * 0.7), 2.0)
	_canvas.draw_circle(so + _stick_vec * sr, sr * 0.42, Color(ink.r, ink.g, ink.b, ink.a * 0.8))
	for id in DEFAULTS:
		if id == "stick" or not _shown(id):
			continue
		_draw_button(id, ink, fill)
	if editing:
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(24, _canvas.size.y * 0.5),
			GameData.L("touch_edit_hint"), HORIZONTAL_ALIGNMENT_LEFT, -1, GameData.fs(18), ink)

func _draw_button(id: String, ink: Color, fill: Color) -> void:
	var c := _pos(id)
	var r := _radius(id)
	var held: bool = _pressed.has(id) or (_pad_id == id)
	var f := fill
	if held:
		f = Color(0.85, 0.75, 0.45, ink.a * 0.6)
	var p := _player()
	var ready := true
	if id == "item" and p != null and p.has_method("active_item_ready"):
		ready = p.active_item_ready()
	if id == "dash" and p != null and p.has_method("can_ever_dash"):
		ready = p.can_ever_dash()
	var ic := ink if ready else Color(ink.r, ink.g, ink.b, ink.a * 0.35)
	_canvas.draw_circle(c, r, f)
	_canvas.draw_arc(c, r, 0.0, TAU, 40, ic, 3.0 if id == "attack" or id == "interact" else 2.0)
	_draw_icon(id, c, r * 0.5, ic)
	if id == "attack" and _pad_id == "attack" and GameData.touch_aim.length() > 0.2:
		_canvas.draw_line(c, c + GameData.touch_aim.normalized() * r * 1.15, ic, 3.0)
	if id == "shoot" and _pad_id == "shoot" and GameData.touch_aim.length() > 0.2:
		_canvas.draw_line(c, c + GameData.touch_aim.normalized() * r * 1.15, ic, 3.0)
	if id == "bomb" and p != null:
		_canvas.draw_string(ThemeDB.fallback_font, c + Vector2(r * 0.45, r * 0.95), str(p.get("bombs")),
			HORIZONTAL_ALIGNMENT_LEFT, -1, GameData.fs(16), ic)
	if id == "item" and p != null and not ready and p.has_method("active_item_cooldown"):
		_canvas.draw_string(ThemeDB.fallback_font, c + Vector2(-r * 0.3, r * 0.3), str(p.active_item_cooldown()),
			HORIZONTAL_ALIGNMENT_LEFT, -1, GameData.fs(18), ink)

## Icônes vectorielles dessinées (aucun asset externe).
func _draw_icon(id: String, c: Vector2, s: float, col: Color) -> void:
	match id:
		"attack":       # lame
			_canvas.draw_line(c + Vector2(-s, s), c + Vector2(s * 0.8, -s * 0.8), col, 4.0)
			_canvas.draw_line(c + Vector2(-s * 0.55, s * 0.15), c + Vector2(-s * 0.15, s * 0.55), col, 4.0)
		"shoot":        # flèche
			_canvas.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, 3.0)
			_canvas.draw_line(c + Vector2(s, 0), c + Vector2(s * 0.45, -s * 0.45), col, 3.0)
			_canvas.draw_line(c + Vector2(s, 0), c + Vector2(s * 0.45, s * 0.45), col, 3.0)
		"block":        # écu
			_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.75, -s * 0.8), c + Vector2(s * 0.75, -s * 0.8),
				c + Vector2(s * 0.7, s * 0.1), c + Vector2(0, s), c + Vector2(-s * 0.7, s * 0.1)]), col)
		"dash":         # double chevron
			for o in [-0.45, 0.25]:
				_canvas.draw_polyline(PackedVector2Array([c + Vector2(s * o, -s * 0.7),
					c + Vector2(s * (o + 0.55), 0), c + Vector2(s * o, s * 0.7)]), col, 3.0)
		"item":         # étoile à 4 branches
			_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.25, -s * 0.25),
				c + Vector2(s, 0), c + Vector2(s * 0.25, s * 0.25), c + Vector2(0, s), c + Vector2(-s * 0.25, s * 0.25),
				c + Vector2(-s, 0), c + Vector2(-s * 0.25, -s * 0.25)]), col)
		"bomb":         # bombe + mèche
			_canvas.draw_circle(c + Vector2(-s * 0.1, s * 0.15), s * 0.6, col)
			_canvas.draw_line(c + Vector2(s * 0.3, -s * 0.3), c + Vector2(s * 0.7, -s * 0.75), col, 2.5)
		"weapon":       # deux lames croisées
			for k in [-1.0, 1.0]:
				_canvas.draw_line(c + Vector2(-s * k, s), c + Vector2(s * 0.8 * k, -s * 0.9), col, 3.0)
				_canvas.draw_line(c + Vector2(-s * 0.85 * k, s * 0.35), c + Vector2(-s * 0.3 * k, s * 0.8), col, 3.0)
		"interact":     # main ouverte stylisée : cercle + point
			_canvas.draw_arc(c, s * 0.7, 0.0, TAU, 24, col, 3.0)
			_canvas.draw_circle(c, s * 0.25, col)
		"pause":
			_canvas.draw_rect(Rect2(c + Vector2(-s * 0.55, -s * 0.6), Vector2(s * 0.35, s * 1.2)), col)
			_canvas.draw_rect(Rect2(c + Vector2(s * 0.2, -s * 0.6), Vector2(s * 0.35, s * 1.2)), col)
		"map":          # carte pliée
			_canvas.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.5), c + Vector2(-s * 0.25, -s * 0.7),
				c + Vector2(s * 0.25, -s * 0.5), c + Vector2(s * 0.8, -s * 0.7), c + Vector2(s * 0.8, s * 0.6),
				c + Vector2(s * 0.25, s * 0.8), c + Vector2(-s * 0.25, s * 0.6), c + Vector2(-s * 0.8, s * 0.8),
				c + Vector2(-s * 0.8, -s * 0.5)]), col, 2.0)
		"inv":          # sac
			_canvas.draw_rect(Rect2(c + Vector2(-s * 0.6, -s * 0.3), Vector2(s * 1.2, s * 1.0)), col, false, 2.5)
			_canvas.draw_arc(c + Vector2(0, -s * 0.3), s * 0.35, PI, TAU, 12, col, 2.5)

# ------------------------------------------------------------------ éditeur de disposition
## Ouvre l'éditeur plein écran (depuis Réglages). Glisser une commande la déplace.
func open_editor() -> void:
	editing = true
	visible = true
	_release_all()
	if _edit_bar == null:
		_edit_bar = HBoxContainer.new()
		_edit_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_edit_bar.add_theme_constant_override("separation", 10)
		_edit_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_edit_bar.position = Vector2(0, 14)
		add_child(_edit_bar)
		var mk := func(txt: String, cb: Callable):
			var b: Button = UI.make_button(txt, 150, 52, 18)
			b.pressed.connect(cb)
			_edit_bar.add_child(b)
		mk.call(GameData.L("touch_smaller"), func(): GameData.touch_scale = clampf(GameData.touch_scale - 0.1, 0.75, 1.5))
		mk.call(GameData.L("touch_bigger"), func(): GameData.touch_scale = clampf(GameData.touch_scale + 0.1, 0.75, 1.5))
		mk.call(GameData.L("touch_fainter"), func(): GameData.touch_opacity = clampf(GameData.touch_opacity - 0.1, 0.2, 0.9))
		mk.call(GameData.L("touch_stronger"), func(): GameData.touch_opacity = clampf(GameData.touch_opacity + 0.1, 0.2, 0.9))
		mk.call(GameData.L("touch_reset"), func(): GameData.touch_layout = {}; GameData.touch_scale = 1.0; GameData.touch_opacity = 0.55)
		mk.call(GameData.L("touch_done"), close_editor)
	_edit_bar.visible = true
	await get_tree().process_frame
	if is_instance_valid(_edit_bar):
		_edit_bar.position.x = (_canvas.size.x - _edit_bar.size.x) * 0.5

func close_editor() -> void:
	editing = false
	_drag_id = ""
	if _edit_bar:
		_edit_bar.visible = false
	GameData.save_settings()
	editor_closed.emit()

func _edit_touch(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		# La barre d'outils (vrais boutons) reçoit le clic émulé : ne pas voler ce toucher.
		if _edit_bar and _edit_bar.get_global_rect().has_point(ev.position):
			return
		_drag_id = _hit(ev.position)
		if _drag_id == "" and _pos("stick").distance_to(ev.position) < _radius("stick"):
			_drag_id = "stick"
	else:
		_drag_id = ""
