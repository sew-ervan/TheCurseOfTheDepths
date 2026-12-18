extends Node
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet
## === SECRET SETTINGS — « Le Laboratoire » =====================================
## Catégorie cachée d'options expérimentales/absurdes à EFFETS RÉELS.
## Principes (cf. mission) :
##  - chaque option a un effet réel et identifiable ;
##  - isolé du cœur du jeu : ne casse ni sauvegardes, ni commandes, ni multijoueur ;
##  - les options qui MODIFIENT le gameplay sont neutralisées en coop (client visuel OK).
## Déblocage : caché jusqu'à découverte (cliquer 7× le titre au menu principal).

const SAVE_PATH := "user://secret.cfg"

signal lab_unlocked_changed

var unlocked := false
var values: Dictionary = {}          # id -> bool|float (float = 0..100 pour les curseurs)

# --- Catalogue : id -> métadonnées ---------------------------------------------
# type: "toggle" (bool) | "slider" (0..100) ; def: défaut ; warn: "photo"|"audio"|""
# cat: "visuel" | "audio" | "interface" | "gameplay" ; gp: true = affecte le gameplay
const CATALOG := {
	# --- VISUEL (post-traitement plein écran, purement cosmétique) ---
	"inverted":   {"cat": "visuel", "type": "toggle", "def": false, "warn": "photo"},
	"rainbow":    {"cat": "visuel", "type": "slider", "def": 0.0,   "warn": "photo"},
	"wobble":     {"cat": "visuel", "type": "slider", "def": 0.0,   "warn": "photo"},
	"chroma":     {"cat": "visuel", "type": "slider", "def": 0.0,   "warn": ""},
	"mono":       {"cat": "visuel", "type": "toggle", "def": false, "warn": ""},
	# --- AUDIO ---
	"pitch":      {"cat": "audio", "type": "slider", "def": 50.0,  "warn": "audio"},   # 50=normal
	"sfx_random": {"cat": "audio", "type": "toggle", "def": false, "warn": "audio"},
	# --- INTERFACE ---
	"jiggle":     {"cat": "interface", "type": "toggle", "def": false, "warn": ""},
	"rainbow_ui": {"cat": "interface", "type": "toggle", "def": false, "warn": "photo"},
	# --- GAMEPLAY (neutralisé en coop) ---
	"game_speed": {"cat": "gameplay", "type": "slider", "def": 50.0,  "warn": "", "gp": true},  # 50=normal (x1)
	"player_size":{"cat": "gameplay", "type": "slider", "def": 50.0,  "warn": "", "gp": true},  # 50=normal (x1)
	"always_crit":{"cat": "gameplay", "type": "toggle", "def": false, "warn": "", "gp": true},
	"slippery":   {"cat": "gameplay", "type": "toggle", "def": false, "warn": "", "gp": true},
	"giant_dmg":  {"cat": "gameplay", "type": "toggle", "def": false, "warn": "", "gp": true},
}
const CAT_ORDER := ["visuel", "audio", "interface", "gameplay"]

