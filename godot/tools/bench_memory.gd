extends SceneTree
## BANC MÉMOIRE d'une descente complète (fenêtre hors écran, moteur d'Android) : mémoire après chaque monde,
## pic, objets et nœuds orphelins. Une valeur qui monte de monde en monde = fuite ou cache sans limite.
##   Godot --position -8000,-8000 --rendering-method mobile --path . --script tools/bench_memory.gd -- <og|next> <profil> [larg haut] [tours]
var ri := func(k): return RenderingServer.get_rendering_info(k) / 1048576.0
var peak := 0.0
func line(n: String) -> void:
	print("MEM %-12s ram %5.0f | video %5.0f (tex %4.0f buf %4.0f) pic %5.0f | objets %d noeuds %d orphelins %d ressources %d" % [n, OS.get_static_memory_usage() / 1048576.0,
		ri.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), ri.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), ri.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED), peak,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
func run(n: int) -> void:
	for i in n:
		await process_frame
		peak = maxf(peak, ri.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.render_mode = 1 if a[0] == "next" else 0
	gd.apply_og_profile(int(a[1]))
	gd.next_quality = int(a[1])
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = Vector2i(int(a[2]), int(a[3])) if a.size() > 3 else Vector2i(2400, 1080)
	print("moteur ", RenderingServer.get_current_rendering_method(), " fenêtre ", get_root().size)
	line("demarrage")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await run(30)
	line("menu")
	for lap in (int(a[4]) if a.size() > 4 else 1):
		for w in 7:
			main._dev_cfg["world"] = w
			main._dev_cfg["class"] = w % 6
			main._dev_launch(false, false)
			await run(8)
			var wo = main._current
			for r in wo._world:
				wo._player._invincible_t = 5.0
				wo._load_room(Vector2i(r.gx, r.gy), gd.ROOM_SIZE * 0.5)
				await run(14)
			line("t%d monde %d" % [lap + 1, w + 1])
	if a.size() > 5:
		for v in get_root().find_children("*", "SubViewport", true, false):
			print("  sous-vue ", v.size, " échelle ", v.scaling_3d_scale)
		var tx := RenderingServer.get_rendering_info(0)
		var list: Array = RenderingServer.call("texture_debug_usage") if RenderingServer.has_method("texture_debug_usage") else []
		print(list.size(), tx)
	quit()
