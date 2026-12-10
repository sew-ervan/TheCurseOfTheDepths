extends RefCounted
## PB4 — Animations des BOMBES et des EXPLOSIONS (rendu 2D OG ; la couche NEXT lit les mêmes données).
##
## Cycle complet d'une bombe posée, piloté par sa mèche (`fuse`, en secondes) — l'état de jeu reste
## dans Room (`_bombs_active`) : ce module ne fait QUE du visuel, il ne retarde jamais les dégâts.
##   1. POSE      : la bombe tombe et rebondit (0,2 s), petite ombre portée.
##   2. ATTENTE   : la mèche se consume (longueur proportionnelle au temps restant), étincelles.
##   3. ALERTE    : < PRE_WARN s : clignotement rouge accéléré, la bombe gonfle, et le CERCLE DE
##                  DANGER s'affiche au RAYON EXACT des dégâts (+ cercle intérieur = zone où le
##                  poseur se blesse) -> la zone lue à l'écran = la hitbox.
##   4. EXPLOSION : `explode()` le même frame que les dégâts : éclair, anneau de choc qui s'étend
##                  jusqu'au rayon, particules selon le TYPE, débris, trace de brûlure au sol.
##   5. DISPARITION : tout s'efface en fondu puis se libère tout seul (aucun nœud orphelin).
##
## Types (`kind`) : "bomb" (bombe du joueur : feu orange + fumée), "volatile" (ennemi à affixe
## explosif : éclats rouge sang), "curse" (malédiction : flammes violettes). Même rendu solo et coop
## (en coop, l'hôte diffuse la détonation par RPC et chaque poste joue cette animation).

const PRE_WARN := 0.6

const KINDS := {
	"bomb":     {"core": Color(1.0, 0.78, 0.35), "fire": Color(1.0, 0.5, 0.15), "smoke": Color(0.22, 0.2, 0.2, 0.7), "ring": Color(1.0, 0.65, 0.3)},
	"volatile": {"core": Color(1.0, 0.6, 0.5),   "fire": Color(0.9, 0.18, 0.15), "smoke": Color(0.25, 0.1, 0.1, 0.65), "ring": Color(1.0, 0.35, 0.3)},
	"curse":    {"core": Color(0.9, 0.7, 1.0),   "fire": Color(0.6, 0.25, 0.95), "smoke": Color(0.18, 0.1, 0.25, 0.7), "ring": Color(0.75, 0.45, 1.0)},
}

static func colors(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS["bomb"])

## Crée le visuel d'une bombe posée (à libérer par l'appelant à la détonation).
static func make_bomb(parent: Node, pos: Vector2, fuse_total: float, radius: float) -> Node2D:
	var b := BombVisual.new()
	b.fuse_total = fuse_total
	b.fuse = fuse_total
	b.radius = radius
	b.position = pos
	b.z_index = 5
	parent.add_child(b)
	return b

