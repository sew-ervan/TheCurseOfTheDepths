extends SceneTree
## #11 — Écran de fin DÉDIÉ « LA BOUCLE » (cycle-malédiction).
## Passe par le VRAI flux : Main._on_completed() au dernier monde d'un cycle NG+2 -> écran dédié.
## Vérifie : déclenchement (et PAS hors cycle-malédiction), contenu FR/EN, pied de page (cycle
## achevé), choix masqués puis révélés (séquence auto ET accélération), issues (Reflet / menu).
## Écritures disque bloquées (GameData.dev_run) : sauvegardes intactes.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST écran de fin « LA BOUCLE » (#11) ===")
	var before := _digest("user://meta.cfg")
	var real_lang = gd.language
	gd.language = gd.Language.FR
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.dev_begin()

	# --- Hors cycle-malédiction (NG+1, monde 7) : PAS l'écran dédié ---
	main._current = null
	gd.loop_count = 1 * gd.WORLD_COUNT + gd.WORLD_COUNT - 1
	main._on_completed()
	await process_frame
	_check("NG+1 : pas d'écran de fin dédié", not _is_ending(main._ui))

	# --- Cycle-malédiction (NG+2, monde 7 vaincu) : écran dédié ---
	main._current = null
	gd.nightmare_mode = false
	gd.loop_count = 2 * gd.WORLD_COUNT + gd.WORLD_COUNT - 1
	main._on_completed()
	await process_frame
	var scr = main._ui
	_check("NG+2 monde 7 : écran de fin dédié affiché", _is_ending(scr))
	if _is_ending(scr):
		_check("titre LA BOUCLE", scr.get_node("Root/Title").text == "LA BOUCLE")
		var lines: Array = scr._lines
		_check("6 lignes de texte", lines.size() == 6)
		_check("ligne 1 FR", lines[0].text == "Tu croyais descendre vers une fin.")
		_check("aucune ligne vide ni clé brute", lines.all(func(l): return l.text != "" and not l.text.begins_with("curse_end")))
		_check("pied de page : cycle NG+2 achevé", scr._footer.text.begins_with("Cycle NG+2 achevé"))
		_check("choix masqués au départ", not scr.choices_visible() and not scr._choices.visible)
		_check("texte encore caché au départ", lines[5].modulate.a < 0.5)
		_check("écran actif malgré la pause", scr.process_mode == Node.PROCESS_MODE_ALWAYS and paused)
		scr.skip()
		await process_frame
		_check("accélération : choix visibles", scr.choices_visible() and scr._choices.visible)
		_check("accélération : tout le texte affiché", lines.all(func(l): return l.modulate.a >= 0.99))
		_check("focus manette sur « Affronter ton reflet »", scr._choices.get_node("Face").has_focus())
		# Issue : affronter le Reflet.
		(scr._choices.get_node("Face") as Button).pressed.emit()
		await process_frame
		_check("choix Reflet -> affrontement nocturne", gd.nightmare_mode and main._current != null)

	# --- Séquence AUTOMATIQUE (sans appui) : les choix finissent par apparaître ---
	main._current = null
	gd.nightmare_mode = false
	gd.loop_count = 3 * gd.WORLD_COUNT + gd.WORLD_COUNT - 1
	main._on_completed()
	await process_frame
	var scr2 = main._ui
	_check("NG+3 : écran dédié aussi", _is_ending(scr2))
	if _is_ending(scr2):
		var t := create_timer(19.0, true)          # séquence ~17 s (temps réel, arbre en pause)
		await t.timeout
		_check("séquence auto : choix visibles", scr2.choices_visible())
		_check("séquence auto : dernière ligne affichée", scr2._lines[5].modulate.a >= 0.99)
		(scr2._choices.get_node("Menu") as Button).pressed.emit()
		await process_frame
		_check("choix Menu -> menu principal (run DEV close)", main._state == 0 and not gd.dev_run)

	# --- Anglais ---
	gd.dev_begin()
	gd.language = gd.Language.EN
	gd.loop_count = 3 * gd.WORLD_COUNT
	main._show_curse_ending()
	await process_frame
	var scr3 = main._ui
	_check("EN : titre THE LOOP", _is_ending(scr3) and scr3.get_node("Root/Title").text == "THE LOOP")
	_check("EN : ligne 6", _is_ending(scr3) and scr3._lines[5].text.begins_with("Your reflection awaits."))
	_check("EN : bouton", _is_ending(scr3) and scr3._choices.get_node("Face").text == "Face your reflection")
	main._show_menu()
	await process_frame

	gd.language = real_lang
	_check("meta.cfg inchangé", _digest("user://meta.cfg") == before)
	main.queue_free()
	print("FAILS: %d" % _fails)
	quit(1 if _fails > 0 else 0)

func _is_ending(n) -> bool:
	return n != null and is_instance_valid(n) and n.has_method("skip") and n.has_signal("choice")

func _digest(path: String) -> String:
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else "<absent>"

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  OK   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
