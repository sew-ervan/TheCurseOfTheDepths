extends Control
## PB8 — HUD de jeu (refonte complète), COMMUN au solo (World), au coop « donjon partagé »
## (SharedWorld) et au coop « énigmes » (CoopWorld), en rendu OG 2D comme en NEXT 3D : le HUD vit
## dans la couche d'interface (CanvasLayer ≥ 5, cf. convention) au-dessus des deux rendus. Mêmes
## données partout ; seule la lisibilité s'adapte (NEXT : panneaux plus opaques sur la 3D).
##
## Hiérarchie (du plus vital au plus secondaire) :
##  - haut-gauche : emblème de classe + BARRE DE PV « 385 / 1 000 PV » animée (lissage + traînée
##    des dégâts subis + pulsation en danger + bouclier), jauge de dash, corruption ; ressources
##    (or, clés, bombes, reliques) avec icônes et rebond quand elles changent ; effets actifs ;
##  - bas-centre : emplacements d'action (objet actif, bombe, dash) avec icône, recharge radiale,
##    disponibilité et touche ;
##  - haut-centre : barre de BOSS travaillée (nom, repères de phase 2/3 et 1/3, traînée, phase en
##    chiffres romains, éclair au changement de phase, enragé) ;
##  - gauche : équipiers coop (nom, PV, à terre, déconnecté, latence) ;
##  - centre : alertes (changement de phase, rage, danger) et nom du lieu à l'entrée d'une salle.
## Tout est dessiné (icônes vectorielles originales) : aucun asset externe, aucune licence.
## Le HUD ne capte jamais la souris et reste dans les bords (minimap à droite, zone sûre mobile).

const ICONS_STATS := "res://assets/ui/stats/%s.png"
const ROMAN := ["", "I", "II", "III", "IV"]

# --- couleurs (identité dark fantasy : fer noirci, or terni, sang) ---
const C_BG := Color(0.05, 0.035, 0.045, 0.82)
const C_BG_NEXT := Color(0.04, 0.03, 0.04, 0.9)
const C_FRAME := Color(0.62, 0.49, 0.3)
const C_FRAME_DIM := Color(0.36, 0.3, 0.24)
const C_HP := Color(0.74, 0.1, 0.13)
const C_HP_HI := Color(0.95, 0.3, 0.28)
const C_CHIP := Color(1.0, 0.62, 0.45)      # traînée des dégâts subis (rouge clair)
const C_TEXT := Color(0.96, 0.93, 0.86)
const C_GOLD := Color(1.0, 0.82, 0.3)

var p: Dictionary = {}           # état du joueur local (cf. player_state)
var boss: Dictionary = {}        # {name, hp, max, phase, enraged} ou {}
var mates: Array = []            # [{name, hp, max, downed, connected, ping, class}]
var world_line := ""             # « Monde 1/7 — Caves · Salle »

var column: Control = null       # lignes de texte (objectif…) placées sous le panneau haut-gauche

var _font: Font
var _t := 0.0
var _hp_show := -1.0
var _hp_chip := -1.0
var _chip_hold := 0.0
var _hurt_t := 0.0
var _last := {}
var _bump := {}
var _boss_show := -1.0
var _boss_chip := -1.0
var _boss_hold := 0.0
var _boss_phase := 1
var _boss_flash := 0.0
var _boss_in := 0.0
var _alert_text := ""
var _alert_col := Color.WHITE
var _alert_t := 0.0
var _loc_text := ""
var _loc_t := 0.0
var _tex := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # (taille = écran ; sans offsets -> 0×0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()

# ------------------------------------------------------------------ API
## Échelle du HUD (suit le réglage « taille du texte », bornée pour rester dans l'écran).
func k() -> float:
	var gd = get_node_or_null("/root/GameData")
	return clampf(float(gd.text_scale) if gd else 1.0, 0.85, 1.4)

## Hauteur occupée par le panneau haut-gauche (pour placer l'objectif juste dessous).
func panel_height() -> float:
	# (NEXT : la colonne passe SOUS la barre de boss quand il y en a une)
	return ((26.0 if boss.is_empty() else 62.0) if _next_layout() else 112.0) * k()

## Mise en page propre au NEXT Mode : la vie descend en bas à gauche (orbe + barre biseautée), le haut
## de l'écran reste dégagé pour la perspective (le fond de la salle et le boss y sont). Écran étroit
## ou commandes tactiles (joystick en bas à gauche) : mise en page classique.
func _next_layout() -> bool:
	var gd = get_node_or_null("/root/GameData")
	return gd != null and bool(gd.next_active) and not gd.touch_controls_enabled() and size.x >= 1060.0 * k()

func set_player(d: Dictionary) -> void:
	p = d
	for key in ["gold", "keys", "bombs", "relics"]:
		var v := int(d.get(key, 0))
		if _last.has(key) and int(_last[key]) != v:
			_bump[key] = 0.35
		_last[key] = v
	var hp := float(d.get("hp", 0))
	if _hp_show < 0.0:
		_hp_show = hp
		_hp_chip = hp
	if _last.has("hp") and hp < float(_last["hp"]):
		_chip_hold = 0.45
		_hurt_t = 0.3
	_last["hp"] = hp

func set_boss(d: Dictionary) -> void:
	if d.is_empty():
		boss = {}
		_boss_show = -1.0
		_boss_in = 0.0
		return
	var hp := float(d.get("hp", 0))
	if boss.is_empty() or _boss_show < 0.0:
		_boss_show = hp
		_boss_chip = hp
		_boss_phase = int(d.get("phase", 1))
	elif hp < float(boss.get("hp", hp)):
		_boss_hold = 0.5
	var ph := int(d.get("phase", 1))
	if ph != _boss_phase:
		_boss_phase = ph
		_boss_flash = 0.6
		alert(_L("hud_phase") % ROMAN[clampi(ph, 0, 4)], Color(1.0, 0.45, 0.35))
	if bool(d.get("enraged", false)) and not bool(boss.get("enraged", false)):
		alert(_L("boss_enraged"), Color(1.0, 0.35, 0.15))
	boss = d

func set_mates(a: Array) -> void:
	mates = a

## Message d'alerte centré (changement de phase, rage, danger) — 2 s, ne bloque rien.
func alert(text: String, col := Color(1.0, 0.5, 0.35)) -> void:
	_alert_text = text
	_alert_col = col
	_alert_t = 2.0

## Nom du lieu à l'entrée d'une salle (bandeau qui s'efface en 2,5 s).
func show_location(text: String) -> void:
	_loc_text = text
	_loc_t = 2.5

