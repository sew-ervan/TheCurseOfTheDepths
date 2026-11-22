extends SceneTree
var _f := 0
var _out := "user://preview_merchant.png"
func _initialize() -> void:
    var a := OS.get_cmdline_user_args()
    for i in range(a.size()):
        if a[i] == "--out" and i+1 < a.size(): _out = a[i+1]
    var root := get_root()
    var bg := ColorRect.new(); bg.color = Color(0.17,0.14,0.12); bg.size = Vector2(1280,720); root.add_child(bg)
    var pos := Vector2(640, 360)
    var stall := Sprite2D.new(); stall.texture = load("res://assets/textures/merchant_stall.png")
    stall.position = pos + Vector2(0,6); stall.scale = Vector2(2,2); stall.z_index = 0; root.add_child(stall)
    var m := Sprite2D.new(); m.texture = load("res://assets/textures/merchant.png")
    m.position = pos - Vector2(0,30); m.scale = Vector2(1.9,1.9); m.z_index = 1; root.add_child(m)
func _process(_d: float) -> bool:
    _f += 1
    if _f < 12: return false
    get_root().get_viewport().get_texture().get_image().save_png(_out)
    print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
