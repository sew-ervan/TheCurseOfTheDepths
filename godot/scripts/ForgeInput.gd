extends Control
## Capteur d'entrées du menu forgeron, actif même pendant la pause (PROCESS_MODE_ALWAYS).
## Émet `cancel` (Échap / B) pour fermer et `cycle(dir)` (LB/RB, Q/E) pour changer de catégorie.
## N'intercepte pas la souris (MOUSE_FILTER_IGNORE) : les clics atteignent les boutons dessous.
signal cancel
signal cycle(dir)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		cancel.emit()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_LEFT_SHOULDER:
			cycle.emit(-1); get_viewport().set_input_as_handled()
		elif e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			cycle.emit(1); get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_Q:
			cycle.emit(-1); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_E:
			cycle.emit(1); get_viewport().set_input_as_handled()
