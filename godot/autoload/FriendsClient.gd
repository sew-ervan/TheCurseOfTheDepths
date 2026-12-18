extends Node
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet
## Client du SERVICE D'AMIS indépendant de Steam (voir server/friends/, Go).
## INERTE par défaut : tant qu'aucune URL de serveur n'est configurée, toutes les
## méthodes sont sans effet -> le jeu (et le multijoueur LAN existant) n'est pas affecté.
## Configure une URL (Réglages ou server_url=) pour activer les amis en ligne.
##
## Auth : le serveur délivre un code public (partageable) + un token secret (gardé ici,
## jamais affiché). Aucun mot de passe. Voir server/friends/README.md pour le déploiement.

signal state_updated(state)      # {me, friends[], incoming[], invites[]}
signal request_failed(what)

const CFG := "user://friends.cfg"

var server_url := ""             # ex. "http://127.0.0.1:8080" ; vide = désactivé
var token := ""
var my_code := ""
var my_name := ""
var last_state: Dictionary = {}

var _http: HTTPRequest
var _busy := false
var _hb := 0.0

func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	# Script outil (tests, captures) : l'identité réelle du joueur (adresse du service, jeton, code)
	# n'est ni lue ni utilisée. Sinon chaque test envoyait la présence « Menu » au vrai service, et
	# test_friends croyait l'inscription faite avant toute réponse (code déjà chargé du disque).
	if not GameData.sandbox:
		_load()

func enabled() -> bool:
	return server_url != "" and token != ""

## Battement de cœur de présence (appelé périodiquement par le jeu via set_activity).
func _process(delta: float) -> void:
	if not enabled():
		return
	_hb -= delta
	if _hb <= 0.0:
		_hb = 30.0
		_post("/presence", {"activity": _activity, "avatar": _avatar_id()}, Callable())

var _activity := "Menu"
func set_activity(a: String) -> void:
	_activity = a
	if enabled():
		_post("/presence", {"activity": a, "avatar": _avatar_id()}, Callable())

## Identifiant d'avatar choisi (source unique = Social). ENTIER borné 0..6 : jamais un chemin ni
## une URL -> aucun chargement arbitraire possible côté client, qui n'indexe que ses presets livrés.
func _avatar_id() -> int:
	return clampi(int(Social.avatar), 0, GameData.AVATAR_COUNT - 1) if Social else 0

## Pousse l'avatar courant (appelé quand le joueur change de photo de profil). Force le prochain
## battement à renvoyer la présence (qui lit Social.avatar à jour) -> fiable malgré le garde _busy
## d'une requête en cours, et de toute façon ré-envoyé périodiquement (auto-réparation reconnexion).
func push_avatar() -> void:
	if enabled():
		_hb = 0.0

# ------------------------------------------------------------------ API publique
## Configure l'URL du serveur ; la vide désactive les amis en ligne.
func set_server(url: String) -> void:
	server_url = url.strip_edges()
	_save()

## Crée un compte (code + token) avec un pseudo, puis rafraîchit l'état.
func register(name: String) -> void:
	if server_url == "":
		request_failed.emit("no_server")
		return
	_post("/register", {"name": name}, func(ok, data):
		if ok and data.has("token"):
			token = data["token"]; my_code = data.get("id", ""); my_name = data.get("name", name)
			_save(); refresh(); _hb = 0.0        # le prochain battement pousse l'avatar choisi
		else:
			request_failed.emit("register"))

func set_username(name: String) -> void:
	if not enabled(): return
	my_name = name
	_post("/username", {"name": name}, Callable()); _save()

func search(code: String, cb: Callable) -> void:
	if not enabled(): return
	_http_get("/search?code=" + code.uri_encode(), cb)

func add_friend(code: String) -> void:
	if not enabled(): return
	_post("/request", {"code": code}, func(_ok, _d): refresh())

func respond(code: String, accept: bool) -> void:
	if not enabled(): return
	_post("/respond", {"code": code, "accept": accept}, func(_ok, _d): refresh())

func remove_friend(code: String) -> void:
	if not enabled(): return
	_post("/remove", {"code": code}, func(_ok, _d): refresh())

func block(code: String) -> void:
	if not enabled(): return
	_post("/block", {"code": code}, func(_ok, _d): refresh())

func invite(code: String, join: String) -> void:
	if not enabled(): return
	_post("/invite", {"code": code, "join": join}, Callable())

## Récupère tout l'état (amis + présence + demandes + invitations) en un appel.
func refresh() -> void:
	if not enabled(): return
	_http_get("/state", func(ok, data):
		if ok:
			last_state = data
			state_updated.emit(data))

# ------------------------------------------------------------------ transport HTTP
func _headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "X-Token: " + token])

func _post(path: String, body: Dictionary, cb: Callable) -> void:
	if server_url == "" or _busy:
		return
	_busy = true
	var done := func(result, code, _h, bytes):
		_busy = false
		_deliver(cb, result, code, bytes)
	if not _http.request_completed.is_connected(done):
		_http.request_completed.connect(done, CONNECT_ONE_SHOT)
	var err := _http.request(server_url + path, _headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_busy = false
		request_failed.emit("net")

func _http_get(path: String, cb: Callable) -> void:
	if server_url == "" or _busy:
		return
	_busy = true
	var done := func(result, code, _h, bytes):
		_busy = false
		_deliver(cb, result, code, bytes)
	_http.request_completed.connect(done, CONNECT_ONE_SHOT)
	var err := _http.request(server_url + path, _headers(), HTTPClient.METHOD_GET)
	if err != OK:
		_busy = false
		request_failed.emit("net")

func _deliver(cb: Callable, result: int, code: int, bytes: PackedByteArray) -> void:
	var ok: bool = result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	var data: Dictionary = {}
	if bytes.size() > 0:
		var parsed = JSON.parse_string(bytes.get_string_from_utf8())
		if parsed is Dictionary:
			data = parsed
	if not ok and cb.is_null():
		request_failed.emit("http_%d" % code)
	if cb.is_valid():
		cb.call(ok, data)

# ------------------------------------------------------------------ persistance
func _save() -> void:
	if GameData.sandbox:
		return   # script outil headless : config amis réelle jamais réécrite
	var c := ConfigFile.new()
	c.set_value("friends", "server_url", server_url)
	c.set_value("friends", "token", token)
	c.set_value("friends", "code", my_code)
	c.set_value("friends", "name", SafeCfg.cleaned(my_name))
	c.save(CFG)

func _load() -> void:
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, CFG) != OK:
		return
	server_url = String(c.get_value("friends", "server_url", ""))
	token = String(c.get_value("friends", "token", ""))
	my_code = String(c.get_value("friends", "code", ""))
	my_name = String(c.get_value("friends", "name", ""))
