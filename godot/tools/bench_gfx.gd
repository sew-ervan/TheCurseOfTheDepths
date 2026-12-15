extends SceneTree
static func _to_srgb(im: Image) -> void:
	for y in im.get_height():
		for x in im.get_width():
			im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())

## BANC DE MESURE des profils graphiques (fenêtre réelle, sans --headless ; synchro verticale coupée).
##   Godot --path . --resolution 1280x720 --script tools/bench_gfx.gd -- <og|next> <monde 0-6> <profil 0-3> [dossier de captures]
## Même salle, même graine, même durée : imprime temps CPU/GPU par image, appels de dessin, triangles, mémoire.
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.render_mode = 1 if a[0] == "next" else 0
	var q := int(a[2])
	if gd.has_method("apply_og_profile"):
		gd.apply_og_profile(q)
	gd.next_quality = q
	for kv in Array(a.slice(4)).filter(func(x): return "=" in x):              # réglages forcés pour isoler un effet : torch_shadows=0 shaders_enabled=false
		gd.set(kv.get_slice("=", 0), str_to_var(kv.get_slice("=", 1)))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = Vector2i(1280, 720)
	var m0 := OS.get_static_memory_usage()
	var t_load := Time.get_ticks_msec()
	seed(7)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	main._dev_cfg["world"] = int(a[1])
	main._dev_cfg["class"] = 0
	main._dev_launch(false, false)
	for i in 10:
		await process_frame
	var w = main._current
	for r in w._world:
		if int(r.type) == 0 and not r.get("cleared", false):
			w._load_room(Vector2i(r.gx, r.gy), gd.ROOM_SIZE * 0.5)
			break
	while Time.get_ticks_msec() - t_load < 4000:
		w._player._invincible_t = 1.0
		await process_frame
	if "-fog" in a: w._fog_layer.visible = false
	if "-post" in a: w._post_layer.visible = false
	if "-glow" in a: w._glow_env.environment.glow_enabled = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vps: Array = [get_root().get_viewport_rid()]
	for v in main.find_children("*", "SubViewport", true, false):
		vps.append(v.get_viewport_rid())
	for v in vps:
		RenderingServer.viewport_set_measure_render_time(v, true)
	var n := 0
	var gpu := 0.0
	var cpu := 0.0
	var times: Array = []
	var dc_sum := 0.0          # appels et triangles moyennés sur la mesure : la dernière image seule était trop bruitée
	var dc_max := 0
	var tri_sum := 0.0
	var tri_max := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < 4000000:
		w._player._invincible_t = 1.0
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		for v in vps:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(v)
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var tr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		dc_sum += dc
		dc_max = maxi(dc_max, dc)
		tri_sum += tr
		tri_max = maxi(tri_max, tr)
		n += 1
	times.sort()
	var sum := 0.0
	for x in times:
		sum += x
	var ri := func(k): return RenderingServer.get_rendering_info(k)
	print("BANC %s monde %s profil %d | image %.2f ms (1%% pires %.1f) | gpu %.2f | dessin %d (max %d) | tris %d k (max %d k) | video %.0f Mo (tex %.0f, buf %.0f) | ram +%.0f Mo" % [a[0], a[1], q,
		sum / n, times[int(n * 0.99)], gpu / n,
		int(dc_sum / n), dc_max, int(tri_sum / n / 1000.0), tri_max / 1000,
		ri.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, ri.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		ri.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, (OS.get_static_memory_usage() - m0) / 1048576.0])
	if a.size() > 3:
		var im := get_root().get_texture().get_image()
		if get_root().use_hdr_2d:          # HDR : l'image lue est linéaire, enregistrée telle quelle elle paraît noire
			im.convert(Image.FORMAT_RGBAF)
			_to_srgb(im)
		im.save_png("%s/gfx_%s_%s_%d.png" % [a[3], a[0], a[1], q])
	quit()