## Détonation : purement visuelle, appelée dans le MÊME frame que l'application des dégâts.
static func explode(parent: Node, pos: Vector2, radius: float, kind := "bomb") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var gd = parent.get_node_or_null("/root/GameData")
	var col := colors(kind)
	var ps: float = gd.particle_scale() if gd else 1.0
	# Éclair central (lumière additive) — ampleur liée au rayon.
	var flash := Sprite2D.new()
	flash.texture = gd.light_texture() if gd else null
	flash.position = pos
	flash.z_index = 40
	flash.modulate = Color(col.core.r, col.core.g, col.core.b, 0.95)
	var fs := radius / 110.0
	flash.scale = Vector2(fs, fs) * 0.6
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash.material = mat
	parent.add_child(flash)
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector2(fs, fs) * 1.25, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(flash, "modulate:a", 0.0, 0.42).set_delay(0.06)
	tw.chain().tween_callback(flash.queue_free)
	# Anneau de choc : s'étend jusqu'au RAYON EXACT des dégâts.
	var ring := BlastRing.new()
	ring.position = pos
	ring.radius = radius
	ring.color = col.ring
	ring.z_index = 39
	parent.add_child(ring)
	# Gerbe de feu (rapide) + braises.
	parent.add_child(_burst(pos, int(34 * ps), col.fire, 0.45, 160.0, radius * 1.9, 4.0, 8.0))
	parent.add_child(_burst(pos, int(16 * ps), col.core, 0.7, 60.0, radius * 1.2, 2.0, 3.5))
	# Fumée lente qui monte et s'étale.
	var smoke := _burst(pos, int(14 * ps), col.smoke, 1.3, 20.0, 90.0, 10.0, 18.0)
	smoke.gravity = Vector2(0, -40)
	smoke.z_index = 38
	parent.add_child(smoke)
	# Débris (pierre) projetés, retombent.
	var debris := _burst(pos, int(10 * ps), Color(0.32, 0.28, 0.26), 0.8, 150.0, 340.0, 3.0, 5.0)
	debris.gravity = Vector2(0, 520)
	parent.add_child(debris)
	# Trace de brûlure au sol (disparaît en fondu).
	var scorch := Scorch.new()
	scorch.position = pos
	scorch.radius = radius * 0.42
	scorch.tint = col.fire
	scorch.z_index = -5
	parent.add_child(scorch)
	if gd:
		gd.note_blast(pos, radius, kind)            # couche NEXT : boule de feu au bon rayon
		gd.spawn_shockwave(parent, pos, false)       # distorsion écran (OG)

static func _burst(pos: Vector2, amount: int, color: Color, life: float, vmin: float, vmax: float,
		smin: float, smax: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.explosiveness = 1.0
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.damping_min = vmax * 1.1
	p.damping_max = vmax * 1.6
	p.gravity = Vector2.ZERO
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r * 0.5, color.g * 0.5, color.b * 0.5, 0.0))
	p.color_ramp = grad
	p.z_index = 41
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

