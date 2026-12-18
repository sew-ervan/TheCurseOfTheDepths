extends Node
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet
## Rich Presence Discord via la passerelle Go locale (server/discord/).
## Le jeu POSTe son état sur http://127.0.0.1:8077/presence ; la passerelle le relaie
## à Discord. Configuration CENTRALISÉE dans user://discord.cfg (aucune fausse valeur
## dans le dépôt). Si activé + Client ID fourni, la passerelle est lancée AVEC le jeu
## et arrêtée proprement à la fermeture. Dégradation propre si Discord/passerelle absent :
## le lancement du jeu n'est JAMAIS bloqué.
##
## Join/Spectate : NON implémentés (non simulés). Ils exigent des « secrets » de session
## et des callbacks Discord ; prérequis documentés dans server/discord/README.md.

const CFG := "user://discord.cfg"
const ENDPOINT := "http://127.0.0.1:8077/presence"
## Script outil (tests, captures) : port 9 (« discard » : rien n'y écoute d'ordinaire, et le service de ce nom
## jette tout). Sinon un test lancé pendant que
## le joueur joue changeait son statut Discord réel, et l'état faux restait affiché : le jeu ne renvoie
## le sien qu'au changement suivant.
const SANDBOX_ENDPOINT := "http://127.0.0.1:9/presence"

var enabled := false
var client_id := ""              # Application (Client) ID Discord — fourni par le développeur
var helper_path := ""            # chemin de discord-presence(.exe) ; vide = auto (à côté du jeu)

var _http: HTTPRequest
var _last := ""
var _last_body := {}
var _helper_pid := -1
var _pending := false            # un état attend la fin de l'envoi en cours
var _session_start := 0
var _endpoint := ENDPOINT

func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.timeout = 2.0
	_http.request_completed.connect(_on_sent)
	_session_start = int(Time.get_unix_time_from_system())
	# Script outil : ni le réglage Discord réel (Client ID, passerelle à lancer) ni la vraie passerelle.
	if GameData.sandbox:
		_endpoint = SANDBOX_ENDPOINT
		return
	_load()
	if enabled and client_id != "" and not GameData.is_mobile():   # pas de processus externe sur mobile
		_launch_helper()

func _load() -> void:
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, CFG) != OK:
		return
	enabled = bool(c.get_value("discord", "enabled", false))
	client_id = String(c.get_value("discord", "client_id", ""))
	helper_path = String(c.get_value("discord", "helper_path", ""))

func _save() -> void:
	if GameData.sandbox:
		return   # script outil headless : réglage Discord réel jamais réécrit
	var c := ConfigFile.new()
	c.set_value("discord", "enabled", enabled)
	c.set_value("discord", "client_id", client_id)
	c.set_value("discord", "helper_path", helper_path)
	c.save(CFG)

## Configuration depuis le jeu (sans fausse valeur par défaut).
func configure(p_enabled: bool, p_client_id: String, p_helper := "") -> void:
	enabled = p_enabled
	client_id = p_client_id.strip_edges()
	helper_path = p_helper.strip_edges()
	_save()

## Emplacement de la passerelle : configuré, sinon à côté de l'exécutable du jeu.
func _resolve_helper() -> String:
	var exe := "discord-presence.exe" if OS.get_name() == "Windows" else "discord-presence"
	# Seule la passerelle peut être lancée : un fichier de réglages recopié ne doit pas désigner un autre programme.
	if helper_path.get_file() == exe and FileAccess.file_exists(helper_path):
		return helper_path
	var beside := OS.get_executable_path().get_base_dir().path_join(exe)
	if FileAccess.file_exists(beside):
		return beside
	return ""

## Lance la passerelle Go avec le Client ID (non bloquant). Ne fait rien si introuvable.
func _launch_helper() -> void:
	var path := _resolve_helper()
	if path == "":
		push_warning("[Discord] passerelle introuvable (voir server/discord/README.md)")
		return
	_helper_pid = OS.create_process(path, ["--client-id", client_id])
	# Re-poste l'état courant une fois la passerelle probablement prête.
	var tmr := get_tree().create_timer(1.5)
	tmr.timeout.connect(func(): if _last_body.size() > 0: _send(_last_body))

## Arrêt propre de la passerelle à la fermeture du jeu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_stop_helper()

func _exit_tree() -> void:
	_stop_helper()

func _stop_helper() -> void:
	if _helper_pid > 0:
		OS.kill(_helper_pid)
		_helper_pid = -1

## Met à jour l'activité (details = ligne du haut, state = ligne du bas). Idempotent.
func set_presence(details: String, state := "") -> void:
	var key := details + "|" + state
	if key == _last:
		return
	_last = key
	_last_body = {"details": details, "state": state,
		"large_image": "logo", "large_text": "The Curse of the Depths",
		"start_ts": _session_start}       # durée de session (affichée par Discord)
	_send(_last_body)

func _send(body: Dictionary) -> void:
	# Un seul envoi à la fois : un second request() pendant le premier serait refusé (ERR_BUSY) et l'état
	# perdu, Discord affichant alors un écran déjà quitté. On garde le dernier état pour la fin de l'envoi.
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_pending = true
		return
	# Fire-and-forget : si la passerelle est absente, l'échec est silencieux (jamais bloquant).
	_http.request(_endpoint, PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST, JSON.stringify(body))

func _on_sent(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _pending:
		_pending = false
		_send(_last_body)                  # toujours le plus récent, pas chaque état intermédiaire