# --- Libellés & descriptions (FR/EN) — ton volontairement décalé --------------
const LABELS := {
	"inverted":   {"fr": "Couleurs inversées", "en": "Inverted colors", "dfr": "Le monde en négatif. Tes yeux te remercieront… ou pas.", "den": "The world in negative. Your eyes will thank you… or not."},
	"rainbow":    {"fr": "Arc-en-ciel", "en": "Rainbow", "dfr": "L'écran cycle lentement toutes les couleurs. Mode fête foraine.", "den": "The screen slowly cycles every hue. Funfair mode."},
	"wobble":     {"fr": "Distorsion ondulante", "en": "Wobble distortion", "dfr": "L'image gondole comme sous l'eau.", "den": "The image ripples like underwater."},
	"chroma":     {"fr": "Aberration chromatique", "en": "Chromatic aberration", "dfr": "Décalage RVB façon vieille télé.", "den": "RGB split like an old TV."},
	"mono":       {"fr": "Vision monochrome", "en": "Monochrome", "dfr": "Tout en nuances de gris. Cinéma d'auteur.", "den": "All grayscale. Arthouse cinema."},
	"pitch":      {"fr": "Hauteur du son", "en": "Audio pitch", "dfr": "Grave (vaporwave) ↔ aigu (chipmunk). 50 = normal.", "den": "Deep (vaporwave) ↔ high (chipmunk). 50 = normal."},
	"sfx_random": {"fr": "Pitch aléatoire (SFX)", "en": "Random SFX pitch", "dfr": "Chaque bruitage sort à une hauteur imprévisible.", "den": "Every sound effect plays at an unpredictable pitch."},
	"jiggle":     {"fr": "Boutons gigoteurs", "en": "Jiggly buttons", "dfr": "Les boutons des menus n'arrêtent pas de frétiller.", "den": "Menu buttons won't stop wiggling."},
	"rainbow_ui": {"fr": "Interface arc-en-ciel", "en": "Rainbow UI", "dfr": "Titres et boutons changent de couleur en boucle.", "den": "Titles and buttons loop through colors."},
	"game_speed": {"fr": "Vitesse du jeu", "en": "Game speed", "dfr": "Ralenti badass ↔ accéléré cartoon. Solo. 50 = normal.", "den": "Badass slow-mo ↔ cartoon fast. Solo. 50 = normal."},
	"player_size":{"fr": "Taille du héros", "en": "Hero size", "dfr": "Minuscule ↔ titanesque. Solo. 50 = normal.", "den": "Tiny ↔ titanic. Solo. 50 = normal."},
	"always_crit":{"fr": "Toujours critique", "en": "Always crit", "dfr": "Tous tes coups sont critiques. Solo.", "den": "Every hit is a crit. Solo."},
	"slippery":   {"fr": "Sol glissant", "en": "Slippery floor", "dfr": "Tu glisses comme sur de la glace. Solo.", "den": "You slide like on ice. Solo."},
	"giant_dmg":  {"fr": "Dégâts géants", "en": "Giant damage", "dfr": "Les nombres de dégâts deviennent ÉNORMES. Solo.", "den": "Damage numbers become HUGE. Solo."},
}
const CAT_NAMES := {
	"visuel": {"fr": "Visuel", "en": "Visual"},
	"audio": {"fr": "Audio", "en": "Audio"},
	"interface": {"fr": "Interface", "en": "Interface"},
	"gameplay": {"fr": "Gameplay", "en": "Gameplay"},
}
func _en() -> bool:
	var gd = get_node_or_null("/root/GameData")
	return gd != null and gd.language == 1
func opt_name(id: String) -> String:
	var m: Dictionary = LABELS.get(id, {})
	return m.get("en" if _en() else "fr", id)
func opt_desc(id: String) -> String:
	var m: Dictionary = LABELS.get(id, {})
	return m.get("den" if _en() else "dfr", "")
func cat_name(c: String) -> String:
	var m: Dictionary = CAT_NAMES.get(c, {})
	return m.get("en" if _en() else "fr", c)
func opt_warn(id: String) -> String:
	return CATALOG.get(id, {}).get("warn", "")

var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in CATALOG:
		values[id] = CATALOG[id]["def"]
	load_secret()
	_build_overlay()

# ------------------------------------------------------------------ accès valeurs
func get_val(id: String):
	return values.get(id, CATALOG.get(id, {}).get("def", false))

func set_val(id: String, v) -> void:
	if not CATALOG.has(id):
		return
	values[id] = v
	save_secret()

func reset_all() -> void:
	for id in CATALOG:
		values[id] = CATALOG[id]["def"]
	save_secret()

func _b(id: String) -> bool:
	return bool(get_val(id))

func _s(id: String) -> float:
	return clampf(float(get_val(id)), 0.0, 100.0)

## Un effet qui modifie le gameplay est-il actif ET autorisé (solo uniquement) ?
func _gp_ok() -> bool:
	var nm = get_node_or_null("/root/NetManager")
	return nm == null or not nm.active

# ------------------------------------------------------------------ accès HOOKS
## Mappe un curseur 0..100 où 50 = NEUTRE (1.0) vers [lo .. 1.0 .. hi].
## Indispensable : au défaut (50), l'effet est exactement neutre (le jeu n'est pas altéré).
func _map50(v: float, lo: float, hi: float) -> float:
	if v <= 50.0:
		return lerpf(lo, 1.0, v / 50.0)
	return lerpf(1.0, hi, (v - 50.0) / 50.0)

