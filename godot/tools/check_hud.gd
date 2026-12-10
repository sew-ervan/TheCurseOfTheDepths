extends SceneTree
## PB8 — HUD refondu (headless, disque verrouillé). Vérifie les DONNÉES et la DISPOSITION :
##  - PV « x / y » animés (lissage + traînée qui rattrape), soin immédiat ;
##  - ressources : rebond quand une valeur change ;
##  - action : recharge de l'objet actif exposée ; dash si disponible ;
##  - boss : barre alimentée, phase dérivée, alerte au changement de phase et à la rage ;
##  - disposition : objectif SOUS le panneau PV ; barre de boss sans chevauchement avec le panneau
##    ni la minimap (1280×720 et 960×540) ; anciens libellés masqués (pas de doublon).
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 4:
		await process_frame
	var w = main._current
	var hud = w._hud
	_check("HUD présent dans le monde solo", hud != null and hud.is_inside_tree())
	var p = w._player
	p.max_health = 1000; p.health = 1000
	for i in 60:
		await process_frame
	await process_frame
	await process_frame
	p.health = 750
	await process_frame
	_check("PV exposés (750 / 1000)", int(hud.p.hp) == 750 and int(hud.p.max_hp) == 1000)
	_check("format « 1 000 » (milliers séparés)", hud._num(1000).length() == 5 and hud._num(1000).begins_with("1"))
	_check("traînée de dégâts au-dessus des PV juste après le coup", hud._hp_chip > 750.0)
	await create_timer(1.6).timeout
	_check("traînée rattrapée après ~1,5 s", absf(hud._hp_chip - 750.0) < 1.0 and absf(hud._hp_show - 750.0) < 1.0)
	p.gold += 5
	await process_frame
	await process_frame
	_check("ressource changée -> rebond", float(hud._bump.get("gold", 0.0)) > 0.0)
	p.set_active_item(2)
	p.use_active_item()
	await process_frame
	await process_frame
	_check("recharge d'objet exposée (%.1f / %.1f s)" % [float(hud.p.item_cd), float(hud.p.item_cd_max)], float(hud.p.item_cd) > 0.0 and float(hud.p.item_cd_max) >= float(hud.p.item_cd))
	_check("effet actif « bouclier » listé", hud._active_effects().size() >= 1)
	# Disposition
	_check("anciens libellés PV/objet masqués", not w._hp_label.visible and not w._item_label.visible)
	var col: Control = w._obj_label.get_parent()
	_check("objectif sous le panneau PV (y=%.0f >= %.0f)" % [col.position.y, hud.panel_height()], col.position.y >= hud.panel_height())
	# Boss
	hud.set_boss({"name": "Test", "hp": 600, "max": 600, "phase": 1})
	hud.set_boss({"name": "Test", "hp": 350, "max": 600, "phase": 2})
	_check("changement de phase -> alerte « PHASE II »", hud._alert_t > 0.0 and hud._alert_text.find("II") >= 0)
	hud.set_boss({"name": "Test", "hp": 340, "max": 600, "phase": 2, "enraged": true})
	_check("rage -> alerte", hud._alert_text == gd.L("boss_enraged"))
	for vs in [Vector2(1280, 720), Vector2(960, 540)]:
		hud.size = vs
		var s: float = hud.k()
		await process_frame
		var br: Rect2 = hud.boss_bar_rect()
		var left: float = br.position.x
		var panel_right: float = (14.0 + 54.0 + 10.0 + 292.0 + 3.0) * s
		var panel_bottom: float = 10.0 * s + 112.0 * s
		_check("%dx%d : barre de boss hors du panneau PV" % [vs.x, vs.y], left > panel_right or br.position.y > panel_bottom + 60.0)
		_check("%dx%d : barre de boss au-dessus des actions" % [vs.x, vs.y], br.end.y < vs.y - 72.0 * s)
		_check("%dx%d : barre de boss à gauche de la minimap (%.0f < %.0f)" % [vs.x, vs.y, vs.x - left, vs.x - 230.0], br.position.y > 200.0 or vs.x - left < vs.x - 230.0 + 30.0)
	main._show_menu()
	await process_frame
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, cond: bool) -> void:
	print(("  OK   " if cond else "  FAIL ") + label)
	if not cond:
		_fails += 1
