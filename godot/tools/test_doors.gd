extends SceneTree
## Test P3 — portes & passages : herse (barreaux de fer) et seuil lumineux, par biome.
## Vérifie dimensions/orientation, cache, transparence (forme et non bloc plein) et compilation Room.
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST portes & passages ===")
	var GameData = get_root().get_node("GameData")

	# Room.gd doit compiler (il consomme ces textures).
	_check("Room.gd compile", load("res://scripts/Room.gd") != null)

	# Herse verticale (nord/sud) : large et peu haute, barreaux présents, fond transparent.
	var gv: Texture2D = GameData.gate_bars_texture(true, 0)
	_check("herse verticale 160x40", gv.get_width() == 160 and gv.get_height() == 40)
	var gh: Texture2D = GameData.gate_bars_texture(false, 0)
	_check("herse horizontale 40x160", gh.get_width() == 40 and gh.get_height() == 160)
	_check("herse mise en cache", GameData.gate_bars_texture(true, 0) == gv)
	var gvi := gv.get_image()
	# Les barreaux ne remplissent pas tout : il existe des trous (transparents) entre eux.
	var opaque := 0
	var clear := 0
	for x in range(0, 160, 4):
		var p := gvi.get_pixel(x, 20)   # ligne médiane
		if p.a > 0.5: opaque += 1
		else: clear += 1
	_check("herse : barreaux ET trous (pas un bloc plein)", opaque > 3 and clear > 3)

	# Seuil : halo plus clair côté MUR (haut pour nord) que côté intérieur (bas).
	var th: Texture2D = GameData.threshold_glow_texture(true, 0)
	_check("seuil vertical 160x70", th.get_width() == 160 and th.get_height() == 70)
	var ti := th.get_image()
	var a_wall := ti.get_pixel(80, 4).a      # près du mur (y bas)
	var a_in := ti.get_pixel(80, 66).a       # vers l'intérieur (y haut)
	_check("seuil : plus lumineux côté mur que côté salle", a_wall > a_in)

	# Teinte biome : enfer (2) diffère des cavernes (0) sur la herse.
	var gt2: Texture2D = GameData.gate_bars_texture(true, 2)
	var g0: Color = gv.get_image().get_pixel(50, 3)    # rail métal (toujours opaque)
	var g2: Color = gt2.get_image().get_pixel(50, 3)
	_check("herse : teinte par biome (enfer != cavernes)", g0 != g2)

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
