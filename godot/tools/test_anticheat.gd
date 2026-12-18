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

	# 3 bis. Zone de mêlée forgée (audit 2026-12-18) : ramenée à la taille légitime autour du joueur.
	_check("zone de mêlée légitime (marteau) gardée telle quelle", p._ac_melee_rect(Vector2(0, 0), Rect2(Vector2(-14, -64), Vector2(128, 128))) == Rect2(Vector2(-14, -64), Vector2(128, 128)))
	var huge: Rect2 = p._ac_melee_rect(Vector2(100, 100), Rect2(Vector2(-5000, -5000), Vector2(10000, 10000)))
	_check("zone géante ramenée à %d px autour du joueur" % int(p.AC_MELEE_SIDE), huge.size.x <= p.AC_MELEE_SIDE and huge.get_center().distance_to(Vector2(100, 100)) <= p.AC_MELEE_OFFSET + 0.1)
	var far: Rect2 = p._ac_melee_rect(Vector2(0, 0), Rect2(Vector2(900, 900), Vector2(40, 40)))
	_check("zone lointaine ramenée près du joueur", far.get_center().length() <= p.AC_MELEE_OFFSET + 0.1)
	_check("zone non finie neutralisée", p._ac_melee_rect(Vector2(0, 0), Rect2(Vector2(NAN, 0), Vector2(40, 40))).size.x <= p.AC_MELEE_SIDE)
	_check("zone forgée journalisée", _logs_after(gd, "melee_forged", func(): p._ac_melee_rect(Vector2.ZERO, Rect2(0, 0, 9999, 9999))))

	# Joueur honnête : au repos loin de l'origine, puis frappe et s'éloigne d'une esquive pendant le coup.
	var nmz = get_root().get_node("NetManager")
	var was_active: bool = nmz.active
	nmz.active = true
	nmz._budgets.clear()
	var h = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(h)
	await process_frame
	h._net_id = 9
	var hit := Rect2(Vector2(630, 480), Vector2(40, 40))
	_check("joueur au repos : aucune zone signalée", not _logs_after(gd, "melee_forged", func(): h._net_sync(Vector2(600, 500), false, 0, false, 0, Rect2())))
	_check("coup puis esquive : aucune zone signalée", not _logs_after(gd, "melee_forged", func():
		h._net_sync(Vector2(600, 500), false, 0, true, 1, hit, 10)
		h._net_sync(Vector2(380, 500), false, 0, true, 1, hit, 10)))
	_check("coup puis esquive : la zone reste où le coup est parti", h.melee_rect == hit)
	h._net_sync(Vector2(380, 500), false, 0, true, 1, Rect2(Vector2(300, 480), Vector2(40, 40)), 10)
	_check("zone déplacée pendant le même coup : ignorée", h.melee_rect == hit)
	_check("nouveau coup à zone géante : signalé", _logs_after(gd, "melee_forged", func(): h._net_sync(Vector2(380, 500), false, 0, true, 2, Rect2(0, 0, 9999, 9999), 10)))
	_check("nouveau coup à zone géante : borné", h.melee_rect.size.x <= h.AC_MELEE_SIDE)
	h.queue_free()
	nmz.active = was_active

	# 3 ter. Débit des demandes : coups et tirs en rafale bornés, l'hôte jamais limité.
	var nm = get_root().get_node("NetManager")
	nm._budgets.clear()
	var n_ok := 0
	for i in 200:                                  # 200 coups dans la même seconde
		if nm.net_budget(7, "swing", p.AC_SWING_RATE, p.AC_SWING_BURST, 10.0 + i * 0.005):
			n_ok += 1
	_check("rafale de 200 coups en 1 s -> au plus ~25 acceptés (%d)" % n_ok, n_ok <= int(p.AC_SWING_BURST + p.AC_SWING_RATE) + 1)
	nm._budgets.clear()
	n_ok = 0
	for i in 60:                                   # cadence légitime la plus rapide : 1 coup / 0,067 s
		if nm.net_budget(7, "swing", p.AC_SWING_RATE, p.AC_SWING_BURST, 20.0 + i * 0.067):
			n_ok += 1
	_check("cadence légitime maximale jamais refusée (%d / 60)" % n_ok, n_ok == 60)
	n_ok = 0
	for i in 5000:
		if nm.net_budget(1, "shot", nm.SHOT_RATE, nm.SHOT_BURST, 30.0):
			n_ok += 1
	_check("l'hôte n'est jamais limité", n_ok == 5000)
	nm._budgets.clear()
	_check("tir non fini refusé", nm.vet_shot(7, Vector2(NAN, 0), Vector2.RIGHT).is_empty())
	_check("tir sans direction refusé", nm.vet_shot(7, Vector2.ZERO, Vector2.ZERO).is_empty())
	var v: Array = nm.vet_shot(7, Vector2(5, 5), Vector2(3, 4))
	_check("tir normal accepté, direction normalisée", v.size() == 2 and is_equal_approx((v[1] as Vector2).length(), 1.0))
	n_ok = 0
	var t0 := Time.get_ticks_msec()
	for i in 2000:
		if not nm.vet_shot(7, Vector2.ZERO, Vector2.RIGHT).is_empty():
			n_ok += 1
	var cap: int = int(nm.SHOT_BURST + nm.SHOT_RATE * (Time.get_ticks_msec() - t0 + 1) / 1000.0) + 1   # réserve + débit du temps écoulé
	_check("inondation de 2 000 tirs -> au plus %d acceptés (%d)" % [cap, n_ok], n_ok <= cap and n_ok < 2000)
	nm.forget_budgets(7)
	_check("débit oublié au départ du joueur", not nm._budgets.keys().any(func(k): return String(k).begins_with("7:")))

	p.queue_free(); p2.queue_free()

	# 4. Journal DISQUE + rotation + limite de stockage (Phase 8/20).
	# Dossier temporaire : ce test effaçait auparavant le VRAI journal du joueur.
	gd.sec_log("sandbox_probe", 2, "x=0")
	_check("bac à sable : le vrai journal n'est jamais écrit", not FileAccess.get_file_as_string("user://security.log").contains("sandbox_probe"))
	gd.sec_file = OS.get_cache_dir().path_join("cotd_test_security.log")
	for f in [gd.sec_file, gd.sec_file_prev()]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	gd._sec_window = -1
	gd.sec_log("disk_test", 2, "x=1")
	_check("journal écrit sur disque", FileAccess.file_exists(gd.sec_file))
	var content := FileAccess.get_file_as_string(gd.sec_file)
	_check("la ligne disque contient l'événement", content.contains("disk_test") and content.contains("peer=2"))
	# Rotation : pré-remplir au-delà de la limite, puis un log doit basculer vers l'archive.
	var big := FileAccess.open(gd.sec_file, FileAccess.WRITE)
	big.store_string("A".repeat(gd.SEC_FILE_MAX + 10))
	big.close()
	gd.sec_log("rot_test", 2, "y=2")
	_check("rotation : archive .1 créée", FileAccess.file_exists(gd.sec_file_prev()))
	var cur := FileAccess.open(gd.sec_file, FileAccess.READ)
	_check("rotation : fichier courant réinitialisé (borné)", cur != null and cur.get_length() < gd.SEC_FILE_MAX)
	if cur != null: cur.close()
	# Nettoyage des fichiers de test.
	for i in 500:
		gd.sec_log("flood", 2, "i=%d" % i)
	var n_lines := FileAccess.get_file_as_string(gd.sec_file).split("\n").size()
	_check("inondation : au plus %d lignes par minute sur disque (%d), compteurs complets" % [gd.SEC_LINES_PER_MIN, n_lines],
		n_lines <= 2 * gd.SEC_LINES_PER_MIN + 2 and gd.sec_summary().counts["flood"] == 500)
	for f in [gd.sec_file, gd.sec_file_prev()]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)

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
