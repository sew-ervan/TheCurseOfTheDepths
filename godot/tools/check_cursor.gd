extends SceneTree
## Curseur et visée au clavier, dans le VRAI jeu (non headless).
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.selected_class = 0
	var m = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(m)
	await create_timer(1.0).timeout
	get_root().grab_focus()
	ck("menu : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	gd.start_new_run()
	m._start_dungeon()
	await create_timer(1.5).timeout
	var w = m._current
	ck("combat : curseur caché et confiné (focus %s)" % get_root().has_focus(), Input.mouse_mode == Input.MOUSE_MODE_CONFINED_HIDDEN)
	var p = w._player
	var hits := []
	for q in [["aim_up", Vector2.UP], ["aim_left", Vector2.LEFT], ["aim_down", Vector2.DOWN], ["aim_right", Vector2.RIGHT]]:
		for ev in InputMap.action_get_events(q[0]):
			if ev is InputEventKey:
				var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				p._attack_t = 0.0
				key(k, true)
				key(KEY_J, true)
				await create_timer(0.1).timeout
				hits.append(p._attack_dir.is_equal_approx(q[1]))
				key(k, false)
				key(KEY_J, false)
				await create_timer(0.15).timeout
				break
	ck("touches réelles : 4 directions %s" % str(hits), hits == [true, true, true, true])
	key(KEY_SHIFT, true)
	await create_timer(0.15).timeout
	ck("Maj : garde levée", p.blocking)
	key(KEY_SHIFT, false)
	w._toggle_inventory()
	await create_timer(0.3).timeout
	ck("inventaire : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	w._toggle_inventory()
	await create_timer(0.3).timeout
	ck("inventaire fermé : caché", Input.mouse_mode == Input.MOUSE_MODE_CONFINED_HIDDEN)
	key(KEY_ESCAPE, true)
	await create_timer(0.3).timeout
	key(KEY_ESCAPE, false)
	ck("pause : curseur visible", paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	paused = false
	m._show_menu()
	await create_timer(0.5).timeout
	ck("retour menu : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	print("FAILS: ", fails)
	quit()
