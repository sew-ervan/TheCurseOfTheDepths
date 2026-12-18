extends SceneTree
## PB7 — mode coop « Énigmes (salles croisées) » refondu, hôte SEUL (cas solo du mode, OG) :
##  - éléments dessinés (levier, herse, sceau) : plus AUCUN rectangle de couleur provisoire ;
##  - chaque herse porte la couleur et le nom du levier qui l'ouvre ;
##  - objectif dynamique : leviers -> sceau -> attente d'équipe ;
##  - herse : se relève (animée) puis disparaît ; collision coupée ;
##  - sceau occupé -> s'illumine ; tous sur le sceau -> boss lancé.
## (Le cas à 2 joueurs, réseau réel : check_next_puzzle / test_coop_drop.)
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.dev_run = true
	gd.loop_count = 0
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	_check("serveur ouvert (seul)", nm.host_game() == "")
	nm.set_coop_mode(1)
	await create_timer(0.3).timeout
	nm.start_game()
	var w = null
	for i in 300:
		await process_frame
		w = get_first_node_in_group("coop_world")
		if w and get_nodes_in_group("players").size() > 0:
			break
	_check("monde « énigmes » lancé avec 1 joueur", w != null and get_nodes_in_group("players").size() == 1)
	if w == null:
		return _end()
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await create_timer(0.3).timeout
	var rects := 0
	for c in w.get_children():
		if c is ColorRect:
			rects += 1
	_check("aucun ColorRect provisoire dans la salle (%d)" % rects, rects == 0)
	var pz = load("res://scripts/coop/PuzzleProps.gd")
	var ok_pairs := true
	for k in w._gates[0].size():
		var dep: int = w._dep_room(0, k)
		var gv = w._gates[0][k].visual
		var lv = w._levers[dep][k].visual
		ok_pairs = ok_pairs and gv.color == lv.color and gv.shape == lv.shape and gv.label == "" and lv.label == ""   # seul : couleur/rune, pas de nom
	_check("herse k = couleur/rune du levier qui l'ouvre (seul : sans étiquette de nom)", ok_pairs)
	_check("les 2 paires ont des couleurs distinctes", w._levers[0][0].visual.color != w._levers[0][1].visual.color)
	var p = get_nodes_in_group("players")[0]
	await process_frame
	_check("objectif : « tire tes leviers » (%s)" % w._obj_label.text, w._obj_label.text.find(gd.L("coop_obj_pull_self")) >= 0)
	w.request_pull_lever(0, 0)
	await create_timer(0.2).timeout
	_check("herse 0 ouverte : collision coupée", w._gates[0][0].open and w._gates[0][0].shape.disabled)
	_check("herse 0 : se relève (animation en cours, encore visible)", w._gates[0][0].visual.visible and w._gates[0][0].visual._lift > 0.0 and w._gates[0][0].visual._lift < 1.0)
	_check("herse 1 toujours fermée", not w._gates[0][1].open)
	w.request_pull_lever(0, 1)
	await create_timer(1.0).timeout
	_check("herse relevée -> masquée", not w._gates[0][0].visual.visible)
	await process_frame
	_check("objectif : « rejoins le sceau » (%s)" % w._obj_label.text, w._obj_label.text.find(gd.L("coop_obj_seal")) >= 0)
	var g: Rect2 = w._goals[0]
	w._boss_started = true                 # suspend le déclenchement : on observe d'abord le sceau
	p.global_position = g.get_center()
	await create_timer(0.3).timeout
	await process_frame
	_check("sceau occupé -> s'illumine", w._seals[0].occupied and w._seals[0]._glow > 0.0)
	w._boss_started = false
	for i in 30:
		await physics_frame
		if w._boss_started:
			break
	_check("joueur sur le sceau (équipe complète) -> boss lancé", w._boss_started)
	# Prime de victoire : la même qu'au donjon partagé (40 + 15 × monde), une seule fois.
	gd.loop_count = 9                      # monde 3 de la deuxième boucle : la prime suit le monde, pas la boucle
	var gold0: int = gd.meta_gold
	w.net_win()
	w.net_win()
	_check("victoire : +70 or au campement, une seule fois (%d)" % (gd.meta_gold - gold0), gd.meta_gold - gold0 == 70)
	w._won = false
	gold0 = gd.meta_gold
	w._bank_session()
	_check("défaite : aucune prime", gd.meta_gold == gold0)
	_end()

func _end() -> void:
	get_root().get_node("NetManager").leave()
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, cond: bool) -> void:
	print(("  OK   " if cond else "  FAIL ") + label)
	if not cond:
		_fails += 1