## Lit l'état d'un Player (solo ou coop) pour le HUD — lecture seule, tolérante.
static func player_state(pl: Node) -> Dictionary:
	if pl == null or not is_instance_valid(pl):
		return {}
	var gd = pl.get_node_or_null("/root/GameData")
	var d := {
		"hp": int(pl.get("health")), "max_hp": int(pl.get("max_health")),
		"gold": int(pl.get("gold")), "keys": int(pl.get("keys")), "bombs": int(pl.get("bombs")),
		"relics": (pl.get("relics") as Array).size() if pl.get("relics") != null else 0,
		"class": int(pl.get("player_class")) if pl.get("player_class") != null else 0,
		"item": int(pl.get("active_item")), "item_cd": float(pl.get("_active_cd")),
		"item_cd_max": maxf(0.1, float(pl.get("_active_max_cd"))),
		"can_dash": pl.has_method("can_ever_dash") and pl.can_ever_dash(),
		"dash_cd": float(pl.get("_dash_cd")), "dash_max": maxf(0.1, float(pl.get("_dash_max_cd"))),
		"shield_t": float(pl.get("_shield_t")), "overdrive_t": float(pl.get("_overdrive_t")),
		"shadow": bool(pl.get("_shadow_ready")), "downed": bool(pl.get("is_downed")),
		"curse": gd.curse_corruption() if gd else 0.0,
		"shield": int(pl.get("shield_id")), "guard": float(pl.get("guard")),
		"guard_max": pl.guard_max() if pl.has_method("guard_max") else 0.0,
		"blocking": bool(pl.get("blocking")), "broken": float(pl.get("_guard_broken")) > 0.0,
		"weapon": int(pl.get("weapon_type")) if pl.get("weapon_type") != null else 0,
		"weapons": pl.weapon_list() if pl.has_method("weapon_list") else [0],
	}
	if gd:
		d["key_block"] = gd.prompt_key("block")
		d["key_weapon"] = gd.prompt_key("weapon_next")
		d["item_name"] = gd.item_name(d.item) if d.item != 0 else ""
		d["key_item"] = gd.prompt_key("active_item")
		d["key_bomb"] = gd.prompt_key("bomb")
		d["key_dash"] = gd.prompt_key("dash")
	return d

# ------------------------------------------------------------------ animation
func _process(delta: float) -> void:
	_t += delta
	if column != null and is_instance_valid(column):
		column.position.y = 12.0 + panel_height()
	if not p.is_empty():
		var hp := float(p.get("hp", 0))
		_hp_show = lerpf(_hp_show, hp, clampf(delta * 12.0, 0.0, 1.0))
		if absf(_hp_show - hp) < 0.5:
			_hp_show = hp
		if hp > _hp_chip:
			_hp_chip = _hp_show                     # soin : la traînée suit
		elif _chip_hold > 0.0:
			_chip_hold -= delta
		else:
			_hp_chip = move_toward(_hp_chip, hp, maxf(1.0, float(p.get("max_hp", 1))) * delta * 0.9)
	_hurt_t = maxf(0.0, _hurt_t - delta)
	if not boss.is_empty():
		_boss_in = minf(1.0, _boss_in + delta * 3.0)
		var bh := float(boss.get("hp", 0))
		_boss_show = lerpf(_boss_show, bh, clampf(delta * 10.0, 0.0, 1.0))
		if _boss_hold > 0.0:
			_boss_hold -= delta
		else:
			_boss_chip = move_toward(_boss_chip, bh, maxf(1.0, float(boss.get("max", 1))) * delta * 0.5)
	_boss_flash = maxf(0.0, _boss_flash - delta)
	for key in _bump.keys():
		_bump[key] = maxf(0.0, float(_bump[key]) - delta)
	_alert_t = maxf(0.0, _alert_t - delta)
	_loc_t = maxf(0.0, _loc_t - delta)
	queue_redraw()

# ------------------------------------------------------------------ dessin
func _draw() -> void:
	if _font == null:
		_font = get_theme_default_font()
	_draw_room_fx()
	if not p.is_empty():
		if _next_layout():
			_draw_player_next()
		else:
			_draw_player_panel()
		_draw_actions()
	if not boss.is_empty():
		_draw_boss()
	if not mates.is_empty():
		_draw_mates()
	if _loc_t > 0.0 and _loc_text != "":
		_draw_location()
	if _alert_t > 0.0 and _alert_text != "":
		_draw_alert()

func _bg() -> Color:
	var gd = get_node_or_null("/root/GameData")
	return C_BG_NEXT if (gd and int(gd.render_mode) == 1) else C_BG

func _L(key: String) -> String:
	var gd = get_node_or_null("/root/GameData")
	return gd.L(key) if gd else key

func _num(n: int) -> String:
	# 1000 -> « 1 000 » (espace fine insécable, lecture rapide des grands nombres)
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _text(pos: Vector2, txt: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 4) -> void:
	if outline > 0:
		draw_string_outline(_font, pos, txt, align, width, size, outline, Color(0, 0, 0, 0.85 * col.a))
	draw_string(_font, pos, txt, align, width, size, col)

func _frame(r: Rect2, bg: Color, border: Color, bw := 2.0) -> void:
	draw_rect(r, bg)
	draw_rect(r, border, false, bw)
	# coins en or (rivets) : touche « ferronnerie »
	var c := 3.0 * k()
	for q in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		draw_rect(Rect2(q - Vector2(c, c), Vector2(c, c) * 2.0), border.lightened(0.2))

func _bar(r: Rect2, frac: float, chip: float, fill: Color, hi: Color) -> void:
	draw_rect(r, Color(0.02, 0.01, 0.02, 0.95))
	if chip > frac:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(chip, 0.0, 1.0), r.size.y)), Color(C_CHIP.r, C_CHIP.g, C_CHIP.b, 0.75))
	var fr := Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y))
	draw_rect(fr, fill)
	draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.38)), Color(hi.r, hi.g, hi.b, 0.55))
	draw_rect(Rect2(fr.position + Vector2(0, fr.size.y - 2), Vector2(fr.size.x, 2)), Color(0, 0, 0, 0.35))

func _class_tex(idx: int) -> Texture2D:
	var key := "class_%d" % idx
	if not _tex.has(key):
		var gd = get_node_or_null("/root/GameData")
		var path: String = gd.class_icon_path(idx) if gd else ""
		_tex[key] = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _tex[key]

func _stat_tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := ICONS_STATS % name
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]

