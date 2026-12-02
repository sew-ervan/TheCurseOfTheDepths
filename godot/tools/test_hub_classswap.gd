extends SceneTree
## Phase 1 — Anti-SUPERPOSITION au changement de classe dans le hub.
## Simule des changements de classe RÉPÉTÉS sur UNE MÊME instance de joueur (comme le hub, qui
## re-skinne le joueur existant au lieu de le ré-instancier) et vérifie qu'il ne reste JAMAIS plus
## d'UNE anim HD enfant (le bug produisait une anim par changement, empilées).
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST changement de classe (anti-superposition) ===")
	var gd = get_root().get_node_or_null("GameData")
	if gd == null:
		_fail("GameData introuvable"); _done(); return
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	await process_frame
	await process_frame
	# Suite de changements : aller-retour entre toutes les classes + retours.
	var seq := [0, 1, 2, 3, 4, 5, 0, 2, 5, 1, 0]
	for ci in seq:
		gd.selected_class = ci
		p.call("_apply_class_stats")
		p.call("_setup_sprite")
		await process_frame
		await process_frame                      # laisse le queue_free de l'ancienne anim s'appliquer
		var n := _count_anims(p)
		_check("classe %d : <= 1 anim HD enfant (trouvé %d)" % [ci, n], n <= 1)
	# État final cohérent : soit 1 anim (HD) + Sprite masqué, soit 0 anim + Sprite visible.
	var final_n := _count_anims(p)
	var spr = p.get_node_or_null("Sprite")
	var spr_vis: bool = spr != null and spr.visible
	_check("état final cohérent (anim=%d, sprite_visible=%s)" % [final_n, spr_vis],
		(final_n == 1 and not spr_vis) or (final_n == 0 and spr_vis))
	p.queue_free()
	_done()

func _count_anims(p: Node) -> int:
	var n := 0
	for c in p.get_children():
		if c is AnimatedSprite2D:
			n += 1
	return n

func _check(label: String, ok: bool) -> void:
	if ok: print("  [OK]  %s" % label)
	else: _fail(label)

func _fail(label: String) -> void:
	print("  [FAIL] %s" % label); _fails += 1

func _done() -> void:
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()
