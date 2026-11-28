extends SceneTree
## Test P4.13 — boss du 7e monde (L'Ombre Primordiale) : forme d'ombre dérivée, distincte du
## Créateur, et réellement appliquée au boss monde 6.
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST boss Abysse (P4.13) ===")
	var GameData = get_root().get_node("GameData")

	var ab: Texture2D = GameData.abyss_boss_texture()
	_check("texture d'ombre générée", ab != null)
	_check("mise en cache", GameData.abyss_boss_texture() == ab)
	var ai := ab.get_image(); ai.convert(Image.FORMAT_RGBA8)
	# Les coins sont transparents (silhouette, pas un bloc).
	_check("coin transparent (silhouette)", ai.get_pixel(2, 2).a < 0.1)
	# Globalement SOMBRE (ombre) : luminance moyenne des pixels opaques basse, et plus sombre
	# que le Créateur (couleurs vives). Teinte violacée : bleu moyen >= vert moyen.
	var cre: Texture2D = GameData.boss_texture(5)   # Créateur
	var lum_ab := _avg_lum(ai)
	var cre_img := cre.get_image(); cre_img.convert(Image.FORMAT_RGBA8)
	var lum_cr := _avg_lum(cre_img)
	_check("ombre sombre (luminance moyenne < 0.30) : %.2f" % lum_ab, lum_ab < 0.30)
	_check("plus sombre que le Créateur (%.2f < %.2f)" % [lum_ab, lum_cr], lum_ab < lum_cr)
	_check("distincte du Créateur (textures != )", ab != cre)

	# boss_texture(6) renvoie bien la forme d'ombre (pas le Créateur brut).
	_check("boss_texture(6) == ombre", GameData.boss_texture(6) == ab)
	_check("boss_texture(6) != Créateur", GameData.boss_texture(6) != cre)

	# Boss.tscn compile ; le boss monde 6 est désormais ANIMÉ (rig cuit dérivé de la forme d'ombre).
	var scene := load("res://scenes/enemies/Boss.tscn")
	_check("Boss.tscn compile", scene != null)
	var b = scene.instantiate()
	b.world_idx = 6
	b.global_position = Vector2(400, 400)
	get_root().add_child(b)
	await process_frame
	await process_frame
	b.set_physics_process(false); b.set_process(false)
	var spr: Sprite2D = b._sprite
	# Le carrier adopte une FRAME CUITE (animation dérivée de la silhouette) : on vérifie qu'elle
	# garde l'identité D'OMBRE (sombre), pas le Créateur doré, et que l'animation est montée.
	_check("boss monde 6 : _banim cuit présent (ombre animée)", b.get("_banim") != null)
	_check("boss monde 6 : frame sombre (forme d'ombre, pas le Créateur doré)", _avg_lum(spr.texture.get_image()) < 0.25)
	_check("boss monde 6 : nom = L'Ombre Primordiale", b.boss_name == "L'Ombre Primordiale")
	b.queue_free(); await process_frame

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

## Luminance moyenne des pixels opaques (a > 0.5).
func _avg_lum(img: Image) -> float:
	var w := img.get_width(); var h := img.get_height()
	var tot := 0.0; var n := 0
	for y in range(0, h, 3):          # échantillonnage 1/3 (assez pour une moyenne)
		for x in range(0, w, 3):
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				tot += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				n += 1
	return tot / maxi(1, n)

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