func _draw_player_panel() -> void:
	var s := k()
	var o := Vector2(14, 10) * s
	var hp := int(p.get("hp", 0))
	var mx := maxi(1, int(p.get("max_hp", 1)))
	var frac := _hp_show / float(mx)
	var danger := float(hp) / float(mx) < 0.25 and hp > 0
	# Emblème de classe (médaillon)
	var er := 27.0 * s
	var ec := o + Vector2(er, er + 2 * s)
	draw_circle(ec, er + 3 * s, C_FRAME)
	draw_circle(ec, er, Color(0.08, 0.06, 0.07))
	var ct := _class_tex(int(p.get("class", 0)))
	if ct:
		var isz := er * 1.5
		draw_texture_rect(ct, Rect2(ec - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false)
	if bool(p.get("downed", false)):
		draw_circle(ec, er, Color(0.6, 0.0, 0.0, 0.45))
	# Barre de PV
	var bx := o.x + er * 2 + 10 * s
	var hr := Rect2(Vector2(bx, o.y + 4 * s), Vector2(292 * s, 26 * s))
	_frame(hr.grow(3 * s), _bg(), C_FRAME)
	var fill := C_HP
	if danger:
		fill = C_HP.lerp(Color(1.0, 0.2, 0.15), 0.5 + 0.5 * sin(_t * 7.0))
	if _hurt_t > 0.0:
		fill = fill.lerp(Color.WHITE, _hurt_t / 0.3 * 0.6)
	_bar(hr, frac, _hp_chip / float(mx), fill, C_HP_HI)
	# bouclier : liseré bleu + reste de durée
	if float(p.get("shield_t", 0.0)) > 0.0:
		draw_rect(hr.grow(1.5 * s), Color(0.45, 0.75, 1.0, 0.6 + 0.3 * sin(_t * 8.0)), false, 2.0 * s)
	var label := "%s / %s %s" % [_num(hp), _num(mx), _L("hp_short")]
	_text(Vector2(hr.position.x, hr.position.y + hr.size.y * 0.5 + 7 * s), label, int(18 * s), C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 5)
	var y := hr.end.y + 7 * s
	# Jauge de dash (si disponible)
	if bool(p.get("can_dash", false)):
		var df := 1.0 - clampf(float(p.get("dash_cd", 0.0)) / float(p.get("dash_max", 1.0)), 0.0, 1.0)
		var dr := Rect2(Vector2(bx, y), Vector2(hr.size.x * 0.62, 6 * s))
		var dc := Color(0.4, 0.85, 1.0) if df >= 1.0 else Color(0.3, 0.5, 0.65)
		_bar(dr, df, 0.0, dc, Color(0.8, 0.95, 1.0))
		y += 10 * s
	# Corruption (cycle-malédiction)
	var cu := float(p.get("curse", 0.0))
	if cu > 0.0:
		var cr := Rect2(Vector2(bx, y), Vector2(hr.size.x * 0.62, 5 * s))
		_bar(cr, cu, 0.0, Color(0.55, 0.2, 0.8), Color(0.85, 0.6, 1.0))
		y += 9 * s
	# Ressources
	var x := bx
	var ry := maxf(y + 13 * s, o.y + er * 2 + 16 * s)
	for key in ["gold", "keys", "bombs", "relics"]:
		var b: float = float(_bump.get(key, 0.0))
		var sc := 1.0 + b * 1.1
		var ic := Vector2(x + 9 * s, ry - 6 * s)
		_icon(key, ic, 9.0 * s * sc)
		var col := C_TEXT.lerp(C_GOLD, b / 0.35) if b > 0.0 else C_TEXT
		var v := str(int(p.get(key, 0)))
		_text(Vector2(x + 22 * s, ry), v, int(18 * s), col)
		x += 22 * s + _font.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * s)).x + 16 * s
	# Effets actifs (icônes + durée)
	var ex := x + 4 * s
	for fx in _active_effects():
		var t: Texture2D = _stat_tex(fx.icon)
		var r := Rect2(Vector2(ex, ry - 17 * s), Vector2(20, 20) * s)
		draw_rect(r.grow(2 * s), Color(0, 0, 0, 0.5))
		if t:
			draw_texture_rect(t, r, false, fx.col)
		if fx.has("left"):
			_text(Vector2(ex, ry + 12 * s), "%ds" % ceili(float(fx.left)), int(12 * s), fx.col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 3)
		ex += 26 * s
	# Ligne de lieu (discrète)
	if world_line != "":
		_text(Vector2(o.x, ry + 31 * s), world_line, int(15 * s), Color(0.78, 0.74, 0.68, 0.9))

## Panneau du héros en NEXT : orbe de sang (niveau = vie, surface qui ondule), barre biseautée
## « 750 / 1 000 PV », dash segmenté, ressources et effets au-dessus.
func _draw_player_next() -> void:
	var s := k()
	var hp := int(p.get("hp", 0))
	var mx := maxi(1, int(p.get("max_hp", 1)))
	var frac := clampf(_hp_show / float(mx), 0.0, 1.0)
	var danger := float(hp) / float(mx) < 0.25 and hp > 0
	var r := 50.0 * s
	var c := Vector2(22 * s + r, size.y - 36 * s - r)
	if _hurt_t > 0.0:
		c += Vector2(sin(_t * 70.0), cos(_t * 61.0)) * 4.0 * s * (_hurt_t / 0.3)
	# --- orbe
	draw_circle(c + Vector2(0, 4 * s), r + 7 * s, Color(0, 0, 0, 0.45))
	draw_circle(c, r + 6 * s, Color(0.16, 0.12, 0.1))
	draw_arc(c, r + 5 * s, 0, TAU, 48, C_FRAME, 2.5 * s, true)
	draw_circle(c, r, Color(0.06, 0.02, 0.03))
	var lv := c.y + r - 2.0 * r * frac
	var blood := C_HP
	if danger:
		blood = C_HP.lerp(Color(1.0, 0.25, 0.2), 0.5 + 0.5 * sin(_t * 7.0))
	if _hurt_t > 0.0:
		blood = blood.lerp(Color.WHITE, _hurt_t / 0.3 * 0.5)
	if frac > 0.02:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var h0 := clampf((lv - c.y) / r, -1.0, 1.0)
		var a0 := asin(h0)
		for i in 25:      # bord inférieur de la sphère, de la surface droite à la surface gauche
			var an := lerpf(a0, PI - a0, i / 24.0)
			pts.append(c + Vector2(cos(an), sin(an)) * (r - 1.0))
			cols.append(blood.darkened(0.45 * clampf(sin(an), 0.0, 1.0)))
		if frac < 0.98:   # surface ondulante, de gauche à droite
			var hw := sqrt(maxf(0.0, r * r - (lv - c.y) * (lv - c.y)))
			for i in range(1, 12):
				var f := i / 12.0
				pts.append(Vector2(c.x - hw + 2.0 * hw * f, lv + sin(_t * 3.0 + f * 9.0) * 2.5 * s * sin(f * PI)))
				cols.append(blood.lightened(0.25))
		if Geometry2D.triangulate_polygon(pts).size() > 0:
			draw_polygon(pts, cols)
	draw_arc(c, r * 0.8, PI * 1.12, PI * 1.5, 16, Color(1, 1, 1, 0.28), 5.0 * s, true)      # reflet
	draw_circle(c + Vector2(-r * 0.38, -r * 0.45), r * 0.1, Color(1, 1, 1, 0.3))
	if float(p.get("shield_t", 0.0)) > 0.0:
		draw_arc(c, r + 9 * s, 0, TAU, 48, Color(0.45, 0.75, 1.0, 0.6 + 0.3 * sin(_t * 8.0)), 4.0 * s, true)
	# corruption : arc violet autour de l'orbe
	var cu := clampf(float(p.get("curse", 0.0)), 0.0, 1.0)
	if cu > 0.0:
		draw_arc(c, r + 5 * s, -PI * 0.5, -PI * 0.5 + TAU * cu, 48, Color(0.7, 0.3, 1.0), 4.0 * s, true)
	# médaillon de classe
	var mc := c + Vector2(r * 0.72, r * 0.72)
	draw_circle(mc, 19 * s, C_FRAME)
	draw_circle(mc, 17 * s, Color(0.08, 0.06, 0.07))
	var ct := _class_tex(int(p.get("class", 0)))
	if ct:
		draw_texture_rect(ct, Rect2(mc - Vector2(12, 12) * s, Vector2(24, 24) * s), false)
	# --- barre biseautée
	var x0 := c.x + r + 26 * s
	var w := 250.0 * s
	var h := 28.0 * s
	var y0 := c.y + r - h - 14 * s
	_slant(Rect2(x0 - 3 * s, y0 - 3 * s, w + 6 * s, h + 6 * s), 1.0, C_FRAME)
	_slant(Rect2(x0, y0, w, h), 1.0, Color(0.03, 0.015, 0.02, 0.96))
	if _hp_chip / float(mx) > frac:
		_slant(Rect2(x0, y0, w, h), clampf(_hp_chip / float(mx), 0.0, 1.0), Color(C_CHIP.r, C_CHIP.g, C_CHIP.b, 0.75))
	_slant(Rect2(x0, y0, w, h), frac, blood)
	_slant(Rect2(x0 + h * 0.5 * 0.6, y0, w - h * 0.3, h * 0.4), frac, Color(C_HP_HI.r, C_HP_HI.g, C_HP_HI.b, 0.4))
	_text(Vector2(x0, y0 + h * 0.5 + 7 * s), "%s / %s %s" % [_num(hp), _num(mx), _L("hp_short")], int(19 * s), C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, w, 5)
	# --- dash : trois segments
	if bool(p.get("can_dash", false)):
		var df := 1.0 - clampf(float(p.get("dash_cd", 0.0)) / float(p.get("dash_max", 1.0)), 0.0, 1.0)
		for i in 3:
			var seg := Rect2(x0 + i * 58 * s, y0 + h + 6 * s, 54 * s, 7 * s)
			_slant(seg, 1.0, Color(0.03, 0.05, 0.07, 0.9))
			_slant(seg, clampf(df * 3.0 - i, 0.0, 1.0), Color(0.4, 0.85, 1.0) if df >= 1.0 else Color(0.3, 0.5, 0.65))
	# --- ressources et effets
	var x := x0 + 4 * s
	var ry := y0 - 14 * s
	for key in ["gold", "keys", "bombs", "relics"]:
		var b: float = float(_bump.get(key, 0.0))
		_icon(key, Vector2(x + 9 * s, ry - 6 * s), 10.0 * s * (1.0 + b * 1.1))
		var v := str(int(p.get(key, 0)))
		_text(Vector2(x + 23 * s, ry), v, int(18 * s), C_TEXT.lerp(C_GOLD, clampf(b / 0.35, 0.0, 1.0)))
		x += 23 * s + _font.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * s)).x + 15 * s
	var ex := x0 + 4 * s
	for fx in _active_effects():
		var er := Rect2(Vector2(ex, ry - 50 * s), Vector2(24, 24) * s)
		draw_rect(er.grow(3 * s), Color(0, 0, 0, 0.6))
		draw_rect(er.grow(3 * s), fx.col, false, 1.5)
		var t: Texture2D = _stat_tex(fx.icon)
		if t:
			draw_texture_rect(t, er, false, fx.col)
		if fx.has("left"):
			_text(Vector2(ex, er.end.y), "%d" % ceili(float(fx.left)), int(13 * s), C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, er.size.x, 3)
		ex += 34 * s
	if world_line != "":
		_text(Vector2(14 * s, 26 * s), world_line, int(15 * s), Color(0.85, 0.81, 0.74, 0.95))

