extends SceneTree
## Test visuel des projectiles (Priorité 2) : les nouvelles textures procédurales se génèrent,
## et un projectile joueur/ennemi s'instancie et se configure sans erreur (orbe arcanique /
## mote d'ombre, plus le vieux spritesheet « cercle »).
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST visuel des projectiles ===")
	var GameData = get_root().get_node("GameData")   # autoload (non résolu comme global en --script)

	# 1. Les textures procédurales existent et ont la bonne taille.
	var mote: Texture2D = GameData.magic_mote_texture()
	_check("orbe arcanique générée", mote != null and mote.get_width() == 48 and mote.get_height() == 48)
	var bolt: Texture2D = GameData.enemy_bolt_texture()
	_check("mote d'ombre ennemie générée", bolt != null and bolt.get_width() == 44)
	# Cache : même instance au 2e appel.
	_check("texture orbe mise en cache", GameData.magic_mote_texture() == mote)
	# Le cœur (centre) est opaque, un coin est transparent -> ce n'est pas un bloc plein.
	var cimg := mote.get_image()
	_check("orbe : cœur opaque", cimg.get_pixel(24, 24).a > 0.9)
	_check("orbe : coin transparent (forme, pas carré)", cimg.get_pixel(0, 0).a < 0.05)

	# 2. Projectile JOUEUR non-flèche -> orbe arcanique, bonne modulation.
	var scene := load("res://scenes/Projectile.tscn")
	var pj = scene.instantiate()
	pj.from_player = true
	pj.crit = false
	pj.set_physics_process(false)   # fige : sinon il sort des bornes de salle et se libère
	get_root().add_child(pj)        # _ready() s'exécute ici (synchrone) -> texture déjà posée
	var spr: Sprite2D = pj.get_node("Sprite")
	_check("joueur : orbe arcanique appliquée", spr.texture == mote)
	var pscale: float = GameData.particle_scale()
	_check("joueur : traînée créée (si particules activées)",
		pscale <= 0.0 or pj.has_node("Trail"))
	pj.queue_free()

	# 3. Projectile ENNEMI -> mote d'ombre.
	var en = scene.instantiate()
	en.from_player = false
	en.set_physics_process(false)
	get_root().add_child(en)
	var espr: Sprite2D = en.get_node("Sprite")
	_check("ennemi : mote d'ombre appliquée", espr.texture == bolt)
	_check("ennemi : teinte rouge", espr.modulate.r > espr.modulate.b)
	en.queue_free()

	# 4. Flèche : inchangée (texture dédiée).
	var ar = scene.instantiate()
	ar.from_player = true
	ar.arrow = true
	ar.set_physics_process(false)
	get_root().add_child(ar)
	var aspr: Sprite2D = ar.get_node("Sprite")
	_check("flèche : texture flèche conservée", aspr.texture == GameData.arrow_texture())
	ar.queue_free()

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
