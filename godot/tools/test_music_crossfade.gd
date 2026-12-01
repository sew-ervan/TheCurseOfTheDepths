extends SceneTree
## Fondu enchaîné musical : démarrage à froid (direct), transition (croisement : nouveau lecteur
## monte, ancien descend), et « déjà en cours » (pas de redémarrage). Deux lecteurs distincts
## sur le bus Music.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	print("=== TEST fondu enchaîné musique ===")
	var MENU := "res://assets/sounds/music_menu.ogg"
	var W0 := "res://assets/audio/music/amb_cavern.ogg"
	var W1 := "res://assets/audio/music/amb_hell.ogg"

	var a = GameData.get("_music_a"); var b = GameData.get("_music_b")
	_check("deux lecteurs distincts", a != null and b != null and a != b)
	_check("lecteurs sur le bus Music", a.bus == "Music" and b.bus == "Music")
	_check("lecteurs ALWAYS (fondu pendant pause)", a.process_mode == Node.PROCESS_MODE_ALWAYS)

	# 1. Démarrage à froid : la 1re piste joue directement (pas de silence prolongé).
	GameData.play_music(MENU)
	await process_frame
	var cur1 = GameData.get("_music_cur")
	_check("à froid : piste courante = menu", GameData._current_music == MENU)
	_check("à froid : lecteur actif joue à plein volume (~0 dB)", cur1.playing and absf(cur1.volume_db) < 0.5)

	# 2. Transition : nouvelle piste -> croisement (nouveau lecteur monte depuis le silence).
	GameData.play_music(W0, "", true, 1.2)
	await process_frame
	var cur2 = GameData.get("_music_cur")
	_check("transition : piste courante = W0", GameData._current_music == W0)
	_check("transition : lecteur actif a CHANGÉ (croisement)", cur2 != cur1)
	_check("transition : les DEUX lecteurs jouent pendant le fondu", a.playing and b.playing)
	_check("transition : nouveau lecteur démarre bas (monte)", cur2.volume_db < -1.0)
	_check("transition : ancien lecteur encore audible (descend)", cur1.playing)
	_check("transition : un fondu est actif", GameData.get("_music_fade_tw") != null and GameData._music_fade_tw.is_valid())

	# 3. Déjà en cours : rejouer la même piste ne relance rien.
	var curBefore = GameData.get("_music_cur")
	GameData.play_music(W0)
	await process_frame
	_check("déjà en cours : pas de changement de lecteur", GameData.get("_music_cur") == curBefore)
	_check("déjà en cours : piste inchangée", GameData._current_music == W0)

	# 4. Changement rapide : enchaîner une 3e piste reprend le fondu sans empiler.
	GameData.play_music(W1, "", true, 0.8)
	await process_frame
	_check("changement rapide : piste courante = W1", GameData._current_music == W1)

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
