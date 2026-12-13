extends SceneTree
## Effets de salle : réellement appliqués, retirés à la fin (nettoyage, durée, changement de monde).
var fails := 0
func ck(n: String, ok: bool) -> void:
	print(("  ok " if ok else "  KO ") + n)
	if not ok: fails += 1
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.selected_class = 0
	var fx = gd.rfx
	for ev in gd.ROOM_EVENTS:
		ck("effet defini : " + ev, fx.TABLE.has(ev) and gd.event_label(ev) != "")
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	await process_frame
	var base: float = p.eff_damage()
	fx.begin("fury");  ck("fureur +25 %", is_equal_approx(p.eff_damage(), base * 1.25))
	fx.begin("weak");  ck("affaiblissement -20 %", is_equal_approx(p.eff_damage(), base * 0.8))
	fx.end();          ck("retire : degats normaux", is_equal_approx(p.eff_damage(), base))
	p._attack_t = 0.0; p.attack(Vector2(500, 0)); var cd0: float = p._attack_t
	fx.begin("focus"); p._attack_t = 0.0; p.attack(Vector2(500, 0))
	ck("clarte : cadence -30 %", is_equal_approx(p._attack_t, cd0 * 0.7))
	fx.begin("wither"); p.health = 50; p.heal(20); ck("fletrissure : soin 20 -> 8", p.health == 58)
	p.armor = 0; p._attack_t = 0.0; p.is_attacking = false
	fx.begin("ward"); p.health = p.max_health; p._invincible_t = 0.0; p.take_damage(40, Vector2.ZERO)
	ck("sanctuaire : 40 -> 30", p.health == p.max_health - 30)      # vie pleine : sous 40 %, le passif du Guerrier réduit aussi
	p.relics.erase("greed"); p.relics.erase("greed")      # tirage de départ : « Bourse du Gredin » ajoute +50 %
	fx.begin("gilded"); var g0: int = p.gold; p.add_gold(10); ck("salle doree : or x2 (gain %d, présage %s, reliques %s)" % [p.gold - g0, gd.omen_gold_mult(), p.relics], p.gold - g0 == int(10 * gd.omen_gold_mult() * 2.0))
	fx.begin("spring"); p.health = 50
	for i in 20: fx.tick(0.1, p)
	ck("source vive : +4 PV en 2 s", p.health == 54)
	fx.begin("embers")
	var hz := 0
	for i in 100:
		if fx.tick(0.1, p): hz += 1
	ck("braises : zones periodiques", hz == 2)
	fx.begin("lore")
	for i in 260: fx.tick(0.1, p)
	ck("temporaire : expire apres 25 s", not fx.active())
	for pair in [["", "stone"]]:
		fx.end()
		var e0 = load("res://scenes/enemies/Enemy.tscn").instantiate(); get_root().add_child(e0)
		fx.begin("stone")
		var e1 = load("res://scenes/enemies/Enemy.tscn").instantiate(); get_root().add_child(e1)
		ck("chair de pierre : PV x1,4", absf(e1.max_health - e0.max_health * 1.4) <= 1.0)
	ck("salle nettoyee = aucun effet", fx.of_room({"type": 0, "event": "fury", "cleared": true}) == "")
	ck("salle maudite = fletrissure", fx.of_room({"type": 6}) == "wither")
	# monde réel : effet lancé à l'entrée, coupé au nettoyage
	fx.end()
	var main = load("res://scenes/Main.tscn").instantiate(); get_root().add_child(main)
	await create_timer(0.5).timeout
	main._start_dungeon()
	var w = main._current
	for r in w._world:
		if int(r.type) == 0:
			r["event"] = "fury"
			w._load_room(Vector2i(r.gx, r.gy), Vector2(900, 800)); break
	ck("effet actif a l'entree", fx.id == "fury")
	for c in w._room.get_children():
		if c.is_in_group("enemies"): c.free()
	w._room._check_cleared()
	ck("effet coupe au nettoyage", not fx.active())
	fx.begin("fury"); main._clear_current(); ck("coupe au changement de monde", not fx.active())
	print("FAILS: ", fails)
	quit()
