extends RefCounted
## Lecture SÛRE d'un ConfigFile venu du disque ou d'un code collé par le joueur.
## Pourquoi : le format texte de Godot accepte « Object(Classe, "script": …) » et « Resource(…) » :
## ConfigFile.load/parse CRÉE alors l'objet, script compris, et son code s'exécute (vérifié sous
## Godot 4.7 : un GDScript embarqué voit ses _notification appelées). Un code de transfert partagé
## en ligne ou un fichier de sauvegarde téléchargé deviendrait un programme. Nos fichiers ne
## contiennent jamais d'objet : tout texte qui en construit un est refusé AVANT l'analyse.
const MAX_BYTES := 4 << 20                      # bien au-delà d'une vraie sauvegarde (quelques Ko)

## Comme ConfigFile.load, mais refuse (ERR_INVALID_DATA) un fichier qui construirait un objet.
static func load_into(c: ConfigFile, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ERR_CANT_OPEN
	if f.get_length() > MAX_BYTES:
		return ERR_FILE_CORRUPT
	var err := parse_into(c, f.get_as_text())
	if err == ERR_INVALID_DATA:
		DirAccess.copy_absolute(path, path + ".refused")   # gardé : la sauvegarde suivante l'écraserait
	return err

## Comme ConfigFile.parse, avec le même refus.
static func parse_into(c: ConfigFile, text: String) -> Error:
	if text.length() > MAX_BYTES:
		return ERR_FILE_CORRUPT
	if not is_safe(text):
		push_warning("SafeCfg : contenu refusé (construction d'objet)")
		return ERR_INVALID_DATA
	return c.parse(text)

## Vrai si le texte ne peut construire aucun objet : aucun nom interdit suivi de « ( », blancs et
## commentaires intercalés compris, OÙ QUE CE SOIT, même entre guillemets. Pourquoi si strict : une
## première version sautait les chaînes, et un guillemet glissé dans un commentaire ou un titre de
## section suffisait à lui cacher un objet que Godot, lui, construisait. Contrepartie : les textes
## libres (pseudos) passent par `cleaned` avant d'être écrits.
static func is_safe(text: String) -> bool:
	var re := RegEx.create_from_string("(?:Object|Resource)(?:[\\x00-\\x20]|[;#][^\\n]*\\n)*\\(")
	return re.search(text) == null      # SubResource et ExtResource finissent par « Resource »

## Valeur à écrire, sans texte que la relecture refuserait (« Object(1) » devient « Object[1) »).
static func cleaned(v: Variant) -> Variant:
	if v is String:
		return v if is_safe(v) else v.replace("(", "[")
	if v is Array:
		return v.map(func(x): return cleaned(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[cleaned(k)] = cleaned(v[k])
		return d
	return v
