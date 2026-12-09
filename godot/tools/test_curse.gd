extends SceneTree
## Test #11 (approfondi) : corruption des salles + prédation + bannière escaladée + issue finale.
var _fails := 0

class StubTarget extends Node2D:
	var healed := 0
	func heal(a: int) -> void:
		healed += a

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST cycle-malédiction approfondi (#11) ===")

	# --- Gating du cycle (tier NG+ >= 2) ---
	gd.loop_count = 0
	_check("tier 0 : pas cycle-malédiction", not gd.is_curse_cycle())
	gd.loop_count = gd.WORLD_COUNT          # tier 1
	_check("tier 1 : pas cycle-malédiction", not gd.is_curse_cycle())
	gd.loop_count = gd.WORLD_COUNT * 2      # tier 2
	_check("tier 2 : cycle-malédiction actif", gd.is_curse_cycle())

	# --- Corruption : bornée, monotone, et INERTE hors cycle ---
	gd.reset_run_stats()
	_check("corruption initiale = 0", gd.curse_corruption() == 0.0)
	gd.loop_count = 0                       # hors cycle
	gd.add_curse_taint(10)
	_check("add_curse_taint inerte hors cycle", gd.curse_taint == 0)
	gd.loop_count = gd.WORLD_COUNT * 2       # dans le cycle
	gd.add_curse_taint(10)
	var c1 = gd.curse_corruption()
	gd.add_curse_taint(10)
	var c2 = gd.curse_corruption()
	_check("corruption monte avec le taint (%.2f < %.2f)" % [c1, c2], c2 > c1)
	gd.curse_taint = 99999
	_check("corruption plafonnée à 1.0", gd.curse_corruption() == 1.0)

	# --- Ambiance corrompue : plus sombre et plus violacée quand la corruption monte ---
	gd.curse_taint = 0
	var a0 = gd.curse_ambient(Color.WHITE)
	gd.curse_taint = int(gd.CURSE_TAINT_FULL)
	var a1 = gd.curse_ambient(Color.WHITE)
	_check("ambiance plus sombre à forte corruption", a1.v < a0.v)
	_check("ambiance violacée (b>g et r>g)", a1.b > a1.g and a1.r > a1.g)

	# --- Bannière de révélation : le sous-texte ENFLE monde après monde ---
	var b0 = gd.curse_banner(0)
	var b6 = gd.curse_banner(6)
	_check("bannière contient la révélation", b0.contains(gd.L("curse_reveal")))
	_check("sous-texte escalade (monde 0 != monde 6)", b0 != b6)

	# --- Prédation : la malédiction DÉVORE la créature rattrapée ---
	gd.curse_taint = 0
	var scene := load("res://scenes/enemies/Enemy.tscn")
	var e = scene.instantiate()
	get_root().add_child(e)
	await process_frame
	var st := StubTarget.new()
	get_root().add_child(st)
	st.global_position = Vector2(10, 0)
	e.global_position = Vector2.ZERO
	e.target = st
	var taint_before: int = gd.curse_taint
	e._consume_by_curse()
	await process_frame
	_check("prédation : créature retirée (free)", not is_instance_valid(e))
	_check("prédation : joueur soigné (+2)", st.healed == 2)
	_check("prédation : corruption +1", gd.curse_taint == taint_before + 1)
	st.free()

	# --- Issue finale : marque le succès secret ---
	gd.mark_curse_ending()
	_check("issue finale : curse_ending_seen marqué", int(gd.meta_stats.get("curse_ending_seen", 0)) == 1)
	_check("issue finale : texte de clôture non vide", gd.curse_ending_lines().size() > 0 and gd.curse_ending_lines()[0] != "")

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
