extends SceneTree
## AUDIT des découpes de sprites : pour chaque pack d'animation (CHAR_ANIMS) et chaque anim,
## reproduit le calcul de build_char_frames et signale :
##  - fichier manquant,
##  - largeur NON divisible par la largeur de cellule (frames rognées -> mouvement saccadé),
##  - nombre de frames nul/incohérent,
##  - aspect de cellule très éloigné du carré pour les packs « carrés » (découpe douteuse).
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var anims: Dictionary = GameData.CHAR_ANIMS
	var problems := 0
	var checked := 0
	print("=== AUDIT DÉCOUPE SPRITES ===")
	for set_name in anims.keys():
		var cfgset: Dictionary = anims[set_name]
		for an in cfgset.keys():
			var cfg: Dictionary = cfgset[an]
			var path := "res://assets/characters/%s/%s.png" % [set_name, cfg["file"]]
			if not ResourceLoader.exists(path):
				print("  [MANQUE] %s/%s -> %s" % [set_name, an, path]); problems += 1; continue
			var tex := load(path) as Texture2D
			if tex == null:
				print("  [NUL] %s/%s" % [set_name, an]); problems += 1; continue
			checked += 1
			var w := int(tex.get_width())
			var h := int(tex.get_height())
			var n: int
			var fw: int
			if cfg.has("frames"):
				n = int(cfg["frames"]); fw = int(w / max(1, n))
			else:
				n = int(w / max(1, h)); fw = h
			var rem := w - fw * n                    # pixels orphelins à droite (0 = propre)
			var square := not cfg.has("frames")
			var aspect := float(fw) / float(h)
			var flag := ""
			if n <= 0:
				flag = "0 frame"
			elif rem != 0:
				flag = "reste %d px (largeur %d non divisible par %d)" % [rem, w, fw]
			elif square and (aspect < 0.85 or aspect > 1.18):
				flag = "cellule non carrée (aspect %.2f) alors que découpe carrée" % aspect
			if flag != "":
				print("  [DÉFAUT] %-16s %-7s %dx%d -> %d frames de %dpx : %s" % [set_name, an, w, h, n, fw, flag])
				problems += 1
	print("---------------------------------------------")
	print("Anims vérifiées: %d   DÉFAUTS: %d" % [checked, problems])
	quit()
