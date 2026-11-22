extends SceneTree
var _f := 0
var _out := "user://preview_hub.png"
func _initialize() -> void:
    var a := OS.get_cmdline_user_args()
    for i in range(a.size()):
        if a[i] == "--out" and i+1 < a.size(): _out = a[i+1]
    var gd = load("res://autoload/GameData.gd").new()
    var root := get_root()
    var bg := ColorRect.new(); bg.color = Color(0.14,0.12,0.15); bg.size = Vector2(1280,720); root.add_child(bg)
    # --- forge : socle + enclume + forgeron ---
    var ped := ColorRect.new(); ped.color = Color(0.2,0.19,0.24); ped.size = Vector2(110,26); ped.position = Vector2(185,400); root.add_child(ped)
    var anvil := Sprite2D.new(); anvil.texture = load("res://assets/textures/anvil.png")
    anvil.position = Vector2(300,372); anvil.scale = Vector2(1.6,1.6); root.add_child(anvil)
    var fpos := Vector2(240, 342)
    var sf = gd.build_char_frames("soldier")
    if sf != null:
        var smith := AnimatedSprite2D.new(); smith.sprite_frames = sf; smith.animation="idle"; smith.play("idle"); smith.centered = false
        smith.modulate = Color(0.78,0.56,0.5)
        var ft = sf.get_frame_texture("idle",0); var img = ft.get_image(); var used = img.get_used_rect()
        var sc = 128.0/max(1.0,float(used.size.y)); smith.scale = Vector2(sc,sc)
        smith.position = fpos + Vector2(-34.0-(float(used.position.x)+float(used.size.x)*0.5)*sc, 58.0-float(used.position.y+used.size.y)*sc)
        root.add_child(smith)
    var fl := Label.new(); fl.text = "Forge (enclume + forgeron dessinés)"; fl.position = Vector2(150,470); root.add_child(fl)
    # --- statues de classe (3 exemples) ---
    var x := 560.0
    for c in [0, 2, 5]:
        var p := Vector2(x, 320)
        var sp := ColorRect.new(); sp.color = Color(0.2,0.19,0.24); sp.size = Vector2(96,26); sp.position = p + Vector2(-48,58); root.add_child(sp)
        var set_name = gd.class_char_set(c)
        var frames = gd.build_char_frames(set_name)
        if frames != null:
            var node := AnimatedSprite2D.new(); node.sprite_frames = frames; node.animation="idle"; node.play("idle"); node.centered = false
            var ft = frames.get_frame_texture("idle",0)
            var img = ft.get_image(); var used = img.get_used_rect()
            var sc = 150.0/max(1.0,float(used.size.y))
            node.scale = Vector2(sc,sc)
            node.position = p + Vector2(-(float(used.position.x)+float(used.size.x)*0.5)*sc, 58.0 - float(used.position.y+used.size.y)*sc)
            root.add_child(node)
        var l := Label.new(); l.text = gd.class_display(c); l.position = p + Vector2(-30,96); root.add_child(l)
        x += 230.0
func _process(_d: float) -> bool:
    _f += 1
    if _f < 12: return false
    get_root().get_viewport().get_texture().get_image().save_png(_out)
    print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