## Multiplicateur de pitch global (SFX + musique) : 50=normal (0.55..1.8) (+ jitter SFX).
func pitch_mult(is_sfx: bool) -> float:
	var m := _map50(_s("pitch"), 0.55, 1.8)
	if is_sfx and _b("sfx_random"):
		m *= randf_range(0.7, 1.4)
	return m

## Échelle visuelle du joueur (curseur 50=normal) — solo uniquement.
func player_scale() -> float:
	if not _gp_ok():
		return 1.0
	return _map50(_s("player_size"), 0.5, 2.0)

## Vitesse de jeu (Engine.time_scale), 50=normal, solo uniquement (sinon désync coop).
func game_time_scale() -> float:
	if not _gp_ok():
		return 1.0
	return clampf(_map50(_s("game_speed"), 0.25, 2.0), 0.25, 2.0)

func always_crit() -> bool:
	return _gp_ok() and _b("always_crit")

func slippery() -> bool:
	return _gp_ok() and _b("slippery")

func dmg_text_scale() -> float:
	return 2.4 if (_gp_ok() and _b("giant_dmg")) else 1.0

func jiggle() -> bool:
	return _b("jiggle")

func rainbow_ui() -> bool:
	return _b("rainbow_ui")

## Teinte arc-en-ciel courante (pour titres/boutons si rainbow_ui).
func rainbow_color() -> Color:
	return Color.from_hsv(fmod(_t * 0.25, 1.0), 0.55, 1.0)

# ------------------------------------------------------------------ post-traitement
func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 95                      # au-dessus du jeu (0) et des menus (10)
	_layer.set_meta("fullscreen_fx", true)
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE    # ne bloque jamais les clics
	_mat = ShaderMaterial.new()
	var sh := load("res://assets/shaders/secret_lab.gdshader")
	if sh != null:
		_mat.shader = sh
		_rect.material = _mat
	_layer.add_child(_rect)
	_rect.visible = false

func _any_visual() -> bool:
	return _b("inverted") or _b("mono") or _s("rainbow") > 0.5 or _s("wobble") > 0.5 or _s("chroma") > 0.5 or _b("rainbow_ui")

func _process(delta: float) -> void:
	_t += delta
	# Vitesse de jeu (solo) appliquée en continu, remise à 1 sinon.
	var desired := game_time_scale()
	if absf(Engine.time_scale - desired) > 0.001:
		Engine.time_scale = desired
	# Pitch de la musique (live).
	var gd = get_node_or_null("/root/GameData")
	if gd != null and gd.get("_music") != null:
		gd._music.pitch_scale = pitch_mult(false)
	# Post-traitement visuel.
	if _rect == null:
		return
	var on := _any_visual()
	_rect.visible = on
	if on and _mat != null:
		_mat.set_shader_parameter("invert", 1.0 if _b("inverted") else 0.0)
		_mat.set_shader_parameter("desat", 1.0 if _b("mono") else 0.0)
		var rb := _s("rainbow") / 100.0
		_mat.set_shader_parameter("hue", fmod(_t * 0.15 * rb, 1.0) if rb > 0.005 else 0.0)
		_mat.set_shader_parameter("wobble", _s("wobble") / 100.0)
		_mat.set_shader_parameter("chroma", _s("chroma") / 100.0)
		_mat.set_shader_parameter("t", _t)

# ------------------------------------------------------------------ déblocage
func unlock_lab() -> void:
	if unlocked:
		return
	unlocked = true
	save_secret()
	lab_unlocked_changed.emit()

# ------------------------------------------------------------------ persistance
func save_secret() -> void:
	if GameData.sandbox:
		return   # script outil headless : état du labo réel jamais réécrit
	var c := ConfigFile.new()
	c.set_value("lab", "unlocked", unlocked)
	for id in values:
		c.set_value("values", id, values[id])
	c.save(SAVE_PATH)

func load_secret() -> void:
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, SAVE_PATH) != OK:
		return
	unlocked = bool(c.get_value("lab", "unlocked", false))
	for id in CATALOG:
		if c.has_section_key("values", id):
			var v = c.get_value("values", id)
			if CATALOG[id]["type"] == "slider":
				values[id] = clampf(float(v), 0.0, 100.0)
			else:
				values[id] = bool(v)
