extends SceneTree
## Présence Discord : deux états envoyés coup sur coup ne se marchent pas dessus.
## Avant, le second envoi tombait pendant le premier (« HTTPRequest is processing a request ») et
## le dernier état était perdu. En script outil, la présence part vers une adresse où rien n'écoute, jamais
## vers la vraie passerelle : chaque envoi échoue vite, sans bloquer, et le statut Discord réel du joueur
## (si son jeu tourne en même temps) n'est pas touché. Le réglage Discord réel n'est pas lu non plus.
## Lancer : godot --headless --path . --script tools/check_discord.gd  -> « FAILS: 0 »
var fails := 0

func ck(what: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", what])
	if not ok:
		fails += 1

func _initialize() -> void:
	await process_frame
	var dp = get_root().get_node("DiscordPresence")
	ck("script outil : la vraie passerelle n'est jamais visée", "_endpoint" in dp and dp._endpoint != dp.ENDPOINT)
	ck("script outil : réglage Discord réel non lu, aucune passerelle lancée", not dp.enabled and dp.client_id == "" and dp._helper_pid == -1)
	var sent: Array = []
	dp._http.request_completed.connect(func(_r, _c, _h, _b): sent.append(dp._last))
	dp.set_presence("menu")
	dp.set_presence("donjon", "monde 1")
	ck("second état mis en attente pendant le premier envoi", dp._pending)
	var t := Time.get_ticks_msec()
	while (dp._pending or dp._http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED) and Time.get_ticks_msec() - t < 6000:
		await process_frame
	ck("état en attente envoyé une fois le premier terminé", not dp._pending and sent.size() == 2)
	ck("le dernier envoi porte le dernier état", sent.size() > 0 and sent[-1] == "donjon|monde 1")
	print("FAILS: %d" % fails)
	quit(fails)
