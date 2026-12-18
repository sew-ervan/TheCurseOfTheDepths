extends Node
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet
## Identité joueur + amis (codes d'ami) + classement DYNAMIQUE.
## Abstraction LOCALE qui marche immédiatement (code d'ami partageable, classement perso +
## amis, échange de scores en LAN) et PRÊTE pour Steam : dès que le plugin GodotSteam est
## présent (steam_available()), leaderboard() fusionnera les entrées en ligne (voir _merge_steam
## et STEAM_INTEGRATION.md). Persistance : user://social.cfg.

const SOCIAL_PATH := "user://social.cfg"
const MAX_ENTRIES := 100
# Base32 « Crockford » (sans I, L, O, U : moins d'ambiguïté à recopier un code).
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

var uid: int = 0                 # identifiant 40 bits persistant (jamais montré tel quel)
var player_code: String = ""     # code d'ami dérivé de l'uid (partageable : « XXXX-XXXX »)
var player_name: String = ""
var avatar: int = 0              # photo de profil choisie (0 = L'Ombre ; 1..6 = classes). Entier
                                # -> transmissible en réseau sans envoyer d'image (voir NetManager).
var friends: Dictionary = {}     # code -> {name, score, loop, class, ts}
var scores: Array = []           # classement perso all-time (trié desc, max MAX_ENTRIES)

signal changed                   # amis/scores modifiés -> l'UI se rafraîchit (classement « vivant »)

func _ready() -> void:
	_load()
	ensure_identity()

# ------------------------------------------------------------------ identité / code d'ami
func ensure_identity() -> void:
	if uid == 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var hi: int = abs(rng.randi()) & 0xFFFFF     # 20 bits
		var lo: int = abs(rng.randi()) & 0xFFFFF     # 20 bits
		uid = (hi << 20) | lo                         # 40 bits
	if player_code == "":
		player_code = code_from_uid(uid)
	if player_name == "":
		player_name = "Joueur"
	_save()

func set_player_name(n: String) -> void:
	var v := n.strip_edges()
	player_name = v.substr(0, 20) if v != "" else "Joueur"
	_save()
	changed.emit()

## Choix de la photo de profil (0 = L'Ombre, 1..6 = classes). Borné, persistant.
func set_avatar(id: int) -> void:
	avatar = clampi(id, 0, 6)
	_save()
	changed.emit()

## Code lisible « XXXX-XXXX » (40 bits -> 8 symboles base32).
func code_from_uid(u: int) -> String:
	var v: int = u & 0xFFFFFFFFFF
	var s := ""
	for i in 8:
		s = ALPHABET[v & 31] + s
		v >>= 5
	return s.substr(0, 4) + "-" + s.substr(4, 4)

## Nettoie/valide un code saisi à la main (corrige les confusions I/L/O/U). "" si invalide.
func normalize_code(code: String) -> String:
	var up := code.to_upper().replace("-", "").replace(" ", "")
	up = up.replace("I", "1").replace("L", "1").replace("O", "0").replace("U", "V")
	if up.length() != 8:
		return ""
	for ch in up:
		if not ALPHABET.contains(ch):
			return ""
	return up.substr(0, 4) + "-" + up.substr(4, 4)

# ------------------------------------------------------------------ amis
func add_friend(code: String, name := "") -> bool:
	var c := normalize_code(code)
	if c == "" or c == player_code:
		return false
	if not friends.has(c):
		friends[c] = {"name": name if name != "" else c, "score": 0, "loop": 0, "class": 0, "ts": 0}
	elif name != "":
		friends[c]["name"] = name
	_save()
	changed.emit()
	return true

func remove_friend(code: String) -> void:
	if friends.erase(code):
		_save()
		changed.emit()

