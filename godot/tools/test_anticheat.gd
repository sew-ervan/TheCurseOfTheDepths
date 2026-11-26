extends SceneTree
## Test du système ANTI-TRICHE / journal de sécurité (Phase 3). Vérifie les primitives de
## détection + journalisation côté hôte, SANS réseau (impossible en headless mono-poste) :
##   1. Journal borné (tampon circulaire) + compteurs + score de suspicion par peer.
##   2. Détection de coup de mêlée forgé (sdmg absurde) via Player._ac_check.
##   3. Détection de vitesse impossible SOUTENUE (5 syncs consécutifs) + anti faux positif
##      (un pic isolé n'est PAS signalé).
## La synchro réseau réelle (clamp appliqué par l'hôte à un client modifié) reste à tester sur 2 machines.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST anti-triche / journal de sécurité ===")

	# 1. Journal borné + compteurs.
	gd._sec_events.clear(); gd._sec_counts.clear(); gd._sec_peer_strikes.clear()
	for i in 250:
		gd.sec_log("spam_test", 2, "i=%d" % i)
	_check("journal borné à SEC_LOG_MAX (250 ajouts -> <= %d)" % gd.SEC_LOG_MAX, gd._sec_events.size() <= gd.SEC_LOG_MAX)
	_check("compteur cumulé exact (250)", int(gd._sec_counts.get("spam_test", 0)) == 250)
	_check("score de suspicion du peer 2 cumulé (250)", gd.sec_peer_score(2) == 250)
	_check("signalement manuel journalisé", _logs_after(gd, "player_reported", func(): gd.sec_report_player(2, "test")))

	# 2. Coup de mêlée forgé (sdmg absurde) détecté.
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	await process_frame
	p._net_id = 3
	_check("coup forgé (sdmg 99999) journalisé", _logs_after(gd, "swing_forged", func(): p._ac_check(Vector2.ZERO, 99999, 0.0)))
	_check("coup légitime (sdmg 300) NON signalé", not _logs_after(gd, "swing_forged", func(): p._ac_check(Vector2(10, 0), 300, 0.1)))

	# 3. Vitesse impossible SOUTENUE : 5 sauts consécutifs énormes -> 1 anomalie ; pic isolé -> rien.
	# Réinitialise l'état de suivi du joueur.
	p._ac_last_t = 0.0; p._ac_move_strikes = 0
	var before: int = int(gd._sec_counts.get("speed_anomaly", 0))
	var t := 0.0
	var posx := 0.0
	for i in 6:                      # 6 syncs espacés de 0.1 s avec un bond de 5000 px (=> 50000 px/s)
		t += 0.1
		posx += 5000.0
		p._ac_check(Vector2(posx, 0), 0, t)
	_check("vitesse impossible SOUTENUE signalée", int(gd._sec_counts.get("speed_anomaly", 0)) > before)

	# Pic ISOLÉ (un seul grand bond, puis déplacement normal) -> PAS d'anomalie.
	var p2 = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p2)
	await process_frame
	p2._net_id = 4
	var before2: int = int(gd._sec_counts.get("speed_anomaly", 0))
	p2._ac_check(Vector2(0, 0), 0, 1.0)
	p2._ac_check(Vector2(9000, 0), 0, 1.1)     # 1 seul téléport (ex. porte) -> toléré
	p2._ac_check(Vector2(9050, 0), 0, 1.2)
	p2._ac_check(Vector2(9100, 0), 0, 1.3)
	_check("pic isolé (téléport de porte) NON signalé (anti faux positif)", int(gd._sec_counts.get("speed_anomaly", 0)) == before2)

	p.queue_free(); p2.queue_free()

	# 4. Journal DISQUE + rotation + limite de stockage (Phase 8/20).
	var dir := DirAccess.open("user://")
	if dir.file_exists("security.log"): dir.remove("security.log")
	if dir.file_exists("security.log.1"): dir.remove("security.log.1")
	gd.sec_log("disk_test", 2, "x=1")
	_check("journal écrit sur disque", FileAccess.file_exists(gd.SEC_FILE))
	var content := FileAccess.get_file_as_string(gd.SEC_FILE)
	_check("la ligne disque contient l'événement", content.contains("disk_test") and content.contains("peer=2"))
	# Rotation : pré-remplir au-delà de la limite, puis un log doit basculer vers l'archive.
	var big := FileAccess.open(gd.SEC_FILE, FileAccess.WRITE)
	big.store_string("A".repeat(gd.SEC_FILE_MAX + 10))
	big.close()
	gd.sec_log("rot_test", 2, "y=2")
	_check("rotation : archive .1 créée", FileAccess.file_exists(gd.SEC_FILE_PREV))
	var cur := FileAccess.open(gd.SEC_FILE, FileAccess.READ)
	_check("rotation : fichier courant réinitialisé (borné)", cur != null and cur.get_length() < gd.SEC_FILE_MAX)
	if cur != null: cur.close()
	# Nettoyage des fichiers de test.
	if dir.file_exists("security.log"): dir.remove("security.log")
	if dir.file_exists("security.log.1"): dir.remove("security.log.1")

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

## Vrai si `action` ajoute au moins un événement de type `ev` au journal.
func _logs_after(gd, ev: String, action: Callable) -> bool:
	var before: int = int(gd._sec_counts.get(ev, 0))
	action.call()
	return int(gd._sec_counts.get(ev, 0)) > before

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
