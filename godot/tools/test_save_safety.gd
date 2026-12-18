extends SceneTree
## Sûreté des sauvegardes et du code de transfert (audit du 2026-12-18).
##   1. SafeCfg : un texte qui construit un objet (« Object(… », « Resource(… ») est refusé ; une vraie
##      sauvegarde reste lisible. Un pseudo « Object(1) » est nettoyé à l'écriture (SafeCfg.cleaned).
##   2. Code de transfert piégé (GDScript embarqué) : refusé, et le code embarqué ne s'exécute pas.
##      Sur l'ancien code (ConfigFile.parse direct), le marqueur « cotd_pwned » était posé.
##   3. meta.cfg aux types faux (tableau, objet, texte) : lecture complète, valeurs bornées, sans erreur.
##   4. Écriture coupée : principal tronqué -> la copie « .prev » est relue ; écriture d'un seul bloc.
##   5. run.cfg piégé : refusé par RunSave.
## Tout se passe dans un dossier temporaire : les vraies sauvegardes ne sont jamais touchées.
var _fails := 0
const SafeCfg := preload("res://scripts/SafeCfg.gd")
const RunSave := preload("res://scripts/RunSave.gd")

const EVIL_SRC := "extends RefCounted\nfunc _notification(w):\n\tEngine.set_meta(\"cotd_pwned\", true)\n"

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST sûreté des sauvegardes ===")
	var dir := OS.get_environment("TEMP").replace("\\", "/")
	if dir == "":
		dir = OS.get_environment("TMPDIR")
	dir = (dir if dir != "" else "/tmp") + "/cotd_save_safety"
	DirAccess.make_dir_recursive_absolute(dir)

	# 1. Analyse.
	var legit: String = gd._meta_config().encode_to_text()
	var evil_obj := "[meta]\ngold=Object(RefCounted,\"script\":null)\n"
	_check("vraie méta lisible", SafeCfg.is_safe(legit))
	_check("Object( refusé", not SafeCfg.is_safe(evil_obj))
	_check("Object ( avec espace refusé", not SafeCfg.is_safe("[meta]\nx=Object (Node)\n"))
	_check("Resource( refusé", not SafeCfg.is_safe("[meta]\nx=Resource(\"res://icon.svg\")\n"))
	_check("ExtResource( dans un tableau refusé", not SafeCfg.is_safe("[meta]\nx=[1, ExtResource(\"1\")]\n"))
	# Contournements de la première version (guillemet hors chaîne) : Godot construisait bien l'objet.
	var o := "Object(RefCounted,\"script\":null)"
	_check("guillemet dans un commentaire : refusé", not SafeCfg.is_safe("[meta]\n; \"\nx=%s\n; \"\n" % o))
	_check("commentaire dans un tableau : refusé", not SafeCfg.is_safe("[meta]\nx=[1, ; \"\n%s]\n; \"\n" % o))
	_check("guillemet dans la section : refusé", not SafeCfg.is_safe("[me\"ta]\nx=%s\n; \"\n" % o))
	_check("commentaire avant la parenthèse : refusé", not SafeCfg.is_safe("[meta]\nx=Object ; a\n (RefCounted)\n"))
	_check("valeurs ordinaires acceptées", SafeCfg.is_safe("[a]\nx=\"Object\"\ny=Vector2(1, 2)\n"))
	var names := ConfigFile.new()
	names.set_value("id", "name", SafeCfg.cleaned("Object(1)"))
	names.set_value("data", "friends", SafeCfg.cleaned({"AB": {"name": "Resource (x)", "n": 3}}))
	var back := ConfigFile.new()
	_check("pseudos « Object(1) » nettoyés puis relus", SafeCfg.parse_into(back, names.encode_to_text()) == OK
		and back.get_value("data", "friends").AB.n == 3 and String(back.get_value("id", "name")).begins_with("Object"))
	var c := ConfigFile.new()
	_check("parse_into refuse sans construire", SafeCfg.parse_into(c, evil_obj) != OK and c.get_value("meta", "gold", null) == null)

	# 2. Code de transfert piégé.
	Engine.set_meta("cotd_pwned", false)
	var evil_txt := "[meta]\ngold=100\nx=Object(RefCounted,\"script\":Object(GDScript,\"script/source\":%s))\n" % JSON.stringify(EVIL_SRC)
	var raw := evil_txt.to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var code := "%s.%d.%s.%s" % [gd.TRANSFER_PREFIX, raw.size(), b64, b64.sha256_text().substr(0, 8)]
	var res: String = gd.import_progress_code(code)
	await process_frame
	_check("code piégé refusé (%s)" % res, res == "transfer_err_damaged")
	_check("code embarqué jamais exécuté", not bool(Engine.get_meta("cotd_pwned", false)))
	# Témoin : le même texte passé à ConfigFile.parse brut EXÉCUTE bien le code (sinon ce test ne prouverait rien).
	var raw_cfg := ConfigFile.new()
	raw_cfg.parse(evil_txt)
	raw_cfg = null
	await process_frame
	_check("témoin : ConfigFile.parse brut exécute le code embarqué", bool(Engine.get_meta("cotd_pwned", false)))
	Engine.set_meta("cotd_pwned", false)
	var good: String = gd.export_progress_code()
	_check("vrai code de transfert toujours accepté par l'analyse", gd.import_progress_code(good) == "transfer_err_locked")

	# 3. Types faux dans meta.cfg.
	var bad := dir + "/meta_types.cfg"
	_write(bad, "[meta]\ngold=[1, 2]\nmax_loop=\"abc\"\nstart_tier={}\ntutorial_seen=[true]\nactive_title=42\nunlocks=7\n" +
		"[upgrades]\nhp=[3]\n[forge]\nshards=\"12\"\ntier=99\nmastery={0: [1], 1: \"x\"}\nruns=5\nruns2=null\nrunes={0: 77}\n")
	var saved := _snapshot(gd)
	gd.load_meta(bad)
	_check("or faux -> 0", gd.meta_gold == 0)
	_check("boucle max texte -> 0", gd.max_loop == 0)
	_check("titre entier -> texte", gd.active_title is String and gd.active_title == "42")
	_check("débloquages non-dictionnaire -> vide", gd.unlocks is Dictionary and gd.unlocks.is_empty())
	_check("éclats en texte valide -> 12", gd.meta_shards == 12)
	_check("palier de forge borné", gd.forge_tier == gd.FORGE_TIER_DEFS.size() - 1)
	_check("maîtrise faussée -> 0", int(gd.weapon_mastery.get(0, -1)) == 0)
	_check("rune entière -> aucune", String(gd.weapon_rune.get(0, "?")) == "")

	# 4. Écriture coupée et copie de secours.
	var mp := dir + "/meta.cfg"
	for p in [mp, mp + ".prev", mp + ".tmp"]:
		DirAccess.remove_absolute(p)
	var c1 := ConfigFile.new()
	c1.set_value("meta", "gold", 111)
	_check("première écriture", gd.write_meta_file(c1, mp) and not FileAccess.file_exists(mp + ".tmp"))
	var c2 := ConfigFile.new()
	c2.set_value("meta", "gold", 222)
	_check("seconde écriture : l'ancienne devient .prev", gd.write_meta_file(c2, mp) and FileAccess.file_exists(mp + ".prev"))
	_write(mp, "[meta]\ngold=33")                        # principal tronqué au milieu d'une écriture
	_write(mp, "[me")
	gd.load_meta(mp)
	_check("principal tronqué -> .prev relue (or 111)", gd.meta_gold == 111)
	_write(mp, evil_obj)
	gd.load_meta(mp)
	_check("principal piégé -> .prev relue (or 111)", gd.meta_gold == 111)

	# 5. run.cfg piégé.
	var rp := dir + "/run.cfg"
	RunSave.clear(rp)
	_write(rp, "[run]\nseed=5\nv=1\nstats=Object(RefCounted,\"script\":null)\n")
	_check("run.cfg piégé refusé", RunSave.read(rp).is_empty())
	_write(rp, "[run]\nseed=5\nv=1\nstage=\"world\"\nplayer_hp=10\n")
	_check("run.cfg sain (v1) relu", not RunSave.read(rp).is_empty())

	_check("fichier refusé gardé en .refused", FileAccess.file_exists(mp + ".refused"))
	_restore(gd, saved)
	for p in [bad, mp, mp + ".prev", mp + ".refused", rp, rp + ".refused"]:
		DirAccess.remove_absolute(p)
	print("FAILS: %d" % _fails)
	quit()

func _write(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

func _snapshot(gd) -> ConfigFile:
	return gd._meta_config()

func _restore(gd, c: ConfigFile) -> void:
	var p := OS.get_environment("TEMP").replace("\\", "/") + "/cotd_save_safety/restore.cfg"
	c.save(p)
	gd.load_meta(p)
	DirAccess.remove_absolute(p)

func _check(label: String, ok: bool) -> void:
	print(("  OK  " if ok else "  FAIL ") + label)
	if not ok:
		_fails += 1
