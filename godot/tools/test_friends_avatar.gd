extends SceneTree
## Test côté CLIENT des avatars dans la liste d'amis en ligne : `_friend_row` affiche l'avatar
## transmis par le service (entier), et retombe proprement sur L'Ombre (id 0) pour un ancien
## profil sans champ `avatar`. Vérifie aussi que FriendsClient._avatar_id borne la valeur.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var Social = get_root().get_node("Social")
	var FriendsClient = get_root().get_node("FriendsClient")
	print("=== TEST avatars liste d'amis en ligne ===")

	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame

	# 1. Ami avec avatar transmis (5) -> sa vignette = preset 5 (pas L'Ombre).
	var row_bob = main.call("_friend_row", {"code": "AAA", "name": "Bob", "avatar": 5, "online": true})
	get_root().add_child(row_bob); await process_frame
	_check("ami : avatar transmis (5) affiché", _has_tex(row_bob, GameData.avatar_preset_texture(5)))
	_check("ami : PAS retombé sur L'Ombre", not _has_tex(row_bob, GameData.avatar_preset_texture(0)))
	row_bob.queue_free()

	# 2. Ancien profil SANS champ avatar -> repli propre sur L'Ombre (id 0), pas de plantage.
	var row_old = main.call("_friend_row", {"code": "BBB", "name": "Vieux", "online": false})
	get_root().add_child(row_old); await process_frame
	_check("ami sans champ avatar : repli L'Ombre", _has_tex(row_old, GameData.avatar_preset_texture(0)))
	row_old.queue_free()

	# 3. Deux amis avatars différents -> vignettes différentes (pas tous identiques).
	var r2 = main.call("_friend_row", {"code": "CCC", "name": "Mage", "avatar": 3, "online": true})
	get_root().add_child(r2); await process_frame
	_check("ami 2 (avatar 3) distinct", _has_tex(r2, GameData.avatar_preset_texture(3)) and not _has_tex(r2, GameData.avatar_preset_texture(5)))
	r2.queue_free()

	# 4. Valeur hors-plage transmise -> bornée (pas de preset invalide / pas de crash).
	var row_bad = main.call("_friend_row", {"code": "DDD", "name": "Triche", "avatar": 999, "online": true})
	get_root().add_child(row_bad); await process_frame
	_check("ami avatar hors-plage : borné (preset 6)", _has_tex(row_bad, GameData.avatar_preset_texture(6)))
	row_bad.queue_free()

	# 5. FriendsClient._avatar_id : source = Social.avatar, borné 0..6.
	var orig: int = int(Social.avatar)
	Social.set_avatar(2)
	_check("FriendsClient._avatar_id suit Social.avatar", int(FriendsClient.call("_avatar_id")) == 2)
	Social.set_avatar(orig)

	main.queue_free(); await process_frame
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _has_tex(n: Node, tex: Texture2D) -> bool:
	if n is TextureRect and (n as TextureRect).texture == tex:
		return true
	for c in n.get_children():
		if _has_tex(c, tex):
			return true
	return false

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
