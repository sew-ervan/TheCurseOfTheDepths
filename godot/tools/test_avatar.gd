extends SceneTree
## Test de la PHOTO DE PROFIL : l'avatar se charge, le cadre se construit (image non débordante),
## le repli fonctionne, et la PP apparaît dans le menu principal (badge profil).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var Social = get_root().get_node("Social")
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

	# 4. Presets d'avatars (Ombre + 6 classes), tous construits et distincts, depuis art existant.
	_check("7 presets d'avatar", GameData.AVATAR_COUNT == 7)
	var shadow: Texture2D = GameData.avatar_preset_texture(0)
	_check("preset 0 = L'Ombre (512x512)", shadow != null and shadow.get_width() == 512)
	_check("preset 0 n'est PAS un personnage (recadrage plein)", not GameData.avatar_is_character(0))
	var all_ok := true
	var distinct := true
	for id in range(1, 7):
		var p: Texture2D = GameData.avatar_preset_texture(id)
		if p == null: all_ok = false
		if p == shadow: distinct = false
		if not GameData.avatar_is_character(id): all_ok = false
	_check("presets 1..6 (classes) construits", all_ok)
	_check("presets 1..6 distincts de L'Ombre (vrai art de classe)", distinct)

	# 5. Choix persistant (Social.avatar) : avatar_texture() suit le choix. On restaure l'original.
	var orig: int = int(Social.avatar)
	Social.set_avatar(3)
	_check("Social.set_avatar(3) enregistré", Social.avatar == 3)
	_check("avatar_texture() suit le choix du joueur", GameData.avatar_texture() == GameData.avatar_preset_texture(3))
	Social.set_avatar(99)
	_check("choix borné (99 -> clamp à 6)", Social.avatar == 6)
	Social.set_avatar(orig)                                   # ne pas polluer la sauvegarde réelle
	_check("avatar restauré à l'original", Social.avatar == orig)

	# 6. Lobby coop : l'avatar CHOISI par un pair (transmis en entier) pilote sa vignette.
	var main2 = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main2)
	await process_frame
	var slot = main2.call("_lobby_skin_slot", 2, {"avatar": 5, "class": 4, "name": "Pote", "ready": false, "title": ""})
	get_root().add_child(slot)
	await process_frame
	_check("lobby : avatar du pair = son preset choisi (5)", _has_tex(slot, GameData.avatar_preset_texture(5)))
	slot.queue_free(); main2.queue_free()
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

## Vrai si un TextureRect du sous-arbre porte exactement cette texture.
func _has_tex(n: Node, tex: Texture2D) -> bool:
	if n is TextureRect and (n as TextureRect).texture == tex:
		return true
	for c in n.get_children():
		if _has_tex(c, tex):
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