## Parallélogramme rempli à `f` (barres du HUD NEXT).
func _slant(r: Rect2, f: float, col: Color) -> void:
	if f <= 0.005:
		return
	var k2 := r.size.y * 0.5
	var xe := r.position.x + (r.size.x - k2) * f
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + k2, r.position.y), Vector2(xe + k2, r.position.y),
		Vector2(xe, r.end.y), Vector2(r.position.x, r.end.y)]), col)

func _active_effects() -> Array:
	var out := []
	if float(p.get("shield_t", 0.0)) > 0.0:
		out.append({"icon": "fx_shield", "col": Color(0.6, 0.85, 1.0), "left": p.shield_t})
	if float(p.get("overdrive_t", 0.0)) > 0.0:
		out.append({"icon": "stat_damage", "col": Color(1.0, 0.6, 0.3), "left": p.overdrive_t})
	if bool(p.get("shadow", false)):
		out.append({"icon": "stat_crit", "col": Color(0.8, 0.6, 1.0)})
	return out

## Emplacements d'action (bas-centre) : objet actif, bombe, dash.
func _draw_actions() -> void:
	var s := k()
	var slots := []
	if (p.get("weapons", []) as Array).size() > 1:      # plusieurs armes : arme tenue + rappel des autres
		slots.append({"kind": "weapon", "key": str(p.get("key_weapon", ""))})
	if int(p.get("shield", 0)) != 0:
		slots.append({"kind": "shield", "key": str(p.get("key_block", ""))})
	slots.append({"kind": "item", "icon": int(p.get("item", 0)), "cd": float(p.get("item_cd", 0.0)), "max": float(p.get("item_cd_max", 1.0)),
		"key": str(p.get("key_item", "")), "empty": int(p.get("item", 0)) == 0})
	slots.append({"kind": "bomb", "count": int(p.get("bombs", 0)), "key": str(p.get("key_bomb", "")), "empty": int(p.get("bombs", 0)) <= 0})
	if bool(p.get("can_dash", false)):
		slots.append({"kind": "dash", "cd": float(p.get("dash_cd", 0.0)), "max": float(p.get("dash_max", 1.0)), "key": str(p.get("key_dash", ""))})
	var touch: bool = GameData.touch_controls_enabled()
	if touch:                          # tactile : recharges et quantités sont déjà sur les boutons mêmes
		slots = slots.filter(func(d): return d.kind == "weapon")
	var sz := 54.0 * s
	var gap := 12.0 * s
	var total := slots.size() * sz + (slots.size() - 1) * gap
	# mobile (commandes tactiles) : décalés à gauche du centre, entre le joystick et les boutons
	# (le bouton « interagir » est à 58 % de la largeur) ; sinon centrés.
	var gd = get_node_or_null("/root/GameData")
	var cx := size.x * (0.40 if (gd and gd.touch_controls_enabled()) else 0.5)
	var x := cx - total * 0.5
	var y := size.y - sz - 18 * s
	for sl in slots:
		var r := Rect2(Vector2(x, y), Vector2(sz, sz))
		var cd: float = float(sl.get("cd", 0.0))
		var ready: bool = not bool(sl.get("empty", false)) and cd <= 0.0
		var border := C_FRAME if ready else C_FRAME_DIM
		if ready and sl.kind != "bomb":
			border = border.lerp(C_GOLD, 0.35 + 0.25 * sin(_t * 4.0))
		_frame(r, Color(_bg().r, _bg().g, _bg().b, 0.78), border, 2.0 * s)
		var c := r.get_center()
		var a := 1.0 if not bool(sl.get("empty", false)) else 0.3
		match str(sl.kind):
			"weapon":
				_weapon_icon(int(p.get("weapon", 0)), c, 18 * s)
				var wl: Array = p.get("weapons", [])
				var ws := 24.0 * s
				var wx := c.x - wl.size() * (ws + 4 * s) * 0.5 + 2 * s
				for w in wl:
					var wr := Rect2(Vector2(wx, r.position.y - ws - 14 * s), Vector2(ws, ws))
					var on: bool = int(w) == int(p.get("weapon", 0))
					_frame(wr, Color(_bg().r, _bg().g, _bg().b, 0.78), C_GOLD if on else C_FRAME_DIM, 1.5 * s)
					_weapon_icon(int(w), wr.get_center(), 8 * s, 1.0 if on else 0.55)
					wx += ws + 4 * s
			"shield":      # bouclier + arc d'endurance de garde
				var gdt = get_node_or_null("/root/GameData")
				var broken := bool(p.get("broken", false))
				if gdt:
					draw_texture_rect(gdt.shield_texture(int(p.get("shield", 1))), Rect2(c - Vector2(17, 17) * s, Vector2(34, 34) * s), false,
						Color(1, 0.5, 0.45, 0.5) if broken else (Color(1.25, 1.2, 1.0) if bool(p.get("blocking", false)) else Color.WHITE))
				var gf := clampf(float(p.get("guard", 0.0)) / maxf(1.0, float(p.get("guard_max", 1.0))), 0.0, 1.0)
				var gr := Rect2(r.position + Vector2(5 * s, sz - 10 * s), Vector2(sz - 10 * s, 5 * s))
				_bar(gr, gf, 0.0, Color(1.0, 0.35, 0.25) if broken or gf < 0.25 else Color(0.45, 0.7, 1.0), Color(0.85, 0.95, 1.0))
			"item":
				if int(sl.icon) != 0:
					_item_icon(int(sl.icon), c, 17 * s, a)
				else:
					_text(Vector2(r.position.x, c.y + 6 * s), "—", int(18 * s), Color(1, 1, 1, 0.3), HORIZONTAL_ALIGNMENT_CENTER, sz, 0)
			"bomb":
				_icon("bombs", c + Vector2(0, -2 * s), 15 * s, a)
				_text(Vector2(r.position.x, r.end.y - 4 * s), "x%d" % int(sl.count), int(14 * s), Color(C_TEXT.r, C_TEXT.g, C_TEXT.b, a), HORIZONTAL_ALIGNMENT_RIGHT, sz - 5 * s, 3)
			"dash":
				_dash_icon(c, 16 * s, a)
		# recharge radiale + secondes restantes
		if cd > 0.0:
			var f := clampf(cd / maxf(0.1, float(sl.get("max", 1.0))), 0.0, 1.0)
			_sector(c, sz * 0.5 - 2 * s, f, Color(0, 0, 0, 0.62))
			_text(Vector2(r.position.x, c.y + 8 * s), str(ceili(cd)), int(22 * s), C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, sz, 5)
		# touche
		var key: String = str(sl.get("key", ""))
		if key != "":
			var kw := maxf(18 * s, _font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x + 8 * s)
			var kr := Rect2(Vector2(r.position.x - 4 * s, r.position.y - 8 * s), Vector2(kw, 16 * s))
			draw_rect(kr, Color(0.1, 0.08, 0.08, 0.95))
			draw_rect(kr, C_FRAME_DIM, false, 1.0)
			_text(Vector2(kr.position.x, kr.end.y - 3.5 * s), key, int(12 * s), C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, kw, 0)
		x += sz + gap

