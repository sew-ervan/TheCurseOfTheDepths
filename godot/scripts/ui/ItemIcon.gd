extends "res://scripts/ui/GameHud.gd"
## Icône d'objet (inventaire) : mêmes dessins que le HUD. kind : weapon | shield | item | relic |
## gold | keys | bombs.
var kind := ""
var id = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_d: float) -> void:
	pass

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.4
	match kind:
		"weapon": _weapon_icon(int(id), c, r)
		"shield": draw_texture_rect(GameData.shield_texture(int(id)), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
		"item": _item_icon(int(id), c, r)
		"relic":
			var t := _stat_tex({"speed": "stat_speed", "health": "stat_health", "damage": "stat_damage", "crit": "stat_crit",
				"armor": "stat_armor", "multishot": "stat_crit", "lifesteal": "fx_poison", "regen": "stat_health"}.get(str(id), "stat_luck"))
			draw_circle(c, r * 1.1, Color(0.3, 0.18, 0.42))
			draw_arc(c, r * 1.1, 0, TAU, 32, Color(0.75, 0.55, 1.0), 2.0, true)
			if t:
				draw_texture_rect(t, Rect2(c - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), false)
		_: _icon(kind, c, r)
