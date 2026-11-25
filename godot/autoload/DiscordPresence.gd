extends Node
## Rich Presence Discord via la passerelle Go locale (server/discord/).
## Le jeu ne peut pas parler à l'IPC Discord directement : il POSTe son état sur
## http://127.0.0.1:8077/presence et la passerelle le relaie à Discord.
##
## Dégradation PROPRE : si la passerelle n'est pas lancée, les requêtes localhost
## échouent en silence — aucun impact sur le jeu, le lancement n'est jamais bloqué.
## Pour afficher réellement : lancer `discord-presence --client-id <ID>` (voir README).
## Join/Spectate NON implémentés (non simulés) : exigent des secrets de session.

const ENDPOINT := "http://127.0.0.1:8077/presence"

var _http: HTTPRequest
var _last := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.timeout = 2.0

## Met à jour l'activité (details = ligne du haut, state = ligne du bas). Idempotent.
func set_presence(details: String, state := "") -> void:
	var key := details + "|" + state
	if key == _last:
		return                          # pas de changement -> on n'inonde pas la passerelle
	_last = key
	var body := {"details": details, "state": state,
		"large_image": "logo", "large_text": "The Curse of the Depths"}
	# Fire-and-forget : si la passerelle est absente, l'échec est silencieux.
	_http.request(ENDPOINT, PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST, JSON.stringify(body))
