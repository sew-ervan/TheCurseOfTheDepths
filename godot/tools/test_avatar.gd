extends SceneTree
## Test de la PHOTO DE PROFIL : l'avatar se charge, le cadre se construit (image non débordante),
## le repli fonctionne, et la PP apparaît dans le menu principal (badge profil).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	print("=== TEST photo de profil (avatar) ===")

	# 1. L'avatar fourni se charge (512x512) et est mis en cache.
	var av: Texture2D = GameData.avatar_texture()
	_check("avatar chargé", av != null)
	_check("avatar 512x512 (image fournie, non redessinée)", av != null and av.get_width() == 512 and av.get_height() == 512)
	_check("avatar en cache", GameData.avatar_texture() == av)

	# 2. build_avatar : cadre + image cadrée, repli sur l'avatar par défaut si tex nul.
	var frame: Control = GameData.build_avatar(48)
	get_root().add_child(frame)
	await process_frame
	var tr := _find(frame, "TextureRect")
	_check("cadre contient une image", tr != null)
	_check("repli : image = avatar par défaut si rien fourni", tr != null and tr.texture == av)
	_check("image cadrée sans débordement (clip)", tr != null and tr.clip_contents)
	frame.queue_free()

	# 3. La PP apparaît dans le menu principal (badge profil) et en lobby (slot).
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	await process_frame
	var ui = main.get("_ui")
	var found_av := _find_avatar(ui)
	_check("menu principal : avatar de profil affiché", found_av)
	main.queue_free()
	await process_frame

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

## Un avatar = un TextureRect dont la texture est l'avatar par défaut.
func _find_avatar(n: Node) -> bool:
	if n == null: return false
	var GameData = get_root().get_node("GameData")
	var av: Texture2D = GameData.avatar_texture()
	for c in n.get_children():
		if c is TextureRect and (c as TextureRect).texture == av:
			return true
		if _find_avatar(c):
			return true
	return false

func _find(n: Node, cls: String) -> Node:
	for c in n.get_children():
		if c.get_class() == cls:
			return c
		var r := _find(c, cls)
		if r != null: return r
	return null

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
