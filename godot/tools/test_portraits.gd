extends SceneTree
## Vérifie que les 8 portraits remplacés (boss 0/1 + 6 classes) se chargent via GameData et ont un
## FOND TRANSPARENT aux coins (anti-régression « boîte noire ») et un contenu opaque au centre.
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST portraits boss 0/1 + classes ===")
	# Boss 0/1 (portraits de dialogue).
	_check_tex("boss roi_gobelin", "res://assets/bosses/boss_roi_gobelin.png")
	_check_tex("boss roi_liche", "res://assets/bosses/boss_roi_liche.png")
	# 6 classes.
	for cn in ["knight", "assassin", "mage", "berserker", "ranger", "paladin"]:
		_check_tex("classe %s" % cn, "res://assets/characters/portraits/portrait_%s.png" % cn)
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check_tex(label: String, path: String) -> void:
	if not ResourceLoader.exists(path):
		_fail("%s : introuvable (%s)" % [label, path]); return
	var tex := load(path) as Texture2D
	if tex == null:
		_fail("%s : chargement nul" % label); return
	var im := tex.get_image()
	if im == null:
		_fail("%s : image nulle" % label); return
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width(); var h := im.get_height()
	# Coins transparents (fond propre).
	var corners := [Vector2i(2,2), Vector2i(w-3,2), Vector2i(2,h-3), Vector2i(w-3,h-3)]
	var corner_ok := true
	for c in corners:
		if im.get_pixelv(c).a > 0.15: corner_ok = false
	# Contenu opaque au centre.
	var center_a := im.get_pixelv(Vector2i(w/2, h/2)).a
	# Part opaque raisonnable (ni vide ni boîte pleine).
	var opaque := 0
	var step := 8
	var total := 0
	for y in range(0, h, step):
		for x in range(0, w, step):
			total += 1
			if im.get_pixelv(Vector2i(x,y)).a > 0.5: opaque += 1
	var frac := float(opaque) / float(total)
	_check("%s : coins transparents" % label, corner_ok)
	_check("%s : centre opaque (a=%.2f)" % [label, center_a], center_a > 0.6)
	_check("%s : remplissage dans [0.10,0.75] (%.0f%%)" % [label, frac*100.0], frac >= 0.10 and frac <= 0.75)

func _check(label: String, ok: bool) -> void:
	if ok: print("  [OK]  %s" % label)
	else: _fail(label)

func _fail(label: String) -> void:
	print("  [FAIL] %s" % label); _fails += 1
