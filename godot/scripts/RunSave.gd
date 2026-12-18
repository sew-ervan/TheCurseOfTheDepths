extends RefCounted
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet
## Fichier de PARTIE EN COURS (reprise) : format versionné, vérifié et écrit d'un seul bloc.
## - écriture : fichier temporaire -> relu et contrôlé -> l'ancien devient « .bak » -> mise en place.
##   Une coupure à n'importe quel moment laisse toujours un fichier entier (le nouveau ou le précédent) ;
## - lecture : le fichier principal, sinon « .bak ». Contenu abîmé ou incohérent = refusé ;
## - versions : 1 = jusqu'à la 0.9.0 (ni « v » ni « stage ») ; 2 = étape, bilan, présage, position.
## Étapes : « world » (dans le donjon), « camp » (monde vaincu, au campement), « reflet » (boss nocturne).
## La coop a SON fichier : une partie solo ne peut pas être confondue avec une session disparue.
const VERSION := 2
const STAGES := ["world", "camp", "reflet"]

static func write(path: String, d: Dictionary) -> bool:
	var data := d.duplicate(true)
	data["v"] = VERSION
	var c := ConfigFile.new()
	for k in data:
		c.set_value("run", k, data[k])
	c.set_value("check", "sum", _sum(data))
	var tmp := path + ".tmp"
	if c.save(tmp) != OK or _load(tmp).is_empty():      # disque plein, écriture coupée : on garde l'ancien
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		if _load(path).is_empty():                       # un principal abîmé n'écrase pas une bonne copie
			DirAccess.remove_absolute(path)
		else:
			DirAccess.remove_absolute(path + ".bak")
			DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

static func read(path: String) -> Dictionary:
	for p in [path, path + ".bak"]:
		var d := _load(p)
		if not d.is_empty():
			return d
	return {}

static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

static func clear(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

## Illisible : mise de côté (jamais supprimée) pour que le menu n'insiste pas.
static func quarantine(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bad")
		DirAccess.rename_absolute(path, path + ".bad")
	clear(path)

static func _sum(d: Dictionary) -> int:
	var keys := d.keys()
	keys.sort()
	var s := ""
	for k in keys:
		s += "%s=%s;" % [k, var_to_str(d[k])]
	return hash(s)

static func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, path) != OK or not c.has_section("run"):
		return {}
	var d := {}
	for k in c.get_section_keys("run"):
		d[k] = c.get_value("run", k)
	if _int(d, "v", 1, 1, 9999) >= 2 and c.get_value("check", "sum", 0) != _sum(d):
		return {}                                        # tronqué ou modifié à moitié
	return sanitize(d)

static func _int(d: Dictionary, k: String, def: int, lo: int, hi: int) -> int:
	var x = d.get(k, def)
	return clampi(int(x), lo, hi) if (x is int or x is float) else def

## Migration puis contrôle. Vide = partie non reprenable (version future, héros mort, données fausses).
static func sanitize(d: Dictionary) -> Dictionary:
	if d.is_empty() or _int(d, "v", 1, 1, 9999) > VERSION or not d.get("seed", 0) is int:
		return {}
	var o := d.duplicate(true)
	o["v"] = VERSION
	var stage = o.get("stage", "world")
	if not stage is String or not stage in STAGES:
		return {}
	o["stage"] = stage
	if stage == "world" and _int(o, "player_hp", 1, -1, 1 << 30) <= 0:
		return {}
	o["loop"] = _int(o, "loop", 0, 0, 350)            # = GameData.MAX_LOOP
	o["difficulty"] = _int(o, "difficulty", 1, 0, 2)
	o["class"] = _int(o, "class", 0, 0, 5)
	for k in ["grid_x", "grid_y"]:
		o[k] = _int(o, k, 0, -64, 64)
	o["gold_base"] = _int(o, "gold_base", 0, 0, 9999999)
	for k in ["player_gold", "player_keys", "player_hp"]:
		if o.has(k):
			o[k] = _int(o, k, 0, 0, 9999999)
	for k in ["cleared", "visited"]:
		var a = o.get(k, [])
		o[k] = a.filter(func(x): return x is String) if a is Array else []
	for k in ["stats", "omen"]:
		if not o.get(k, {}) is Dictionary:
			o[k] = {}
	return o
