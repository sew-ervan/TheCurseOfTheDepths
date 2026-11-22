extends SceneTree
var _f := 0
var _out := "user://preview_audit.png"
func _spr(root, path, pos, sc, hf := 1, fr := 0):
    var s := Sprite2D.new(); s.texture = load(path)
    if hf > 1: s.hframes = hf
    s.frame = fr; s.position = pos; s.scale = Vector2(sc, sc); root.add_child(s)
func _lbl(root, t, pos):
    var l := Label.new(); l.text = t; l.position = pos; root.add_child(l)
func _initialize() -> void:
    var a := OS.get_cmdline_user_args()
    for i in range(a.size()):
        if a[i] == "--out" and i+1 < a.size(): _out = a[i+1]
    var root := get_root()
    var bg := ColorRect.new(); bg.color = Color(0.11,0.09,0.13); bg.size = Vector2(1280,720); root.add_child(bg)
    var gd = load("res://autoload/GameData.gd").new()
    # Boss_6 à l'échelle boss (230/512)
    _spr(root, "res://assets/textures/Boss_6_Le_Createur.png", Vector2(260,300), 230.0/512.0)
    _lbl(root, "Boss_6 Le Createur (512, detoure)", Vector2(130,440))
    # pièce dessinée via coin_texture()
    var c := Sprite2D.new(); c.texture = gd.coin_texture(); c.position = Vector2(560,300); c.scale = Vector2(2.6,2.6); root.add_child(c)
    _lbl(root, "piece (coin_texture dessinee)", Vector2(490,440))
    # base chars (HD off) : 4 frames, frame 0 et 2
    _spr(root, "res://assets/textures/player_knight.png", Vector2(720,290), 4.0, 4, 0)
    _spr(root, "res://assets/textures/walker.png", Vector2(820,290), 4.0, 4, 0)
    _spr(root, "res://assets/textures/chaser.png", Vector2(920,290), 4.0, 4, 2)
    _spr(root, "res://assets/textures/sorcerer.png", Vector2(1020,290), 4.0, 4, 0)
    _lbl(root, "fallbacks HD-off (chevalier/gobelin/squelette/mage)", Vector2(700,440))
func _process(_d: float) -> bool:
    _f += 1
    if _f < 12: return false
    get_root().get_viewport().get_texture().get_image().save_png(_out)
    print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