func _sector(c: Vector2, r: float, frac: float, col: Color) -> void:
	if frac <= 0.0:
		return
	var pts := PackedVector2Array([c])
	var n := maxi(3, int(40 * frac))
	for i in n + 1:
		var ang := -PI * 0.5 + TAU * frac * float(i) / float(n)
		pts.append(c + Vector2.from_angle(ang) * r)
	draw_colored_polygon(pts, col)

## Emplacement de la barre de boss : en haut au centre entre le panneau PV et la minimap ; si
## l'écran est trop étroit (téléphone, petite fenêtre), en BAS au centre, au-dessus des actions.
func boss_bar_rect() -> Rect2:
	var s := k()
	var avail := size.x - 2.0 * (352.0 * s + 48.0)
	if GameData.touch_controls_enabled():
		# Au doigt, la mini-carte peut être n'importe où en haut : la barre tient entre le cadre du héros et elle.
		var from := 352.0 * s + 24.0
		var to := size.x - 24.0
		for m in get_tree().get_nodes_in_group("minimap"):
			var r: Rect2 = get_global_transform_with_canvas().affine_inverse() * (m.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, m.size))
			if m.visible and r.position.y < 70.0 * s and r.position.x > from:
				to = minf(to, r.position.x - 24.0)
		if to - from >= 200.0 * s:
			var wt := minf(to - from, 600.0 * s)
			return Rect2(Vector2(clampf(size.x * 0.5 - wt * 0.5, from, to - wt), 34.0 * s), Vector2(wt, 16.0 * s))
	# (tactile : le bas de l'écran appartient aux pouces, la barre reste en haut même courte)
	if avail >= (200.0 if GameData.touch_controls_enabled() else 300.0) * s:
		var w := minf(avail, 600.0 * s)
		return Rect2(Vector2(size.x * 0.5 - w * 0.5, 34.0 * s), Vector2(w, 16.0 * s))
	var wb := minf(size.x - 60.0 * s, 560.0 * s)
	return Rect2(Vector2(size.x * 0.5 - wb * 0.5, size.y - 54.0 * s - 18.0 * s - 46.0 * s), Vector2(wb, 16.0 * s))

## Barre de boss (haut-centre).
func _draw_boss() -> void:
	var s := k()
	var mx := maxf(1.0, float(boss.get("max", 1)))
	# marge : ne JAMAIS toucher le panneau PV (gauche, ~375 px) ni la minimap (droite)
	var geo := boss_bar_rect()
	var w: float = geo.size.x
	var h := 16.0 * s
	var a := _boss_in
	var top: float = geo.position.y
	var r := geo
	# nom + ornements
	var nm := str(boss.get("name", ""))
	var enr := bool(boss.get("enraged", false))
	var ncol := Color(1.0, 0.86, 0.7, a) if not enr else Color(1.0, 0.55 + 0.2 * sin(_t * 8.0), 0.35, a)
	_text(Vector2(r.position.x, top - 8 * s), nm, int(20 * s), ncol, HORIZONTAL_ALIGNMENT_CENTER, w, 5)
	var tw := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s)).x
	var ly := top - 15 * s
	draw_line(Vector2(r.position.x + 10 * s, ly), Vector2(geo.get_center().x - tw * 0.5 - 12 * s, ly), Color(C_FRAME.r, C_FRAME.g, C_FRAME.b, 0.7 * a), 1.5)
	draw_line(Vector2(geo.get_center().x + tw * 0.5 + 12 * s, ly), Vector2(r.end.x - 10 * s, ly), Color(C_FRAME.r, C_FRAME.g, C_FRAME.b, 0.7 * a), 1.5)
	_frame(r.grow(3 * s), Color(_bg().r, _bg().g, _bg().b, _bg().a * a), Color(C_FRAME.r, C_FRAME.g, C_FRAME.b, a))
	var fill := Color(0.55, 0.06, 0.1).lerp(Color(0.85, 0.18, 0.12), float(_boss_phase - 1) / 2.0)
	if enr:
		fill = fill.lerp(Color(1.0, 0.45, 0.1), 0.3 + 0.2 * sin(_t * 9.0))
	if _boss_flash > 0.0:
		fill = fill.lerp(Color.WHITE, _boss_flash / 0.6)
	_bar(r, _boss_show / mx, _boss_chip / mx, fill, Color(1.0, 0.45, 0.4))
	# repères de phase (2/3 et 1/3 des PV)
	var forms := int(boss.get("forms", 1))
	for i in (forms if forms > 1 else 0):        # vies restantes du boss : un losange par forme
		var dc := Vector2(geo.get_center().x + (i - (forms - 1) * 0.5) * 20.0 * s, r.end.y + 23 * s)
		var lost: bool = i < int(boss.get("form", 1)) - 1
		var dr := 6.0 * s
		draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -dr), dc + Vector2(dr, 0), dc + Vector2(0, dr), dc + Vector2(-dr, 0)]),
			Color(0.2, 0.15, 0.15, 0.9 * a) if lost else Color(1.0, 0.45, 0.25, a))
	for th in ([2.0 / 3.0, 1.0 / 3.0] if forms == 1 else []):
		var tx: float = r.position.x + r.size.x * th
		draw_line(Vector2(tx, r.position.y - 2 * s), Vector2(tx, r.end.y + 2 * s), Color(1, 0.9, 0.7, 0.8 * a), 2.0)
	# phase (chiffres romains) + PV
	var ph := clampi(_boss_phase, 1, 4)
	_text(Vector2(r.end.x + 8 * s, r.end.y - 1 * s), ROMAN[ph], int(16 * s), Color(1.0, 0.8, 0.5, a))
	_text(Vector2(r.position.x, r.end.y + 15 * s), "%s / %s" % [_num(int(boss.get("hp", 0))), _num(int(mx))], int(13 * s),
		Color(0.9, 0.85, 0.8, 0.85 * a), HORIZONTAL_ALIGNMENT_CENTER, w, 3)

