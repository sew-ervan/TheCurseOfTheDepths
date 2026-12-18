extends RefCounted
## Lecture SÛRE d'un ConfigFile venu du disque ou d'un code collé par le joueur.
## Pourquoi : le format texte de Godot accepte « Object(Classe, "script": …) » et « Resource(…) » :
## ConfigFile.load/parse CRÉE alors l'objet, script compris, et son code s'exécute (vérifié sous
## Godot 4.7 : un GDScript embarqué voit ses _notification appelées). Un code de transfert partagé
## en ligne ou un fichier de sauvegarde téléchargé deviendrait un programme. Nos fichiers ne
## contiennent jamais d'objet : tout texte qui en construit un est refusé AVANT l'analyse.
const MAX_BYTES := 4 << 20                      # bien au-delà d'une vraie sauvegarde (quelques Ko)
const FORBIDDEN := ["Object", "Resource", "SubResource", "ExtResource"]

## Comme ConfigFile.load, mais refuse (ERR_INVALID_DATA) un fichier qui construirait un objet.
static func load_into(c: ConfigFile, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ERR_CANT_OPEN
	if f.get_length() > MAX_BYTES:
		return ERR_FILE_CORRUPT
	return parse_into(c, f.get_as_text())

## Comme ConfigFile.parse, avec le même refus.
static func parse_into(c: ConfigFile, text: String) -> Error:
	if text.length() > MAX_BYTES:
		return ERR_FILE_CORRUPT
	if not is_safe(text):
		push_warning("SafeCfg : contenu refusé (construction d'objet)")
		return ERR_INVALID_DATA
	return c.parse(text)

## Vrai si le texte ne construit aucun objet. Les chaînes entre guillemets sont sautées : un
## pseudo « Object(1) » reste lisible. Hors chaîne, un nom interdit suivi de « ( » est refusé,
## espaces compris (« Object (… » est aussi accepté par l'analyseur de Godot).
static func is_safe(text: String) -> bool:
	var n := text.length()
	var i := 0
	while i < n:
		var ch := text[i]
		if ch == "\"":
			i += 1
			while i < n and text[i] != "\"":
				i += 2 if text[i] == "\\" else 1
			i += 1
			continue
		# Les commentaires (« ; », « # ») ne sont PAS sautés : si l'analyseur de Godot les lisait
		# autrement que nous, un objet pourrait s'y cacher. Nos fichiers n'en écrivent jamais.
		if _is_ident_start(ch) and (i == 0 or not _is_ident_char(text[i - 1])):
			var j := i
			while j < n and _is_ident_char(text[j]):
				j += 1
			var word := text.substr(i, j - i)
			if word in FORBIDDEN:
				var k := j
				while k < n and text[k] in [" ", "\t", "\r", "\n"]:
					k += 1
				if k < n and text[k] == "(":
					return false
			i = j
			continue
		i += 1
	return true

static func _is_ident_start(ch: String) -> bool:
	return (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or ch == "_"

static func _is_ident_char(ch: String) -> bool:
	return _is_ident_start(ch) or (ch >= "0" and ch <= "9")