# ------------------------------------------------------------------ bombe posée
class BombVisual extends Node2D:
	var fuse := 1.6
	var fuse_total := 1.6
	var radius := 240.0
	var _age := 0.0
	var _sparks: CPUParticles2D

	func _ready() -> void:
		_sparks = CPUParticles2D.new()
		_sparks.amount = 10
		_sparks.lifetime = 0.35
		_sparks.spread = 60.0
		_sparks.direction = Vector2(0.4, -1)
		_sparks.initial_velocity_min = 30.0
		_sparks.initial_velocity_max = 80.0
		_sparks.gravity = Vector2(0, 160)
		_sparks.scale_amount_min = 1.5
		_sparks.scale_amount_max = 2.5
		_sparks.color = Color(1.0, 0.75, 0.3)
		_sparks.z_index = 1
		add_child(_sparks)

	func set_fuse(f: float) -> void:
		fuse = f

	func _process(delta: float) -> void:
		_age += delta
		var tip := _fuse_tip()
		if _sparks:
			_sparks.position = tip
			_sparks.speed_scale = 1.0 if fuse > PRE_WARN else 1.8   # la mèche crépite plus fort à la fin
		queue_redraw()

	func _fuse_tip() -> Vector2:
		var k := clampf(fuse / maxf(0.01, fuse_total), 0.0, 1.0)
		return Vector2(6, -22) + Vector2(10, -14) * k

	func _draw() -> void:
		# 1. pose : chute + rebond (0,2 s)
		var drop := clampf(_age / 0.2, 0.0, 1.0)
		var bounce := sin(drop * PI) * (1.0 - drop) * 14.0
		var land := 1.0 - pow(1.0 - drop, 3.0)
		var y_off := -(1.0 - land) * 26.0 - bounce
		var warn := fuse < PRE_WARN
		var w := clampf((PRE_WARN - fuse) / PRE_WARN, 0.0, 1.0)
		var swell := 1.0 + 0.18 * w + (0.05 * sin(_age * 40.0) if warn else 0.03 * sin(_age * 6.0))
		# écrasement bref à l'impact (fin de la chute)
		var imp := clampf(1.0 - absf(_age - 0.2) / 0.08, 0.0, 1.0)
		var squash := Vector2(1.0 + 0.16 * imp, 1.0 - 0.16 * imp)
		# 3. alerte : cercle de danger au RAYON EXACT + cercle intérieur (zone qui blesse le poseur)
		if warn:
			var a := 0.25 + 0.35 * w
			var pulse := 0.5 + 0.5 * sin(_age * 26.0)
			draw_circle(Vector2.ZERO, radius, Color(1.0, 0.2, 0.15, 0.05 + 0.07 * w))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(1.0, 0.3, 0.2, a + 0.25 * pulse), 3.0, true)
			draw_arc(Vector2.ZERO, radius * 0.5, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, a * 0.8), 2.0, true)
			# rétrécissement vers le centre = compte à rebours
			draw_arc(Vector2.ZERO, radius * (1.0 - w) + 6.0, 0.0, TAU, 64, Color(1.0, 0.5, 0.3, 0.35), 2.0, true)
		elif fuse < fuse_total:
			# attente : rappel discret du rayon (pointillés)
			for i in 24:
				var a0 := TAU * float(i) / 24.0 + _age * 0.4
				draw_arc(Vector2.ZERO, radius, a0, a0 + TAU / 60.0, 4, Color(1.0, 0.55, 0.3, 0.22), 2.0)
		# ombre portée
		draw_set_transform(Vector2(0, 16), 0.0, Vector2(1.0, 0.35) * (0.7 + 0.3 * land))
		draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.35))
		# corps
		draw_set_transform(Vector2(0, y_off), 0.0, squash * swell)
		var flash_on := warn and int(_age * (10.0 + 20.0 * w)) % 2 == 0
		var body := Color(0.86, 0.2, 0.18) if flash_on else Color(0.13, 0.13, 0.16)
		draw_circle(Vector2.ZERO, 19.0, Color(0.03, 0.03, 0.05))          # contour
		draw_circle(Vector2.ZERO, 17.0, body)
		draw_circle(Vector2(-6, -6), 6.0, Color(1, 1, 1, 0.18))            # reflet
		draw_rect(Rect2(-5, -22, 10, 7), Color(0.35, 0.33, 0.36))           # culot
		# 2. mèche qui se consume
		var tip := _fuse_tip()
		draw_line(Vector2(0, -20), tip, Color(0.55, 0.42, 0.25), 3.0)
		var glow := 0.6 + 0.4 * sin(_age * 30.0)
		draw_circle(tip, 4.0 + 2.0 * glow, Color(1.0, 0.6, 0.2, 0.55))
		draw_circle(tip, 2.5, Color(1.0, 0.95, 0.7))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ anneau de choc
class BlastRing extends Node2D:
	var radius := 240.0
	var color := Color(1, 0.6, 0.3)
	var _t := 0.0
	const DUR := 0.35

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DUR:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := clampf(_t / DUR, 0.0, 1.0)
		var r := radius * (1.0 - pow(1.0 - f, 3.0))
		var a := 1.0 - f
		draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.12 * a))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(color.r, color.g, color.b, 0.9 * a), 6.0 * a + 1.0, true)

# ------------------------------------------------------------------ trace de brûlure
class Scorch extends Node2D:
	var radius := 100.0
	var tint := Color(1, 0.5, 0.15)
	var _t := 0.0
	const LIFE := 4.0
	var _seed := 0

	func _ready() -> void:
		_seed = randi()

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - clampf((_t - LIFE * 0.5) / (LIFE * 0.5), 0.0, 1.0)
		var ember := clampf(1.0 - _t / 1.2, 0.0, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed
		draw_circle(Vector2.ZERO, radius, Color(0.04, 0.03, 0.03, 0.45 * a))
		for i in 9:
			var ang := TAU * float(i) / 9.0 + rng.randf_range(-0.2, 0.2)
			var l := radius * rng.randf_range(0.9, 1.5)
			draw_line(Vector2.ZERO, Vector2.from_angle(ang) * l, Color(0.05, 0.04, 0.04, 0.4 * a), rng.randf_range(3.0, 7.0))
		if ember > 0.0:
			draw_circle(Vector2.ZERO, radius * 0.55, Color(tint.r, tint.g, tint.b, 0.35 * ember))
