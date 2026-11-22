extends SceneTree
## Vérifie le rendu + l'échelle relative des classes animées (packs LuizMelo CC0).
var _t := 0
# (set, idle_frames, scale)  — mêmes valeurs que Player._setup_hd_anim
var SETS = [["soldier",6,1.35],["wizard",6,0.58],["huntress",8,1.0],["martial_hero",8,0.72],["fantasy_warrior",10,0.9]]

func _make(set_name: String, frames: int, scale: float) -> AnimatedSprite2D:
	var tex := load("res://assets/characters/%s/idle.png" % set_name) as Texture2D
	var sf := SpriteFrames.new(); sf.remove_animation("default"); sf.add_animation("idle"); sf.set_animation_speed("idle", 8)
	var h := int(tex.get_height()); var fw := int(tex.get_width() / frames)
	for i in range(frames):
		var at := AtlasTexture.new(); at.atlas = tex; at.region = Rect2(i*fw, 0, fw, h)
		sf.add_frame("idle", at)
	var a := AnimatedSprite2D.new(); a.sprite_frames = sf; a.animation = "idle"; a.scale = Vector2(scale,scale)*1.6; a.play("idle"); return a

func _initialize() -> void:
	var bg := ColorRect.new(); bg.color = Color(0.07,0.06,0.1); bg.size = Vector2(1152,648); root.add_child(bg)
	# ligne de sol pour juger l'alignement des pieds
	var line := ColorRect.new(); line.color = Color(0.3,0.3,0.35); line.size = Vector2(1152,2); line.position = Vector2(0,360); root.add_child(line)
	var x := 150
	var names = ["GUERRIER","MAGE","RODEUR","ASSASSIN","BERSERKER"]
	for i in range(SETS.size()):
		var s = SETS[i]
		var a := _make(s[0], s[1], s[2]); a.position = Vector2(x, 330); root.add_child(a)
		var l := Label.new(); l.text = names[i]; l.position = Vector2(x-55, 420); root.add_child(l)
		x += 210

func _process(_dt: float) -> bool:
	_t += 1
	if _t == 30:
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://preview_classes.png"))
		print("[classes] capture ok"); return true
	return false
