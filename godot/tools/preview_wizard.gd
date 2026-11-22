extends SceneTree
## Vérifie le découpage NON carré du Wizard Pack (cellules 231x190).
var _t := 0
func _make(anim: String, frames: int, fps: float) -> AnimatedSprite2D:
	var tex := load("res://assets/characters/wizard/%s.png" % anim) as Texture2D
	var sf := SpriteFrames.new(); sf.remove_animation("default")
	sf.add_animation(anim); sf.set_animation_speed(anim, fps)
	var h := int(tex.get_height()); var fw := int(tex.get_width() / frames)
	for i in range(frames):
		var at := AtlasTexture.new(); at.atlas = tex; at.region = Rect2(i*fw, 0, fw, h)
		sf.add_frame(anim, at)
	var a := AnimatedSprite2D.new(); a.sprite_frames = sf; a.animation = anim
	a.scale = Vector2(1.4, 1.4); a.play(anim); return a

func _initialize() -> void:
	var bg := ColorRect.new(); bg.color = Color(0.06,0.05,0.09); bg.size = Vector2(1152,648); root.add_child(bg)
	var jobs = [["idle",6],["walk",8],["attack",8]]
	var x := 230
	for j in jobs:
		var a := _make(j[0], j[1], 10.0); a.position = Vector2(x, 300); root.add_child(a)
		var l := Label.new(); l.text = "%s (%d)" % [j[0], j[1]]; l.position = Vector2(x-50, 440); root.add_child(l)
		x += 340

func _process(_dt: float) -> bool:
	_t += 1
	if _t == 36:
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://preview_wizard.png"))
		print("[wizard] capture ok"); return true
	return false
