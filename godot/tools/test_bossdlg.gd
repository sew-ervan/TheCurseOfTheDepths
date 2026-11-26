extends SceneTree
func _initialize() -> void:
	var bd = get_root().get_node_or_null("BossDialogue")
	print("=== Dialogues de boss ===")
	var names = ["Gobelin","Liche","Reine","Golem","Aetherax","Createur","Ombre"]
	for b in range(7):
		var ph2 = bd.line(b, "phase2")
		var t1 = bd.line(b, "taunt")
		var t2 = bd.line(b, "taunt")
		var df = bd.line(b, "defeat")
		print("[%s] phase2: %s" % [names[b], ph2])
		print("        taunt1: %s" % t1)
		print("        taunt2: %s  (différent=%s)" % [t2, t1 != t2])
		print("        defeat: %s" % df)
	print("--- Réactions de classe ---")
	for c in range(6):
		print("  classe %d: %s" % [c, bd.class_line(c)])
	print("--- can_speak: %s puis %s (cooldown) ---" % [bd.can_speak(), bd.can_speak()])
	print("[VERDICT] catalogue chargé = %s" % (bd.LINES.size() == 7))
	quit()
