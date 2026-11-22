extends SceneTree
var _t := 0
# monstres (carré 150) + hero_knight (paladin, 180)
var SETS = [["goblin","idle",2.4],["skeleton","idle",2.4],["flying_eye","idle",2.4],["mushroom","idle",2.4],["hero_knight","idle",1.6]]
var NAMES = ["WALKER=Goblin","CHASER=Skel","KAMIKAZE=Eye","SLIME=Mush","PALADIN=Knight"]

func _make(set_name: String, anim: String, scale: float) -> AnimatedSprite2D:
	var tex := load("res://assets/characters/%s/%s.png" % [set_name, anim]) as Texture2D
	var sf := SpriteFrames.new(); sf.remove_animation("default"); sf.add_animation(anim); sf.set_animation_speed(anim, 8)
	var h := int(tex.get_height()); var n := int(tex.get_width()/h)
	for i in range(n):
		var at := AtlasTexture.new(); at.atlas = tex; at.region = Rect2(i*h,0,h,h); sf.add_frame(anim, at)
	var a := AnimatedSprite2D.new(); a.sprite_frames = sf; a.animation = anim; a.scale = Vector2(scale,scale); a.play(anim); return a

func _initialize() -> void:
	var bg := ColorRect.new(); bg.color = Color(0.07,0.06,0.1); bg.size = Vector2(1152,648); root.add_child(bg)
	var line := ColorRect.new(); line.color = Color(0.3,0.3,0.35); line.size = Vector2(1152,2); line.position = Vector2(0,360); root.add_child(line)
	var x := 150
	for i in range(SETS.size()):
		var s = SETS[i]; var a := _make(s[0], s[1], s[2]); a.position = Vector2(x, 330); root.add_child(a)
		var l := Label.new(); l.text = NAMES[i]; l.position = Vector2(x-60, 420); root.add_child(l); x += 210

func _process(_dt: float) -> bool:
	_t += 1
	if _t == 30:
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://preview_monsters.png"))
		print("[monsters] capture ok"); return true
	return false
