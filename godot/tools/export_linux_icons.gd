extends SceneTree
## Exporte l'icône du jeu (image d'ombre, identité partagée avec l'icône du .exe) en PNG à toutes
## les tailles du thème hicolor, pour le lanceur Linux. Sortie = argument 1 (dossier absolu).
func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var outdir: String = args[0] if args.size() > 0 else "user://"
	var src := load("res://assets/ui/avatar_default.png") as Texture2D
	if src == null:
		print("MANQUE avatar_default.png"); quit(1); return
	var base := src.get_image()
	if base.is_compressed(): base.decompress()
	base.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(outdir)
	var sizes := [16, 24, 32, 48, 64, 128, 256, 512]
	for s: int in sizes:
		var im := base.duplicate() as Image
		im.resize(s, s, Image.INTERPOLATE_LANCZOS)
		var p: String = outdir.path_join("the-curse-of-the-depths_%d.png" % s)
		im.save_png(p)
		print("écrit ", p)
	quit()
