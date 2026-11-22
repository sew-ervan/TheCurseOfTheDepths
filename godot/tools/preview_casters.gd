extends SceneTree
## Aperçu : casters dessinés (sorcerer/necromancer) à l'échelle ennemi vs un monstre (skeleton)
## et le mage joueur (wizard) pour vérifier taille + distinction. Rend un PNG puis quitte.
##   godot --path <projet> --script res://tools/preview_casters.gd -- --out <png>

var _frames := 0
var _out := "user://preview_casters.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
	var gd = load("res://autoload/GameData.gd").new()
	var root := get_root()
	var bg := ColorRect.new(); bg.color = Color(0.09, 0.08, 0.12); bg.size = Vector2(1280, 720)
	root.add_child(bg)
	# sol de référence
	var ground := ColorRect.new(); ground.color = Color(1,1,1,0.12)
	ground.position = Vector2(0, 470); ground.size = Vector2(1280, 3); root.add_child(ground)

	# (set, label, échelle d'affichage) — casters à 0.68 (facteur ennemi 0.34 * _scale 2.0),
	# skeleton à 0.9 (0.45*2.0), wizard joueur à 0.68 pour comparaison de couleur.
	var items := [
		["skeleton", "Squelette (mob)", 0.9],
		["sorcerer", "Sorcier (feu)", 0.68],
		["necromancer", "Nécromancien", 0.68],
		["wizard", "Mage joueur", 0.68],
	]
	var x := 230.0
	for it in items:
		var frames = gd.build_char_frames(it[0])
		if frames != null:
			var a := AnimatedSprite2D.new()
			a.sprite_frames = frames; a.animation = "idle"; a.play("idle")
			a.scale = Vector2(it[2], it[2])
			a.position = Vector2(x, 470 - 60)
			root.add_child(a)
		var l := Label.new(); l.text = it[1]; l.position = Vector2(x - 90, 500); root.add_child(l)
		x += 300.0

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	get_root().get_viewport().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out))
	return true