## Un pair rencontré en LAN partage son code + son meilleur score : on l'ajoute/actualise.
## C'est ce qui rend le classement d'amis « vivant » sans serveur (Steam le rendra mondial).
func note_peer(code: String, name: String, score: int, loop: int, cls: int) -> void:
	var c := normalize_code(code)
	if c == "" or c == player_code:
		return
	# Bornes défensives : données venues du RÉSEAU (un pair pourrait forger un score absurde).
	score = clampi(score, 0, 100_000_000)
	loop = clampi(loop, 0, 100_000)
	cls = clampi(cls, 0, 5)
	name = name.substr(0, 20)
	var e: Dictionary = friends.get(c, {"name": name if name != "" else c, "score": 0, "loop": 0, "class": 0, "ts": 0})
	if name != "":
		e["name"] = name
	if score > int(e.get("score", 0)):
		e["score"] = score
		e["loop"] = loop
		e["class"] = cls
	e["ts"] = int(Time.get_unix_time_from_system())
	friends[c] = e
	_save()
	changed.emit()

# ------------------------------------------------------------------ scores
func record_score(score: int, loop: int, cls: int) -> void:
	if score <= 0 or GameData.dev_run:   # run de test (raccourcis DEV) : jamais classée
		return
	scores.append({"name": player_name, "score": score, "loop": loop, "class": cls, "ts": int(Time.get_unix_time_from_system())})
	scores.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	if scores.size() > MAX_ENTRIES:
		scores = scores.slice(0, MAX_ENTRIES)
	_save()
	changed.emit()

func best_score() -> int:
	return int(scores[0].get("score", 0)) if scores.size() > 0 else 0

func best_loop() -> int:
	var b := 0
	for s in scores:
		b = maxi(b, int(s.get("loop", 0)))
	return b

## Classement DYNAMIQUE agrégé et trié. scope = "friends" (toi + amis) ou "personal" (tes runs).
## Avec Steam présent, fusionne le classement en ligne (branche _merge_steam).
func leaderboard(scope: String) -> Array:
	var out: Array = []
	if scope == "personal":
		out = scores.duplicate(true)
	else:
		out.append({"name": player_name, "score": best_score(), "loop": best_loop(), "class": 0, "me": true})
		for c in friends:
			var f = friends[c]
			out.append({"name": str(f.get("name", c)), "score": int(f.get("score", 0)), "loop": int(f.get("loop", 0)), "class": int(f.get("class", 0)), "code": c})
	if steam_available():
		_merge_steam(scope, out)
	out.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	return out

func steam_available() -> bool:
	return NetManager.steam_available()

func _merge_steam(_scope: String, _out: Array) -> void:
	# TODO Steam : Steam.downloadLeaderboardEntries(...) -> fusionner ici (voir STEAM_INTEGRATION.md).
	# L'abstraction est déjà en place : le reste du jeu appelle leaderboard()/record_score()
	# sans savoir si la source est locale ou Steam.
	pass

# ------------------------------------------------------------------ persistance
func _load() -> void:
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, SOCIAL_PATH) != OK:
		return
	uid = int(c.get_value("id", "uid", 0))
	player_code = str(c.get_value("id", "code", ""))
	player_name = str(c.get_value("id", "name", ""))
	avatar = clampi(int(c.get_value("id", "avatar", 0)), 0, 6)
	var fr = c.get_value("data", "friends", {})
	friends = fr if fr is Dictionary else {}
	var sc = c.get_value("data", "scores", [])
	scores = sc if sc is Array else []

func _save() -> void:
	if GameData.sandbox:
		return   # script outil headless : classement/identité réels jamais réécrits
	var c := ConfigFile.new()
	c.set_value("id", "uid", uid)
	c.set_value("id", "code", player_code)
	c.set_value("id", "name", SafeCfg.cleaned(player_name))
	c.set_value("id", "avatar", avatar)
	c.set_value("data", "friends", SafeCfg.cleaned(friends))
	c.set_value("data", "scores", SafeCfg.cleaned(scores))
	c.save(SOCIAL_PATH)
