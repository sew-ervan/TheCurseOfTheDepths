extends SceneTree
## Aperçu en moteur des nouveaux props aux ÉCHELLES RÉELLES du jeu (casino, caisses, coffres,
## pilier). Rend un PNG puis quitte.  godot --path <projet> --script res://tools/preview_props.gd -- --out <png>

var _frames := 0
var _out := "user://preview_props.png"

func _spr(root, path, pos, sc, frame := -1, hf := 1):
    var s := Sprite2D.new()
    s.texture = load(path)
    if hf > 1: s.hframes = hf
    if frame >= 0: s.frame = frame
    s.position = pos
    s.scale = Vector2(sc, sc)
    root.add_child(s)

func _lbl(root, t, pos):
    var l := Label.new(); l.text = t; l.position = pos; root.add_child(l)

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--out" and i + 1 < args.size(): _out = args[i + 1]
    var root := get_root()
    var bg := ColorRect.new(); bg.color = Color(0.13, 0.11, 0.10); bg.size = Vector2(1280, 720); root.add_child(bg)
    # pilier stretch 90x90
    var pil := Sprite2D.new(); pil.texture = load("res://assets/textures/pillar.png")
    pil.scale = Vector2(90.0/64.0, 90.0/64.0); pil.position = Vector2(140, 200); root.add_child(pil)
    _lbl(root, "pilier 90x90", Vector2(90, 270))
    _spr(root, "res://assets/textures/casino.png", Vector2(340, 190), 1.0)
    _lbl(root, "casino", Vector2(300, 300))
    _spr(root, "res://assets/textures/crate.png", Vector2(540, 210), 1.6)
    _lbl(root, "caisse bois", Vector2(500, 270))
    _spr(root, "res://assets/textures/crate_iron.png", Vector2(660, 210), 1.6)
    _lbl(root, "caisse fer", Vector2(625, 270))
    _spr(root, "res://assets/textures/chest.png", Vector2(810, 210), 2.6, 0, 2)
    _lbl(root, "coffre fermé", Vector2(760, 270))
    _spr(root, "res://assets/textures/chest.png", Vector2(930, 210), 2.6, 1, 2)
    _lbl(root, "coffre ouvert", Vector2(880, 270))
    _spr(root, "res://assets/textures/chest_gold.png", Vector2(1070, 210), 2.6, 0, 2)
    _spr(root, "res://assets/textures/chest_gold.png", Vector2(1170, 210), 2.6, 1, 2)
    _lbl(root, "coffre rare (fermé/ouvert)", Vector2(1010, 270))
    # comparaison : marchand existant
    _spr(root, "res://assets/textures/merchant.png", Vector2(340, 480), 2.0)
    _lbl(root, "marchand (actuel)", Vector2(280, 560))

func _process(_d: float) -> bool:
    _frames += 1
    if _frames < 12: return false
    get_root().get_viewport().get_texture().get_image().save_png(_out)
    print("[preview] -> %s" % ProjectSettings.globalize_path(_out))
    return true