## Équipiers coop (gauche).
func _draw_mates() -> void:
	var s := k()
	var x := 14.0 * s
	var y := maxf(panel_height() + 96.0 * s, size.y * 0.34)
	for m in mates:
		var cw := 230.0 * s
		var r := Rect2(Vector2(x, y), Vector2(cw, 42 * s))
		var conn: bool = bool(m.get("connected", true))
		var down: bool = bool(m.get("downed", false))
		var a := 1.0 if conn else 0.5
		_frame(r, Color(_bg().r, _bg().g, _bg().b, 0.7 * a), Color(C_FRAME_DIM.r, C_FRAME_DIM.g, C_FRAME_DIM.b, a), 1.5)
		var ct := _class_tex(int(m.get("class", 0)))
		if ct:
			draw_texture_rect(ct, Rect2(r.position + Vector2(5, 5) * s, Vector2(32, 32) * s), false, Color(1, 1, 1, a))
		var tx := r.position.x + 42 * s
		_text(Vector2(tx, r.position.y + 16 * s), str(m.get("name", "?")), int(14 * s), Color(C_TEXT.r, C_TEXT.g, C_TEXT.b, a), HORIZONTAL_ALIGNMENT_LEFT, 120 * s, 3)
		var mx := maxf(1.0, float(m.get("max", 1)))
		var br := Rect2(Vector2(tx, r.position.y + 24 * s), Vector2(cw - 50 * s, 9 * s))
		var fill := C_HP if not down else Color(0.5, 0.1, 0.1).lerp(Color(1, 0.2, 0.2), 0.5 + 0.5 * sin(_t * 6.0))
		_bar(br, float(m.get("hp", 0)) / mx, 0.0, Color(fill.r, fill.g, fill.b, a), C_HP_HI)
		# statut / latence
		var st := ""
		var sc := C_TEXT
		if not conn:
			st = _L("hud_disconnected"); sc = Color(0.7, 0.7, 0.7)
		elif down:
			st = _L("hud_downed"); sc = Color(1.0, 0.4, 0.35)
		if st != "":
			_text(Vector2(r.end.x - 4 * s, r.position.y + 16 * s), st, int(12 * s), sc, HORIZONTAL_ALIGNMENT_RIGHT, -1, 3)
		elif m.has("ping"):
			_signal(Vector2(r.end.x - 22 * s, r.position.y + 16 * s), int(m.ping), s)
		y += r.size.y + 6 * s

func _signal(at: Vector2, ping: int, s: float) -> void:
	var lv := 3 if ping < 80 else (2 if ping < 160 else 1)
	var col := Color(0.45, 0.95, 0.5) if lv == 3 else (Color(1.0, 0.85, 0.3) if lv == 2 else Color(1.0, 0.4, 0.3))
	for i in 3:
		var hh := (4.0 + 3.0 * i) * s
		draw_rect(Rect2(at + Vector2(i * 5 * s, -hh), Vector2(3.5 * s, hh)), col if i < lv else Color(1, 1, 1, 0.18))
	_text(at + Vector2(-40 * s, 0), "%d ms" % ping, int(11 * s), Color(col.r, col.g, col.b, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 36 * s, 2)

## Haut de la pile de messages (message bref, puis nom du lieu) : sous l'encart d'effet et l'objectif.
func message_top() -> float:
	var top := size.y * 0.15
	var gd = get_node_or_null("/root/GameData")
	if gd != null and gd.rfx.active() and boss.is_empty():
		top = maxf(top, room_fx_rect().end.y + 6.0)
	# La ligne d'objectif, en haut à gauche, dépasse souvent le milieu de l'écran.
	if column != null and is_instance_valid(column):
		var cs := column.get_combined_minimum_size()
		if column.position.x + cs.x > size.x * 0.5 - 180.0 * k():
			top = maxf(top, column.position.y + cs.y + 4.0)
	return top

## Nom du lieu : en haut, jamais au centre, où il couvrait le héros et les monstres à l'entrée d'une salle.
func location_rect() -> Rect2:
	var s := k()
	var w := _font.get_string_size(_loc_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24 * s)).x
	return Rect2(Vector2(size.x * 0.5 - w * 0.5, message_top() + 34.0 * s), Vector2(w, 30.0 * s))

