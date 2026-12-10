extends SceneTree
## Vérification du code de transfert de progression : aller-retour fidèle, rejet d'un code abîmé /
## d'un faux code, et AUCUNE écriture disque en bac à sable (import refusé proprement).
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var code: String = gd.export_progress_code()
	_check("export : préfixe et 4 parties", code.begins_with("CDP1.") and code.split(".").size() == 4)
	var parts := code.split(".")
	var raw := Marshalls.base64_to_raw(parts[2]).decompress(int(parts[1]), FileAccess.COMPRESSION_DEFLATE)
	var c := ConfigFile.new()
	_check("export : contenu = méta lisible", c.parse(raw.get_string_from_utf8()) == OK and int(c.get_value("meta", "gold", -1)) == gd.meta_gold)
	_check("import : code valide refusé en bac à sable (aucune écriture)", gd.import_progress_code(code) == "transfer_err_locked")
	var broken := ".".join([parts[0], parts[1], parts[2].substr(0, parts[2].length() - 12), parts[3]])   # contenu amputé, structure intacte
	_check("import : code tronqué détecté", gd.import_progress_code(broken) == "transfer_err_damaged")
	_check("import : texte quelconque rejeté", gd.import_progress_code("bonjour") == "transfer_err_format")
	_check("import : taille absurde rejetée", gd.import_progress_code("CDP1.999999999.AAAA.12345678") == "transfer_err_format")
	print("FAILS: %d" % _fails)
	quit()
func _check(l: String, ok: bool) -> void:
	if not ok: _fails += 1
	print("  ", "OK   " if ok else "FAIL ", l)
