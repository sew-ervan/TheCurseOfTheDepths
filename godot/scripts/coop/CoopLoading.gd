extends CanvasLayer
## Écran d'attente du lancement coop : le monde n'est MONTRÉ qu'une fois prêt sur ce poste (tous les
## postes annoncés, héros local apparu). Avant : on voyait une carte vide pendant la poignée de main
## réseau. Délai dépassé -> fin propre de la session (retour menu), jamais une carte vide sans fin.

const TIMEOUT := 45.0
var world: Node = null
var _t := 0.0
var _done := false
var _label: Label
var _back: ColorRect

static func attach(w: Node) -> void:
	var l: CanvasLayer = load("res://scripts/coop/CoopLoading.gd").new()
	l.world = w
	w.add_child(l)

func _ready() -> void:
	layer = 40
	_back = ColorRect.new()
	_back.color = Color(0.03, 0.025, 0.04)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", GameData.fs(26))
	_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(_label)

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_label.text = GameData.L("coop_loading") + ".".repeat(int(_t * 2.0) % 4)
	if world != null and bool(world.get("_host_started")) and _local_hero():
		_done = true
		GameData.launch_step("Coop : monde prêt sur ce poste", "%.1f s" % _t)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_back, "modulate:a", 0.0, 0.35)
		tw.tween_callback(queue_free)
	elif _t > TIMEOUT:
		_done = true
		GameData.launch_step("ÉCHEC : monde coop non reçu -> retour menu", "%.0f s" % _t)
		if world != null and world.has_signal("session_ended"):
			world.emit_signal("session_ended")

func _local_hero() -> bool:
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			return true
	return false