func _draw_location() -> void:
	var s := k()
	var a := clampf(_loc_t / 0.6, 0.0, 1.0) * clampf((2.5 - _loc_t) / 0.3, 0.0, 1.0)
	var r := location_rect()
	var y := r.position.y + 23.0 * s
	# voile fondu sur les côtés : lisible sur la glace comme sur la lave, sans cadre de plus
	var mid := Color(0, 0, 0, 0.42 * a)
	var off := Color(0, 0, 0, 0.0)
	var g := r.grow_individual(70.0 * s, 2.0 * s, 70.0 * s, 4.0 * s)
	var cx := size.x * 0.5
	for q in [[g.position.x, cx], [g.end.x, cx]]:
		draw_polygon(PackedVector2Array([Vector2(q[0], g.position.y), Vector2(q[1], g.position.y), Vector2(q[1], g.end.y), Vector2(q[0], g.end.y)]),
			PackedColorArray([off, mid, mid, off]))
	_text(Vector2(0, y), _loc_text, int(24 * s), Color(1.0, 0.92, 0.78, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 5)
	var lc := Color(C_FRAME.r, C_FRAME.g, C_FRAME.b, 0.8 * a)
	for d in [-1.0, 1.0]:                  # filets courts de chaque côté, comme les alertes
		var x0: float = cx + d * (r.size.x * 0.5 + 12.0 * s)
		draw_line(Vector2(x0, y - 8.0 * s), Vector2(x0 + d * 36.0 * s, y - 8.0 * s), lc, 1.5)

func _draw_alert() -> void:
	var s := k()
	var a := clampf(_alert_t / 0.4, 0.0, 1.0) * clampf((2.0 - _alert_t) / 0.15, 0.0, 1.0)
	var y := size.y * 0.27
	# texte seul + ornements courts : pas de bandeau plein écran (il masquait le boss en NEXT)
	var fsz := 30.0 * s
	var tw := _font.get_string_size(_alert_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fsz)).x
	if tw > size.x * 0.56:                 # phrase longue (butin d'un coffre) : réduite, sinon elle couvre la colonne de gauche
		fsz *= size.x * 0.56 / tw
		tw = size.x * 0.56
	var lc := Color(_alert_col.r, _alert_col.g, _alert_col.b, 0.7 * a)
	draw_line(Vector2(size.x * 0.5 - tw * 0.5 - 60 * s, y - 9 * s), Vector2(size.x * 0.5 - tw * 0.5 - 12 * s, y - 9 * s), lc, 2.0)
	draw_line(Vector2(size.x * 0.5 + tw * 0.5 + 12 * s, y - 9 * s), Vector2(size.x * 0.5 + tw * 0.5 + 60 * s, y - 9 * s), lc, 2.0)
	var pop := 1.0 + 0.2 * clampf(1.0 - (2.0 - _alert_t) / 0.2, 0.0, 1.0)   # apparition « frappée »
	_text(Vector2(0, y + 2 * s), _alert_text, int(fsz * pop), Color(_alert_col.r, _alert_col.g, _alert_col.b, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)

# ------------------------------------------------------------------ icônes vectorielles (originales)
func _icon(kind: String, c: Vector2, r: float, a := 1.0) -> void:
	match kind:
		"gold":
			draw_circle(c, r, Color(0.55, 0.38, 0.08, a))
			draw_circle(c, r * 0.82, Color(1.0, 0.8, 0.28, a))
			draw_arc(c, r * 0.55, 0, TAU, 16, Color(0.75, 0.52, 0.12, a), maxf(1.0, r * 0.14))
			draw_circle(c + Vector2(-r, -r) * 0.3, r * 0.18, Color(1, 1, 0.85, 0.8 * a))
		"keys":
			var col := Color(0.95, 0.78, 0.35, a)
			draw_arc(c + Vector2(-r * 0.45, 0), r * 0.45, 0, TAU, 14, col, maxf(1.5, r * 0.22))
			draw_line(c, c + Vector2(r * 1.05, 0), col, maxf(1.5, r * 0.24))
			draw_line(c + Vector2(r * 0.7, 0), c + Vector2(r * 0.7, r * 0.45), col, maxf(1.5, r * 0.22))
			draw_line(c + Vector2(r * 1.0, 0), c + Vector2(r * 1.0, r * 0.35), col, maxf(1.5, r * 0.22))
		"bombs":
			draw_circle(c + Vector2(0, r * 0.12), r * 0.86, Color(0.02, 0.02, 0.03, a))
			draw_circle(c + Vector2(0, r * 0.12), r * 0.74, Color(0.2, 0.2, 0.24, a))
			draw_circle(c + Vector2(-r * 0.25, -r * 0.1), r * 0.2, Color(1, 1, 1, 0.3 * a))
			draw_line(c + Vector2(r * 0.3, -r * 0.55), c + Vector2(r * 0.65, -r * 0.95), Color(0.6, 0.45, 0.25, a), maxf(1.0, r * 0.16))
			draw_circle(c + Vector2(r * 0.68, -r * 0.98), r * 0.2 * (0.8 + 0.3 * sin(_t * 18.0)), Color(1.0, 0.7, 0.2, a))
		"relics":
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.2), c + Vector2(0, r), c + Vector2(-r * 0.8, -r * 0.2)])
			draw_colored_polygon(pts, Color(0.62, 0.3, 0.95, a))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.2), c + Vector2(0, -r * 0.05)]), Color(0.85, 0.65, 1.0, a))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.25, 0.08, 0.4, a), 1.2)

func _item_icon(item: int, c: Vector2, r: float, a := 1.0) -> void:
	match item:
		1:   # trousse de soin : coffret clair + croix rouge
			draw_rect(Rect2(c - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6)), Color(0.9, 0.88, 0.82, a))
			draw_rect(Rect2(c - Vector2(r * 0.22, r * 0.6), Vector2(r * 0.44, r * 1.2)), Color(0.8, 0.1, 0.12, a))
			draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.22), Vector2(r * 1.2, r * 0.44)), Color(0.8, 0.1, 0.12, a))
		2:   # bouclier : écu
			var pts := PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.8), c + Vector2(r * 0.85, -r * 0.8), c + Vector2(r * 0.8, r * 0.1), c + Vector2(0, r), c + Vector2(-r * 0.8, r * 0.1)])
			draw_colored_polygon(pts, Color(0.35, 0.55, 0.85, a))
			draw_polyline(PackedVector2Array(Array(pts) + [pts[0]]), Color(0.85, 0.9, 1.0, a), 2.0)
			draw_line(c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.8), Color(0.85, 0.9, 1.0, 0.7 * a), 2.0)
		3:   # surcharge : éclair
			var pts := PackedVector2Array([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)])
			draw_colored_polygon(pts, Color(1.0, 0.75, 0.2, a))
		4:   # clignement : spirale + traits
			for i in 3:
				draw_arc(c, r * (0.35 + 0.25 * i), _t * 2.0 + i, _t * 2.0 + i + PI * 1.3, 12, Color(0.7, 0.5, 1.0, a * (1.0 - 0.25 * i)), 2.0)
			draw_circle(c, r * 0.18, Color(0.9, 0.8, 1.0, a))
		_:
			draw_circle(c, r * 0.6, Color(0.8, 0.8, 0.8, a))

