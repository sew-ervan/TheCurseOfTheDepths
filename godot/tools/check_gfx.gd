extends SceneTree
## Profils graphiques : valeurs réellement appliquées (OG et NEXT), bascule en pleine partie,
## « Personnalisé », combinaisons interdites, migration des anciens réglages, conseils par matériel.
var fails := 0
func ok(c: bool, n: String) -> void:
	print(("  OK  " if c else "  KO  ") + n)
	if not c:
		fails += 1
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var G = gd.Gfx
	gd.dev_run = true
	gd.render_mode = 1
	for i in 4:
		gd.apply_og_profile(i)
		ok(gd.og_profile() == i, "profil OG %d reconnu" % i)
		ok(not gd.shaders_enabled or gd.dynamic_lights, "OG %d : bloom jamais sans torche" % i)
	gd.particle_level = 1
	ok(gd.og_profile() == -1, "réglage fin modifié -> Personnalisé")
	gd.set_dynamic_lights(false)
	ok(not gd.shaders_enabled and gd.torch_shadows == 0, "torche coupée -> bloom et ombres coupés")
	gd.set_shaders(true)
	ok(gd.dynamic_lights, "bloom remis -> torche remise")
	gd.high_particles = false
	ok(gd.particle_level == 0 and not gd.high_particles, "ancien réglage particules compatible")
	# Coût croissant d'un profil au suivant.
	for i in 3:
		var a: Dictionary = G.NEXT[i]; var b: Dictionary = G.NEXT[i + 1]
		ok(a.scale < b.scale and a.sun_shadow < b.sun_shadow and a.particles < b.particles and a.far < b.far and a.tex < b.tex and a.decor < b.decor, "NEXT %d < %d partout" % [i, i + 1])
	# Conseils : jamais au-dessus de Moyen sur mobile.
	var m: Dictionary = G.recommend(true)
	ok(int(m.next) <= 1 and int(m.og) <= 1, "mobile : Moyen au plus")
	ok(int(G.from_gpu(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "NVIDIA GeForce RTX 4070").next) == 3, "RTX 4070 -> Ultra")
	ok(int(G.from_gpu(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "NVIDIA GeForce GTX 1650").next) == 2, "GTX 1650 -> Élevé")
	ok(int(G.from_gpu(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Intel UHD 620").next) == 1, "puce intégrée -> Moyen")
	ok(not G.from_gpu(RenderingDevice.DEVICE_TYPE_CPU, "llvmpipe").next_ok, "sans GPU : NEXT déconseillé")
	# Bascule en pleine salle 3D.
	gd.next_quality = 0
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	main._dev_launch(false, false)
	for i in 20:
		await process_frame
	var stage = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"):
			stage = c
	var hero = main._current._player
	for q in [0, 1, 2, 3, 0]:
		gd.next_quality = q
		for i in 6:
			await process_frame
		var d: Dictionary = G.NEXT[q]
		ok(stage._active and is_instance_valid(stage._vp) and stage._vp.msaa_3d == d.msaa and is_equal_approx(stage._vp.scaling_3d_scale, d.scale) and is_equal_approx(stage._cam.far, d.far), "bascule en jeu -> profil %d appliqué" % q)
		ok((stage._lantern != null) == d.lantern, "profil %d : lanterne" % q)
		ok(is_instance_valid(hero) and main._current._player == hero, "partie intacte")
	var lines: int = gd.gfx_details(true).length()
	ok(lines > 20 and gd.perf_line() != "", "résumé et mesures affichables")
	main._show_settings()
	await process_frame
	ok(main._ui != null, "écran des réglages construit")
	# Images d'un monde : libérées au changement de monde (sinon plus de 200 Mo en fin de descente).
	for w in 7:
		gd.release_world_art(w)
		gd.floor_tile(w); gd.wall_tile(w); gd.gate_bars_texture(true, w)
		gd.boss_texture(w)
		if gd.boss_anim_frames(w) == null:
			gd.boss_baked_frames(w)
		var mine: Array = gd._tex_cache.keys().filter(func(k): return str(k).begins_with("floor") or str(k).begins_with("gatebars"))
		ok(gd._boss_frames_cache.size() == 1 and mine.size() == 2, "monde %d : seules ses images restent %s" % [w + 1, str(mine)])
	gd.release_world_art(-1)
	ok(gd._boss_frames_cache.is_empty(), "menu : images de boss libérées")
	print("FAILS: %d" % fails)
	quit()
