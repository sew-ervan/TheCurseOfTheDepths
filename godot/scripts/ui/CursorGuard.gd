extends Node
## Souris selon le contexte : en jeu, curseur invisible et retenu dans la fenêtre (sa position
## oriente les coups, cf. Player.mouse_world) ; visible et libre dès qu'une interface est ouverte, en pause, au menu ou fenêtre inactive.
## Une interface posée sur une partie NON figée (coop) s'annonce par le groupe « needs_cursor ».
var main: Node
var _focused := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func in_combat() -> bool:
	if main == null or not (int(main.get("_state")) in [2, 3]) or get_tree().paused:
		return false
	var ui = main.get("_ui")
	if ui != null and is_instance_valid(ui):
		return false
	for n in get_tree().get_nodes_in_group("needs_cursor"):
		if not n.is_queued_for_deletion() and (not "visible" in n or n.visible):
			return false
	return true

func _process(_d: float) -> void:
	if GameData.is_mobile() or GameData.touch_live:
		return
	var want := Input.MOUSE_MODE_CONFINED_HIDDEN if _focused and in_combat() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true

func _exit_tree() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