## Icône d'arme (0 = arme de classe : icône de la classe).
func _weapon_icon(w: int, c: Vector2, r: float, a := 1.0) -> void:
	var wood := Color(0.62, 0.42, 0.24, a)
	var steel := Color(0.8, 0.82, 0.88, a)
	match w:
		1:   # tromblon
			draw_line(c + Vector2(-r, r * 0.55), c + Vector2(-r * 0.3, r * 0.1), wood, r * 0.5)
			draw_line(c + Vector2(-r * 0.4, r * 0.15), c + Vector2(r * 0.6, -r * 0.4), steel, r * 0.32)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.45, -r * 0.55), c + Vector2(r * 0.65, -r * 0.2), c + Vector2(r * 1.1, -r * 0.25), c + Vector2(r * 0.7, -r * 0.95)]), Color(0.9, 0.7, 0.3, a))
		2:   # sceptre laser
			draw_line(c + Vector2(-r * 0.9, r * 0.9), c + Vector2(r * 0.3, -r * 0.3), Color(0.35, 0.33, 0.42, a), r * 0.24)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.55), c + Vector2(r * 1.0, -r), c + Vector2(r * 0.55, -r * 0.15)]), Color(1.0, 0.25, 0.35, a))
			draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.5, Color(1.0, 0.3, 0.4, 0.25 * a))
		3:   # boomerang
			draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.7), c + Vector2(-r * 0.1, -r * 0.7), c + Vector2(r, r * 0.4)]), wood, r * 0.42)
			for e in [Vector2(-r, r * 0.7), Vector2(r, r * 0.4)]:
				draw_circle(c + e, r * 0.24, steel)
		4:   # perceur
			draw_line(c + Vector2(-r, r), c + Vector2(r * 0.3, -r * 0.3), wood, r * 0.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.05, -r * 0.4), c + Vector2(r, -r), c + Vector2(r * 0.4, -r * 0.05)]), Color(0.35, 1.0, 0.8, a))
		5:   # faucheuse
			draw_line(c + Vector2(-r * 0.7, r), c + Vector2(r * 0.4, -r * 0.8), Color(0.3, 0.25, 0.35, a), r * 0.2)
			draw_arc(c + Vector2(-r * 0.2, r * 0.1), r * 1.0, -PI * 0.75, -PI * 0.12, 14, Color(0.6, 1.0, 0.8, a), r * 0.28)
		6:   # marteau
			draw_line(c + Vector2(-r * 0.8, r), c + Vector2(r * 0.2, -r * 0.2), wood, r * 0.24)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.5), c + Vector2(r * 0.25, -r * 1.1), c + Vector2(r * 0.95, -r * 0.3), c + Vector2(r * 0.25, r * 0.3)]), Color(0.8, 0.6, 0.35, a))
		7:   # arc du néant
			draw_arc(c + Vector2(-r * 0.5, 0), r, -PI * 0.42, PI * 0.42, 16, Color(0.72, 0.4, 1.0, a), r * 0.22)
			draw_line(c + Vector2(-r * 0.2, -r * 0.95), c + Vector2(-r * 0.2, r * 0.95), steel, 1.5)
			draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(r * 0.95, 0), Color(0.9, 0.75, 1.0, a), r * 0.12)
		8:   # sceptre stellaire
			draw_line(c + Vector2(-r * 0.9, r * 0.9), c + Vector2(r * 0.2, -r * 0.2), Color(0.3, 0.3, 0.5, a), r * 0.22)
			var sp := PackedVector2Array()
			for i in 10:
				sp.append(c + Vector2(r * 0.4, -r * 0.4) + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * r * (0.7 if i % 2 == 0 else 0.3))
			draw_colored_polygon(sp, Color(1.0, 0.9, 0.5, a))
		9:   # lame de la malédiction
			draw_line(c + Vector2(-r * 0.9, r * 0.9), c + Vector2(-r * 0.4, r * 0.4), wood, r * 0.22)
			draw_line(c + Vector2(-r * 0.65, r * 0.1), c + Vector2(-r * 0.1, r * 0.65), steel, r * 0.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, r * 0.25), c + Vector2(r, -r), c + Vector2(-r * 0.25, r * 0.5)]), Color(1.0, 0.25, 0.4, a))
		_:
			var ct := _class_tex(int(p.get("class", 0)))
			if ct:
				draw_texture_rect(ct, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))
			else:
				draw_line(c + Vector2(-r, r), c + Vector2(r, -r), steel, r * 0.25)

func _dash_icon(c: Vector2, r: float, a := 1.0) -> void:
	var col := Color(0.55, 0.9, 1.0, a)
	for i in 3:
		var o := Vector2(-r * 0.6 + i * r * 0.55, 0)
		draw_polyline(PackedVector2Array([c + o + Vector2(-r * 0.25, -r * 0.6), c + o + Vector2(r * 0.3, 0), c + o + Vector2(-r * 0.25, r * 0.6)]),
			Color(col.r, col.g, col.b, a * (0.45 + 0.27 * i)), maxf(2.0, r * 0.2))

# ------------------------------------------------------------------ effet de salle (bonus / malus)
## Cadre de l'encart d'effet de salle (les messages se rangent dessous).
func room_fx_rect() -> Rect2:
	var gd = get_node_or_null("/root/GameData")
	if gd == null or not gd.rfx.active():
		return Rect2()
	var s := k()
	var en: bool = int(gd.language) == 1
	var head: String = gd.rfx.title(en)
	if gd.rfx.left > 0.0:
		head += "  ·  %d s" % int(ceil(gd.rfx.left))
	var w := maxf(_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s)).x,
		_font.get_string_size(gd.rfx.desc(en), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x) + 58 * s
	# NEXT : l'objectif court en haut à gauche et peut dépasser le centre -> l'encart passe dessous.
	var top: float = 74.0 * s if _next_layout() else boss_bar_rect().position.y - 22 * s
	return Rect2(Vector2(size.x * 0.5 - w * 0.5, top), Vector2(w, 44 * s))

## Liseré coloré aux bords de l'écran (vert = bénéfique, rouge = néfaste) + encart : icône, nom,
## description, temps restant. Dessiné par le HUD -> identique en OG et en NEXT, solo et coop.
func _draw_room_fx() -> void:
	var gd = get_node_or_null("/root/GameData")
	if gd == null or not gd.rfx.active():
		return
	var s := k()
	var fx = gd.rfx
	var en: bool = int(gd.language) == 1
	var col: Color = fx.color()
	var age: float = (Time.get_ticks_msec() - int(fx.started_ms)) / 1000.0
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var depth := 34.0 * s
	var a0 := 0.16 + 0.07 * pulse + 0.3 * clampf(1.0 - age / 1.2, 0.0, 1.0)
	var cin := Color(col.r, col.g, col.b, 0.0)
	var cout := Color(col.r, col.g, col.b, a0)
	for q in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, depth), Vector2(0, depth)],
			[Vector2(0, size.y), size, Vector2(size.x, size.y - depth), Vector2(0, size.y - depth)],
			[Vector2.ZERO, Vector2(0, size.y), Vector2(depth, size.y), Vector2(depth, 0)],
			[Vector2(size.x, 0), size, Vector2(size.x - depth, size.y), Vector2(size.x - depth, 0)]]:
		draw_polygon(PackedVector2Array(q), PackedColorArray([cout, cout, cin, cin]))
	if not boss.is_empty():
		return
	var head: String = fx.title(en)
	var sub: String = fx.desc(en)
	if fx.left > 0.0:
		head += "  ·  %d s" % int(ceil(fx.left))
	var fs1 := int(17 * s)
	var fs2 := int(13 * s)
	var r := room_fx_rect()
	_frame(r, _bg(), Color(col.r, col.g, col.b, 0.85), 2.0)
	# icône : flèche montante (bonus) / descendante (malus) — lisible sans la couleur
	var c := r.position + Vector2(24 * s, 22 * s)
	var d := -1.0 if fx.good() else 1.0
	var rr := 11.0 * s
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, rr * d), c + Vector2(-rr, 0), c + Vector2(rr, 0)]), col)
	draw_rect(Rect2(c + Vector2(-rr * 0.4, -rr if d > 0.0 else 0.0), Vector2(rr * 0.8, rr)), col)
	_text(r.position + Vector2(46 * s, 18 * s), head, fs1, col.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	_text(r.position + Vector2(46 * s, 36 * s), sub, fs2, C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
