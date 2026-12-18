extends Node
## Singleton global (autoload). Équivalent des membres "meta" et réglages de la
## classe Game du C++ : classe choisie, difficulté, or méta, langue, et la mise
## en place de l'InputMap (les keybinds étaient des InputAction dans le C++).

enum PlayerClass { KNIGHT, ASSASSIN, MAGE, BERSERKER, RANGER, PALADIN }
enum Difficulty { EASY, MEDIUM, HARD }
enum Language { FR, EN }

const CLASS_COUNT := 6
const CLASS_NAMES_FR := ["Guerrier", "Assassin", "Mage", "Berserker", "Rôdeur", "Paladin"]
const CLASS_NAMES_EN := ["Knight", "Assassin", "Mage", "Berserker", "Ranger", "Paladin"]

const WORLD_COUNT := 7          # 7 mondes dans la rotation (le 7e = L'Abysse, ajouté en Godot)
func current_world() -> int:
	return loop_count % WORLD_COUNT

## Or versé au campement de CHAQUE joueur quand un monde coop est vaincu (les deux modes).
func coop_win_gold() -> int:
	return 40 + 15 * current_world()

# Reliques passives (butin des coffres/trésors) : effets cumulables.
const RELICS := ["speed", "health", "damage", "crit", "armor", "multishot", "lifesteal", "regen", "greed"]
const RELIC_NAMES := {
	"speed": {"fr": "Bottes d'Hermès (+vitesse)", "en": "Hermes Boots (+speed)"},
	"health": {"fr": "Cœur de Démon (+PV max)", "en": "Demon Heart (+max HP)"},
	"damage": {"fr": "Griffe Sanglante (+dégâts)", "en": "Bloody Claw (+damage)"},
	"crit": {"fr": "Trèfle Chanceux (+critique)", "en": "Lucky Clover (+crit)"},
	"armor": {"fr": "Écaille de Golem (+armure)", "en": "Golem Scale (+armor)"},
	"multishot": {"fr": "Œil Multiple (+2 projectiles, cumulable)", "en": "Multi Eye (+2 shots, stacks)"},
	"lifesteal": {"fr": "Amulette Vampirique (vol de vie)", "en": "Vampiric Amulet (lifesteal)"},
	"regen": {"fr": "Ankh Régénérant (régén lente)", "en": "Regen Ankh (slow regen)"},
	"greed": {"fr": "Bourse du Gredin (+50% or)", "en": "Greed Purse (+50% gold)"},
}
## Reliques à effet BINAIRE (drapeau) : un seul exemplaire est utile, un doublon serait « mort ».
## Les autres sont cumulables (numériques, ou multishot qui empile +2 par exemplaire).
const RELIC_UNIQUE := ["lifesteal", "regen", "greed"]
func relic_name(id: String) -> String:
	var lang := "en" if language == Language.EN else "fr"
	return RELIC_NAMES.get(id, {}).get(lang, id)
## Relique aléatoire. Si `owned` est fourni, on évite de retirer une relique à effet binaire
## déjà possédée (ramassage mort) ; repli sur le pool complet si elles sont toutes possédées.
## `capped` : reliques dont la stat est déjà au PLAFOND P3 chez ce joueur (vitesse 360, crit 75 %) —
## leur effet serait nul, on les écarte aussi (cf. Player.capped_relics()).
func random_relic(owned: Array = [], capped: Array = []) -> String:
	var pool: Array = []
	for r in RELICS:
		if r in RELIC_UNIQUE and r in owned:
			continue
		if r in capped:
			continue
		pool.append(r)
	if pool.is_empty():
		pool = RELICS.duplicate()
	return pool[randi() % pool.size()]

func class_display(idx: int) -> String:
	var arr := CLASS_NAMES_EN if language == Language.EN else CLASS_NAMES_FR
	return arr[clampi(idx, 0, arr.size() - 1)]

## Chemin de la texture (spritesheet marche) d'une classe, avec repli si l'art dédié
## n'existe pas encore. Utilisé par Player, les statues du hub, etc.
## Icône de classe (vrai art vectoriel original, cf. assets/ui/classes/).
const CLASS_ICON_NAMES := ["knight", "assassin", "mage", "berserker", "ranger", "paladin"]
func class_icon_path(idx: int) -> String:
	var i := clampi(idx, 0, CLASS_ICON_NAMES.size() - 1)
	return "res://assets/ui/classes/%s.png" % CLASS_ICON_NAMES[i]

## Portrait de classe (création ORIGINALE interne, cf. tools/gen_char_portraits.gd).
func class_portrait_path(idx: int) -> String:
	var i := clampi(idx, 0, CLASS_ICON_NAMES.size() - 1)
	return "res://assets/characters/portraits/portrait_%s.png" % CLASS_ICON_NAMES[i]

func has_class_portrait(idx: int) -> bool:
	return ResourceLoader.exists(class_portrait_path(idx))

## Portrait de boss (création ORIGINALE interne : gen_char_portraits pour 0/1, gen_boss_portraits
## pour 2..5), indexé par monde (0..5).
const BOSS_PORTRAIT_NAMES := ["boss_roi_gobelin", "boss_roi_liche", "boss_reine_demoniaque",
	"boss_roi_golem", "boss_aetherax", "boss_le_createur"]
func boss_portrait_path(world_idx: int) -> String:
	var i := clampi(world_idx, 0, BOSS_PORTRAIT_NAMES.size() - 1)
	return "res://assets/bosses/%s.png" % BOSS_PORTRAIT_NAMES[i]

func has_boss_portrait(world_idx: int) -> bool:
	return ResourceLoader.exists(boss_portrait_path(world_idx))

func class_texture_path(idx: int) -> String:
	var base := ["player_knight", "player_assassin", "player_mage", "player_berserker", "player_ranger", "player_paladin"]
	var fallback := ["player_knight", "player_assassin", "player_mage", "player_knight", "player_assassin", "player_knight"]
	var i := clampi(idx, 0, base.size() - 1)
	var p := "res://assets/textures/%s.png" % base[i]
	return p if ResourceLoader.exists(p) else "res://assets/textures/%s.png" % fallback[i]

## Jeu d'animations dessinées (idle/walk/attack/hurt/death) d'une classe — SOURCE UNIQUE
## pour le joueur, l'aperçu du lobby et les statuts. Repli "soldier" si le pack dédié manque.
func class_char_set(idx: int) -> String:
	match idx:
		PlayerClass.MAGE:
			if has_char_set("wizard"): return "wizard"
		PlayerClass.RANGER:
			if has_char_set("huntress"): return "huntress"
		PlayerClass.ASSASSIN:
			if has_char_set("martial_hero"): return "martial_hero"
		PlayerClass.BERSERKER:
			if has_char_set("fantasy_warrior"): return "fantasy_warrior"
		PlayerClass.PALADIN:
			if has_char_set("hero_knight"): return "hero_knight"
	return "soldier"

# Explications détaillées par classe (affichées au campement près des statues).
const CLASS_DESC_FR := [
	"GUERRIER — Le pilier\nPV {hp} · Dégâts {dmg} · Armure {arm} · Vitesse {spd}\nMêlée équilibrée, résistant. Idéal pour débuter : pardonne les erreurs.\nPassif « Garde » : dégâts subis réduits (-35 %) sous 40 % de PV.\n+ Encaisse bien   − Lent, ni distance ni esquive",
	"ASSASSIN — La lame véloce\nPV {hp} · Dégâts {dmg} · Crit {crit}% · Vitesse {spd}\nSeule classe avec ESQUIVE (Espace). Très rapide, gros critiques, mais fragile.\nPassif « Frappe de l'ombre » : la 1re attaque après un dash est CRITIQUE.\n+ Mobilité & burst critique   − PV faibles, punitif",
	"MAGE — Le canon de verre\nPV {hp} · Dégâts {dmg} · Vitesse {spd} · À DISTANCE\nAttaque à distance dès le départ. Contrôle l'espace mais s'effondre au contact.\nPassif « Canalisation » : chaque 4e projectile est un critique garanti.\n+ Distance native   − Le plus fragile, aucune armure",
	"BERSERKER — La brute\nPV {hp} · Dégâts {dmg} · Armure {arm} · Vitesse {spd} · RÉGÉN\nMeilleurs dégâts de mêlée + régénération passive. Ultra-agressif.\nPassif « Rage » : plus tes PV sont bas, plus tu frappes fort (jusqu'à +50 %).\n+ Dégâts & soin passif   − Ni distance ni esquive",
	"RÔDEUR — L'archer mobile\nPV {hp} · Dégâts {dmg} · Crit {crit}% · Vitesse {spd} · À DISTANCE\nTire une volée de 3 flèches à cadence rapide. Rapide et polyvalent.\n+ Cadence & mobilité   − PV modestes",
	"PALADIN — Le rempart sacré\nPV {hp} · Dégâts {dmg} · Armure {arm} · Vitesse {spd} · RÉGÉN\nTank par excellence : grosse vie, armure ET régénération. Lent mais tenace.\nPassif « Lumière » : soin à chaque élimination.\n+ Survie maximale   − Lent, dégâts moyens",
]
const CLASS_DESC_EN := [
	"KNIGHT — The Pillar\nHP {hp} · DMG {dmg} · Armor {arm} · Speed {spd}\nBalanced melee, tough. Great for beginners: forgives mistakes.\nPassive 'Guard': incoming damage reduced (-35%) below 40% HP.\n+ Soaks damage well   − Slow, no ranged or dash",
	"ASSASSIN — The Swift Blade\nHP {hp} · DMG {dmg} · Crit {crit}% · Speed {spd}\nOnly class with DASH (Space). Very fast, high crit, but fragile.\nPassive 'Shadow Strike': first attack after a dash is a CRIT.\n+ Mobility & crit burst   − Low HP, punishing",
	"MAGE — The Glass Cannon\nHP {hp} · DMG {dmg} · Speed {spd} · RANGED\nRanged from the start. Controls space but collapses on contact.\nPassive 'Channel': every 4th projectile is a guaranteed crit.\n+ Native ranged   − Frailest, no armor",
	"BERSERKER — The Brute\nHP {hp} · DMG {dmg} · Armor {arm} · Speed {spd} · REGEN\nHighest melee damage + passive regen. Ultra-aggressive.\nPassive 'Rage': the lower your HP, the harder you hit (up to +50%).\n+ Damage & self-heal   − No ranged or dash",
	"RANGER — The Mobile Archer\nHP {hp} · DMG {dmg} · Crit {crit}% · Speed {spd} · RANGED\nFires a fast 3-arrow volley. Fast and versatile.\n+ Fire rate & mobility   − Modest HP",
	"PALADIN — The Holy Bulwark\nHP {hp} · DMG {dmg} · Armor {arm} · Speed {spd} · REGEN\nThe ultimate tank: big HP, armor AND regen. Slow but resilient.\nPassive 'Light': heal on every kill.\n+ Maximum survival   − Slow, average damage",
]
## Statistiques de BASE des classes : SOURCE UNIQUE, lue par Player._apply_class_stats et par les
## fiches du campement (elles affichaient encore les valeurs d'avant les rééquilibrages).
const CLASS_STATS := [
	{"hp": 185, "dmg": 23.0, "spd": 165.0, "arm": 15, "crit": 5, "ranged": false},    # Guerrier : polyvalent robuste
	{"hp": 70, "dmg": 15.0, "spd": 250.0, "arm": 4, "crit": 22, "ranged": false},     # Assassin : esquive, gros critiques, fragile
	{"hp": 70, "dmg": 28.0, "spd": 200.0, "arm": 0, "crit": 10, "ranged": true},      # Mage : distance native, aucune armure (60 PV / 24 avant, cf. BALANCE.md)
	{"hp": 140, "dmg": 27.0, "spd": 190.0, "arm": 7, "crit": 15, "ranged": false},    # Berserker : gros dégâts et régénération
	{"hp": 82, "dmg": 16.0, "spd": 220.0, "arm": 4, "crit": 18, "ranged": true},      # Rôdeur : volée rapide, peu robuste
	{"hp": 170, "dmg": 21.0, "spd": 172.0, "arm": 14, "crit": 8, "ranged": false},    # Paladin : résistant, régénération légère
]

func class_desc(idx: int) -> String:
	var arr := CLASS_DESC_EN if language == Language.EN else CLASS_DESC_FR
	var st: Dictionary = CLASS_STATS[clampi(idx, 0, CLASS_STATS.size() - 1)]
	var num := {"hp": st.hp, "dmg": int(st.dmg), "spd": int(st.spd), "arm": st.arm, "crit": st.crit}
	return String(arr[clampi(idx, 0, arr.size() - 1)]).format(num)

# --- Dimensions d'une salle (reprises du C++ : murs à 40..1560 x 40..1160) ---
const ROOM_SIZE := Vector2(1600, 1216)
const WALL_MARGIN := 40.0

# --- Salles séparées (coop) : les salles sont juxtaposées horizontalement ; on
#     déduit la salle d'une entité à partir de sa position x. En solo tout se passe
#     dans la salle 0, donc rétro-compatible. ---
const ROOM_GAP := 400.0
func room_stride() -> float:
	return ROOM_SIZE.x + ROOM_GAP
func room_index_at(x: float) -> int:
	return int(floor(x / room_stride()))
func room_origin(i: int) -> Vector2:
	return Vector2(i * room_stride(), 0.0)

# --- Sélection courante / méta-progression ---
var selected_class: PlayerClass = PlayerClass.KNIGHT
var difficulty: Difficulty = Difficulty.MEDIUM
var language: Language = Language.FR
var loop_count: int = 0          # boucle New Game+
var nightmare_mode := false       # affrontement spécial « Le Reflet » (monde nocturne, fin de boucle)
var meta_gold: int = 0
var meta_armor_bonus: int = 0

# --- Réglages audio (0..100 comme le C++) ---
var master_volume: float = 80.0   # volume général (bus Master)
var music_volume: float = 50.0
var sfx_volume: float = 50.0
# --- Interface / affichage ---
var damage_numbers: bool = true   # nombres de dégâts flottants au-dessus des ennemis
var show_minimap: bool = true     # affichage de la mini-carte dans le HUD
var fullscreen: bool = false

# --- Réglages VIDÉO (modèle moderne : mode fenêtré + résolution séparés) ---
var window_mode: int = 0         # 0 Fenêtré, 1 Fenêtré sans bordure, 2 Plein écran (exclusif)
var resolution_idx: int = 0      # index dans RESOLUTIONS (utilisé en mode Fenêtré)
var display_mode: int = 0        # LEGACY (ancien réglage combiné) : migré au chargement
var vsync: bool = true
var fps_limit_idx: int = 1       # 0:30  1:60  2:144  3:illimité
var shaders_enabled: bool = true # effet de glow (WorldEnvironment)
## Densité de particules 0-3 (GfxProfile.PARTICLES). `high_particles` reste lisible partout : « assez
## de particules pour l'ambiance » ; l'écrire règle le niveau correspondant (anciens réglages, tests).
var particle_level: int = 2
var high_particles: bool:
	get: return particle_level >= 1
	set(v): particle_level = 2 if v else 0
var torch_shadows: int = 1        # OG : 0 sans ombre portée, 1 douces, 2 très douces
var shot_lights: int = 4          # OG : projectiles lumineux simultanés
const Gfx := preload("res://scripts/GfxProfile.gd")
var dark_lighting: bool = true   # ambiance sombre (torche) vs éclairage complet
var dynamic_lights: bool = true  # torche du joueur (PointLight2D)

## Les effets « cinématiques » du monde (HDR 2D + glow + étalonnage post) ÉCLAIRCISSENT les
## zones éclairées mais ASSOMBRISSENT le reste : ils ont besoin de la torche dynamique pour
## éclairer la scène. Sans elle (dynamic_lights OFF), le pipeline HDR écrase le donjon en NOIR
## (bug « la musique joue mais rien ne s'affiche »). On couple donc ces effets à la torche :
## pas de torche -> rendu plat lumineux (toujours jouable), au lieu d'un écran noir.
func world_fx() -> bool:
	return shaders_enabled and dynamic_lights
var hd_characters: bool = true   # vraies animations dessinées (pack Soldier) pour le joueur
# --- Réglages GAMEPLAY (feel, repris de la version SFML) ---
var screen_shake: bool = true
var hit_stop: bool = true
var footprints: bool = true
# --- Réglages ACCESSIBILITÉ (#13) ---
var text_scale: float = 1.0       # 0.85 / 1.0 / 1.2 / 1.4 (taille des textes d'UI)
var colorblind: int = 0           # 0 aucun, 1 protanopie, 2 deutéranopie, 3 tritanopie
const TEXT_SCALES := [0.85, 1.0, 1.2, 1.4]

# --- Mode de RENDU : OG (2D d'origine, défaut, intact) / NEXT (couche 3D, scripts/next/) ---
# Option A : la SIMULATION reste 2D (mêmes règles, même réseau, mêmes sauvegardes) ; NEXT n'est
# qu'une couche de rendu 3D indépendante qui LIT l'état 2D. Phase 0 : salle du boss uniquement
# (ailleurs le rendu OG s'affiche). Clé absente = OG -> anciennes sauvegardes de réglages inchangées.
enum RenderMode { OG, NEXT }
var render_mode: int = RenderMode.OG
## Profil du rendu 3D NEXT : 0 Faible, 1 Moyen, 2 Élevé, 3 Ultra (valeurs : scripts/GfxProfile.gd).
var next_quality: int = 2

# --- MOBILE (Android) : contrôles tactiles + profil adapté ---
# touch_mode : 0 auto (tactile seulement sur appareil mobile), 1 forcé (tablette PC / essai), 2 désactivé.
var touch_mode: int = 0
var touch_opacity: float = 0.55        # 0.2 → 0.9
var touch_scale: float = 1.0           # 0.75 → 1.5 (taille des commandes)
var touch_left_handed: bool = false    # inverse les côtés (joystick à droite)
var touch_layout: Dictionary = {}      # id -> Vector2 (position NORMALISÉE 0..1, personnalisée)
var touch_sizes: Dictionary = {}       # id -> facteur propre à une commande (0.6 → 1.8)
# État temps réel du pad d'attaque tactile (écrit par TouchControls, lu par Player — local seulement).
var touch_aim := Vector2.ZERO
var touch_aim_active := false
var aim_marker := true               # petit chevron devant le héros : le curseur étant caché en combat
var touch_attack := false
var touch_shoot := false
var touch_live := false               # commandes tactiles affichées (en jeu) -> Player ignore le clic émulé

func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func touch_controls_enabled() -> bool:
	match touch_mode:
		1: return true
		2: return false
	return is_mobile()

## Premier lancement SUR MOBILE (pas de settings.cfg) : profil sobre et lisible plutôt que les
## défauts PC (shaders/lumières dynamiques coûteux en énergie, textes trop petits sur 6").
func apply_mobile_defaults() -> void:
	text_scale = 1.2
	apply_recommended_gfx()
	fps_limit_idx = 1          # 60 i/s (batterie / chauffe)
	screen_shake = true
	shake_intensity = 70.0
	window_mode = 2            # plein écran natif
var rumble_enabled: bool = true   # vibration manette (confort)
# --- Enrichissement des réglages (options réellement fonctionnelles) ---
var show_fps: bool = false          # compteur de FPS (coin haut-gauche)
var shake_intensity: float = 100.0  # intensité des secousses d'écran (0..150 %, 100 = normal)
var ui_volume: float = 50.0         # volume des sons d'INTERFACE (séparé des SFX)
var rumble_intensity: float = 100.0 # intensité de la vibration manette (0..150 %)
var brightness: float = 100.0       # luminosité du monde (70..130 %)
const DISPLAY_SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]  # legacy
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_VALUES := [30, 60, 144, 0]

# Méta persistante (progression entre les sessions).
var max_loop: int = 0
var tutorial_seen: bool = false   # onboarding montré une fois (persisté dans meta.cfg)

# Améliorations permanentes du forgeron (niveaux achetés avec meta_gold).
var meta_upgrades: Dictionary = {"health": 0, "damage": 0, "armor": 0, "speed": 0, "guard": 0}
# P3 — encadrement des stats : chaque amélioration a un NIVEAU MAX, pour empêcher un farm
# d'or illimité de rendre le joueur excessivement fort trop tôt (avant il n'y avait aucun
# plafond). Bonus total borné = health +160, damage +24, armor +18, speed +60.
const UPGRADE_DEFS := {
	"health": {"fr": "Vitalité (+20 PV)", "en": "Vitality (+20 HP)", "per": 20, "base": 50},
	"damage": {"fr": "Puissance (+3 dégâts)", "en": "Power (+3 dmg)", "per": 3, "base": 60},
	"armor": {"fr": "Armure (+3)", "en": "Armor (+3)", "per": 3, "base": 55},
	"speed": {"fr": "Célérité (+12 vitesse)", "en": "Swiftness (+12 speed)", "per": 12, "base": 45},
	"guard": {"fr": "Bouclier (+6 endurance de garde)", "en": "Shield (+6 guard)", "per": 6, "base": 45},
}
## NIVEAU MAX des statistiques : 10 pendant la première boucle, +10 par boucle NG+ ATTEINTE (record du
## profil). Le bonus par niveau décroît à chaque tranche : monter reste utile sans exploser les chiffres.
const UPGRADE_STEP := 10
const UPGRADE_TIER_CAP := 9                       # 100 niveaux au plus
const UPGRADE_FALLOFF := [1.0, 0.6, 0.45, 0.35, 0.3]   # valeur d'un niveau selon sa tranche de 10
func best_ng_tier() -> int:
	return clampi(maxi(max_loop, loop_count) / WORLD_COUNT, 0, UPGRADE_TIER_CAP)
func upgrade_cap() -> int:
	return UPGRADE_STEP * (1 + best_ng_tier())
# Plafonds de stats de run (jouabilité / anti-trivialisation). Reliques & maîtrise d'arme restent
# utiles jusqu'à ces bornes ; au-delà, l'excédent est écrêté (cap, pas suppression).
const MAX_CRIT_PCT := 60          # (refonte équilibrage : 75 -> 60) crit jamais garanti (reste une chance, pas une certitude)
const CRIT_MULT := 1.8            # (2,0 -> 1,8) un critique reste un vrai pic, sans doubler tout le débit
const SHADOW_MULT := 2.5          # Frappe de l'ombre (Assassin) : identité conservée (2,6 -> 2,5)
const MULTISHOT_SIDE := 0.45      # projectiles latéraux d'Œil Multiple (avant : pleins dégâts, ×7 au contact)
const MULTISHOT_MAX := 3          # exemplaires comptés
const FOUND_WEAPON_MULT := 0.75   # arme de tir ramassée par une classe de MÊLÉE (elle frappe en plus)

## DÉGÂTS EFFECTIFS : le bonus cumulé (forge + reliques) compte plein jusqu'à +100 % de la base de la
## classe, puis à moitié jusqu'à +200 %, puis au quart — borné à +200 % effectifs. Les builds offensifs
## restent les plus forts, mais +40 de reliques sur une base de 16 ne multiplie plus le débit par 4.
func soft_damage(base: float, total: float) -> float:
	if base <= 0.0 or total <= base:
		return total
	var r := (total - base) / base
	var eff := minf(r, 1.0) + 0.5 * clampf(r - 1.0, 0.0, 1.0) + 0.25 * maxf(0.0, r - 2.0)
	return base * (1.0 + minf(eff, 2.0))

## Monstres ordinaires : progression par monde (0-6), puis pente adoucie en NG+ (pas d'éponges).
func enemy_hp_curve(loop: int) -> float:
	return 1.0 + 0.55 * mini(loop, WORLD_COUNT - 1) + 0.45 * maxi(0, loop - WORLD_COUNT + 1)
func enemy_dmg_curve(loop: int) -> float:
	return 1.0 + 0.32 * mini(loop, WORLD_COUNT - 1) + 0.24 * maxi(0, loop - WORLD_COUNT + 1)

## Coop : PV selon l'effectif (1 / 2 / 3 / 4 joueurs). Le boss suit la puissance RÉELLE du groupe.
func coop_boss_hp(n: int) -> float:
	return 1.0 + 0.8 * maxi(0, n - 1)          # 1 / 1,8 / 2,6 / 3,4
func coop_enemy_hp(n: int) -> float:
	return 1.0 + 0.4 * maxi(0, n - 1)          # 1 / 1,4 / 1,8 / 2,2 (le nombre d'ennemis monte aussi)
const MAX_PLAYER_SPEED := 360.0   # px/s : très rapide mais contrôlable (base classes 165-250)

# --- #9a : Arbre de déblocages du forgeron (perks permanents, payés en meta_gold) ---
# Chaque nœud a un coût, un prérequis (id, "" = racine) et un effet appliqué au début de run.
var unlocks: Dictionary = {}   # id -> true
const UNLOCK_DEFS := {
	"bombs":  {"cost": 80,  "prereq": "",      "fr": "Sacoche de bombes (+2 bombes au départ)", "en": "Bomb pouch (+2 starting bombs)"},
	"relic":  {"cost": 220, "prereq": "",      "fr": "Pacte du forgeron (1 relique au départ)", "en": "Smith's pact (start with 1 relic)"},
	"dash":   {"cost": 180, "prereq": "bombs", "fr": "Bottes lestes (esquive pour toutes les classes)", "en": "Nimble boots (dash for all classes)"},
	"magnet": {"cost": 120, "prereq": "bombs", "fr": "Aimant à or (ramassage à distance)", "en": "Gold magnet (wider pickup range)"},
	"revive": {"cost": 350, "prereq": "relic", "fr": "Amulette de renaissance (auto-revie 1×/run, solo)", "en": "Rebirth amulet (self-revive 1×/run, solo)"},
	"crit":   {"cost": 260, "prereq": "dash",  "fr": "Œil affûté (+10% critique)", "en": "Keen eye (+10% crit)"},
	"familiar": {"cost": 300, "prereq": "magnet", "fr": "Familier (allié qui frappe les ennemis)", "en": "Familiar (ally that strikes foes)"},
}
const UNLOCK_ORDER := ["bombs", "magnet", "dash", "crit", "familiar", "relic", "revive"]

# === Forgeron étendu (2026-12) : maîtrise d'arme, runes de reforge, éclats, paliers ===
# ÉCLATS DE FORGE : ressource de run gagnée en battant des boss, dépensée au forgeron. Persistée.
var meta_shards: int = 0
# MAÎTRISE par type d'arme (0..cap) : effets RÉELS en combat (dégâts/cadence/crit), lus par Player.
var weapon_mastery: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0, 8: 0, 9: 0}
# RUNE de reforge par type d'arme ("" = aucune) : UNE spécialisation bornée (pas de résultat absurde).
var weapon_rune: Dictionary = {0: "", 1: "", 2: "", 3: "", 4: "", 5: "", 6: "", 7: "", 8: "", 9: ""}
# PALIER du forgeron (0..3) : débloqué par des boss battus + coût ; ouvre reforge/recettes/maîtrise+.
var forge_tier: int = 0
# Recette « Pacte de reliques renforcé » : reliques de départ supplémentaires (solo), lues par Player.
var forge_extra_relics: int = 0

const ARSENAL := preload("res://scripts/Arsenal.gd")
const WEAPON_IDS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]   # BASIC, SHOTGUN, LASER, BOOMERANG, PIERCER, puis les armes NG+
const WEAPON_MASTERY_MAX := 5
const WEAPON_MASTERY_DMG := 0.08           # +8 % dégâts / niveau (cap +40 %)
const WEAPON_MASTERY_CDR := 0.05           # +5 % cadence / niveau (cooldown ×(1-0.05·lvl))
const WEAPON_MASTERY_CRIT := 2             # +2 % crit / niveau
# Runes (ensemble BORNÉ) : chacune réutilise un levier de combat EXISTANT (pas de stat fictive).
const RUNE_IDS := ["power", "swift", "keen", "leech"]
const RUNE_DEFS := {
	"power": {"fr": "Rune de Puissance (+12 % dégâts)", "en": "Power Rune (+12% damage)"},
	"swift": {"fr": "Rune de Célérité (+12 % cadence)", "en": "Swift Rune (+12% attack speed)"},
	"keen":  {"fr": "Rune Acérée (+8 % critique)", "en": "Keen Rune (+8% crit)"},
	"leech": {"fr": "Rune Vampirique (+1 soin / attaque)", "en": "Leech Rune (+1 heal / strike)"},
}
# Paliers de forge : condition RÉELLE (boss distincts battus) + coût (or + éclats).
const FORGE_TIER_DEFS := [
	{"fr": "Forge de campement", "en": "Camp forge"},   # tier 0 (départ)
	{"boss": 1, "gold": 150, "shards": 2, "fr": "Atelier (reforge débloquée)", "en": "Workshop (reforge unlocked)"},
	{"boss": 3, "gold": 350, "shards": 5, "fr": "Fonderie (maîtrise +1, recettes)", "en": "Foundry (mastery +1, recipes)"},
	{"boss": 5, "gold": 700, "shards": 9, "fr": "Grande Forge (maîtrise max, recettes avancées)", "en": "Great Forge (max mastery, advanced recipes)"},
]
# Recettes de fabrication : effets PERMANENTS réutilisant des systèmes existants. tier = palier requis.
const RECIPE_DEFS := {
	"exchange": {"tier": 1, "gold": 0,   "shards": 5, "give_gold": 260, "repeat": true,
		"fr": "Fonte d'éclats → 260 or", "en": "Smelt shards → 260 gold"},
	"temper_all": {"tier": 2, "gold": 220, "shards": 6, "repeat": true,
		"fr": "Trempe générale : +1 maîtrise à TOUTES les armes", "en": "Mass temper: +1 mastery to ALL weapons"},
	"relic_pact": {"tier": 3, "gold": 500, "shards": 10, "repeat": true, "cap": 2,
		"fr": "Pacte de reliques renforcé : +1 relique de départ (max 2)", "en": "Greater relic pact: +1 starting relic (max 2)"},
}
const RECIPE_ORDER := ["exchange", "temper_all", "relic_pact"]

# --- #9b : Run quotidienne + classement local ---
var daily_mode := false                 # true = descente à graine du jour, scorée
var daily_scores: Dictionary = {}       # "AAAA-MM-JJ" -> meilleur score

# --- #9c : Modificateurs NG+ (un de plus par palier de cycle, cumulatifs) ---
const NGPLUS_MODS := [
	{"id": "swift",  "fr": "Ennemis rapides (+15% vitesse)", "en": "Swift foes (+15% speed)"},
	{"id": "tough",  "fr": "Ennemis coriaces (+20% PV)", "en": "Tough foes (+20% HP)"},
	{"id": "scarce", "fr": "Soins réduits (-30%)", "en": "Scarce healing (-30%)"},
	{"id": "elites", "fr": "Invasion d'élites (+chance)", "en": "Elite invasion (+chance)"},
	{"id": "greed",  "fr": "Cupidité (boutique +25%)", "en": "Greed (shop +25%)"},
]

# --- #10 : Succès locaux (Steam plus tard, cf. STEAM_INTEGRATION.md) ---
signal achievement_unlocked(id)
var achievements: Dictionary = {}   # id -> true (débloqués)
## Catalogue de succès (chargé de assets/data/achievements.json, GÉNÉRÉ par tools/achievements [Go]).
## Conditions ÉVALUÉES génériquement (stat >= need) contre _eval_stats() (méta + run).
var ach_catalog: Dictionary = {}    # id -> entrée {cat, hidden, name_fr/en, desc_fr/en, stat, need, goal, title_fr/en}
var ach_order: Array = []           # ids dans l'ordre du catalogue
## Compteurs PERSISTANTS (lifetime) alimentés par les hooks de jeu — base des conditions de succès.
var meta_stats: Dictionary = {}     # total_kills, chests_opened, boss_w0..6, class_0..5, world_0..6, ...
## Titres cosmétiques débloqués par certains succès (AUCUN impact gameplay).
var earned_titles: Array = []       # [id, ...]
var active_title: String = ""       # id du titre actif (profil / lobby)
var boss_no_hit: bool = false       # vrai tant que le joueur n'a pas été touché pendant le combat de boss courant

# Remap clavier : action -> keycode (remplace les défauts ZQSD pour ces actions).
var key_binds: Dictionary = {}
# Remap manette : action -> index de bouton JOY_BUTTON_* (remplace le défaut pour ces actions).
var joy_binds: Dictionary = {}
const REBINDABLE := ["move_up", "move_down", "move_left", "move_right",
	"attack", "shoot", "block",
	"dash", "interact", "active_item", "bomb", "weapon_next", "inventory"]

# Graine RNG de la partie (runs variés mais reproductibles).
var run_seed: int = 0

const SETTINGS_PATH := "user://settings.cfg"
const META_PATH := "user://meta.cfg"
const RUN_PATH := "user://run.cfg"
const DAILY_RUN_PATH := "user://run_daily.cfg"   # défi du jour : il remplaçait la partie normale en cours
var run_slot_daily := false                      # emplacement de la descente en cours (fixé à son départ)
func run_path(daily := run_slot_daily) -> String:
	return DAILY_RUN_PATH if daily else RUN_PATH

## Monde suivant. Au plafond (50 boucles, borne des sauvegardes et du réseau) on reste dans la dernière
## boucle en gardant l'ordre des mondes : sans lui, la reprise ramenait à un autre monde que l'affiché.
const MAX_LOOP := WORLD_COUNT * 50
func advance_loop() -> void:
	loop_count += 1
	if loop_count > MAX_LOOP:
		loop_count -= WORLD_COUNT

# Rempli par Main avant d'instancier World pour reprendre une partie en cours.
var pending_run: Dictionary = {}

# Stuff conservé d'un monde à l'autre au sein d'une MÊME run (vidé à la mort / nouvelle partie).
var carried_loadout: Dictionary = {}
func clear_loadout() -> void:
	carried_loadout = {}

## NOUVELLE run (équivalent de Game::restart() du jeu C++ d'origine : m_loopCount = 0).
## Le portage avait perdu ce reset : après une mort / « Jouer » / « Recommencer », on repartait au
## monde déjà atteint — mais seulement si l'appli n'avait pas été relancée (loop_count non
## sauvegardé = 0 au lancement). Comportement désormais constant : une nouvelle run = monde 1.
## (La progression NG+ d'une run se fait par les victoires de monde, inchangée.)
## « tier » : boucle choisie (bornée aux boucles débloquées) ; 0 = monde 1 de la première boucle.
func start_new_run(tier := 0) -> void:
	loop_count = clampi(tier, 0, unlocked_tier()) * WORLD_COUNT
	nightmare_mode = false
	run_slot_daily = daily_mode
	clear_loadout()

## Stuff à restaurer depuis une sauvegarde de run (reprise). Données DURCIES (fichier modifiable) :
## seules les reliques connues sont gardées, nombre borné, bombes bornées. Vide si la sauvegarde
## est antérieure à l'ajout des reliques (aucun changement de comportement dans ce cas).
func loadout_from_run(d: Dictionary) -> Dictionary:
	var raw = d.get("player_relics", null)
	if not (raw is Array):
		return {}
	var rel: Array = []
	for r in raw:
		if r is String and r in RELICS and rel.size() < 64:
			rel.append(r)
	var wps: Array = []          # armes possédées (absent des sauvegardes antérieures : liste vide)
	var rw = d.get("player_weapons", [])
	if rw is Array:
		for x in rw:
			if (x is int or x is float) and int(x) >= 1 and int(x) < WEAPON_IDS.size() and not int(x) in wps:
				wps.append(int(x))
	var shs: Array = []          # boucliers (absents des sauvegardes antérieures)
	var rs = d.get("player_shields", [])
	if rs is Array:
		for x in rs:
			if (x is int or x is float) and ARSENAL.SHIELDS.has(int(x)) and not int(x) in shs:
				shs.append(int(x))
	var sh := int(d.get("player_shield", 0)) if d.get("player_shield", 0) is int or d.get("player_shield", 0) is float else 0
	return {
		"relics": rel,
		"shields": shs,
		"shield": sh if sh in shs else (0 if d.has("player_shield") else -1),
		"weapons": wps,
		"bombs": clampi(int(d.get("player_bombs", 0)), 0, 99),
		"weapon": clampi(int(d.get("player_weapon", 0)), 0, WEAPON_IDS.size() - 1),
		"item": clampi(int(d.get("player_item", 0)), 0, 4),   # Player.ActiveItem : NONE..BLINK
		"gold": maxi(0, int(d.get("player_gold", 0))),
		"hp_bonus": RUN_SAVE._int(d, "player_hp_bonus", 0, -2000, 2000),
		"revive_used": str(d.get("player_revive_used", false)) == "true",
	}

# --- Statistiques de la descente courante (écran de fin de run) ---
var run_stats: Dictionary = {}
func reset_run_stats() -> void:
	run_stats = {"kills": 0, "elites": 0, "rooms": 0, "gold": 0, "damage": 0,
		"max_combo": 0, "start_ms": Time.get_ticks_msec()}
	combo = 0
	_combo_t = 0.0
	curse_taint = 0          # #11 : la corruption du cycle-malédiction repart à zéro à chaque run
func stat_add(key: String, amount: int = 1) -> void:
	run_stats[key] = int(run_stats.get(key, 0)) + amount
	if daily_mode:
		check_daily_objective()   # suivi de l'objectif du jour (seuils)

# --- Combo de kills : enchaîner des éliminations rapides fait monter un multiplicateur.
const COMBO_WINDOW := 3.0
var combo := 0
var _combo_t := 0.0
signal combo_milestone(n)          # émis tous les 10 kills enchaînés (récompense l'agressivité)

## Élimination : incrémente le combo (fenêtre de 3 s) et suit le record de la run.
func register_kill() -> void:
	combo += 1
	_combo_t = COMBO_WINDOW
	if combo > int(run_stats.get("max_combo", 0)):
		run_stats["max_combo"] = combo
		meta_max("max_combo_ever", combo)   # record de combo persistant (succès)
	if combo % 10 == 0:             # palier atteint : petit bonus + feedback (géré par World)
		combo_milestone.emit(combo)

## Brise le combo (le joueur a été touché) : la tension récompense l'agressivité prudente.
func break_combo() -> void:
	combo = 0
	_combo_t = 0.0

func _process(delta: float) -> void:
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			combo = 0
	_update_fps_counter()
	_watch_perf(delta)


## Compteur de FPS optionnel (coin haut-gauche), créé à la demande.
var _fps_layer: CanvasLayer
var _fps_label: Label
func _update_fps_counter() -> void:
	if not show_fps:
		if _fps_layer != null:
			_fps_layer.visible = false
		return
	if _fps_layer == null:
		_fps_layer = CanvasLayer.new()
		_fps_layer.layer = 90
		add_child(_fps_layer)
		_fps_label = Label.new()
		# Coin BAS-gauche : le haut-gauche porte le HUD de jeu (monde, PV, objectif) -> plus de chevauchement.
		_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_fps_label.offset_left = 12; _fps_label.offset_top = -34
		_fps_label.offset_right = 620; _fps_label.offset_bottom = -8
		_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fps_label.add_theme_font_size_override("font_size", 18)
		_fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
		_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_fps_label.add_theme_constant_override("outline_size", 4)
		_fps_layer.add_child(_fps_label)
	_fps_layer.visible = true
	_fps_label.text = perf_line()
func run_elapsed_sec() -> int:
	if run_stats.is_empty():
		return 0
	return int((Time.get_ticks_msec() - int(run_stats.get("start_ms", Time.get_ticks_msec()))) / 1000)
func run_time_str() -> String:
	var s := run_elapsed_sec()
	return "%d:%02d" % [s / 60, s % 60]

# Musique à FONDU ENCHAÎNÉ : deux lecteurs qui se croisent (l'un baisse, l'autre monte) ->
# plus de coupure brutale. `_music_cur` = lecteur actif ; les deux sont sur le bus Music
# (volume joueur appliqué par le bus ; le fondu agit sur volume_db du lecteur, en plus).
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_cur: AudioStreamPlayer
var _music_fade_tw: Tween
const MUSIC_SILENT_DB := -60.0
var _current_music := ""

## Diagnostic de lancement (mission « rétablir le lancement »). Trace chaque étape du
## passage menu -> gameplay pour localiser une éventuelle panne. DÉSACTIVÉ par défaut dans
## un build distribué (release) ; activable même en release via l'argument `--launchdebug`.
## N'affiche aucune donnée sensible : seulement des étapes de lancement nommées.
var launch_debug := false

## Journalise une étape de lancement si le diagnostic est actif. `detail` reste non sensible.
func launch_step(step: String, detail: String = "") -> void:
	if launch_debug:
		if detail != "":
			print("[LAUNCH] %s — %s" % [step, detail])
		else:
			print("[LAUNCH] %s" % step)

# --- Journal de sécurité / anti-triche (Phase 3) ------------------------------
## Tampon circulaire BORNÉ d'événements de sécurité suspects (RPC forgés, valeurs hors
## plage, anomalies de déplacement…). Objectif : COMPRENDRE un incident, PAS sanctionner
## automatiquement. On ne stocke AUCUNE donnée personnelle ni secret : seulement un type
## d'événement, un identifiant de peer (nombre) et un détail technique non sensible. Rotation :
## garde les SEC_LOG_MAX derniers (anti-croissance mémoire). Local au poste (ici, l'hôte).
const SEC_LOG_MAX := 200
var _sec_events: Array = []       # [{t:int, ev:String, peer:int, detail:String}]
var _sec_counts: Dictionary = {}  # ev -> nombre cumulé d'occurrences
var _sec_peer_strikes: Dictionary = {} # peer -> score de suspicion cumulé (jamais un bannissement)

## Journal sur disque (Phase 8/20) : persistance pour analyse POST-incident, avec ROTATION et
## LIMITE DE STOCKAGE (jamais de croissance disque non bornée). 1 fichier courant + 1 archive
## -> ~512 KiB au total maximum. N'écrit AUCUNE donnée personnelle ni secret (type d'événement,
## id de peer numérique, détail technique uniquement).
var sec_file := "user://security.log"          # les tests le placent dans un dossier temporaire
func sec_file_prev() -> String:
	return sec_file + ".1"
const SEC_FILE_MAX := 256 * 1024   # 256 KiB par fichier -> ~512 KiB avec l'archive
## Au plus tant de lignes par minute sur disque : chaque ligne ouvre le fichier, et un client modifié
## pouvait en provoquer des milliers par seconde chez l'hôte. Les compteurs en mémoire restent complets.
const SEC_LINES_PER_MIN := 60
var _sec_window := -1
var _sec_lines := 0

## Enregistre un événement de sécurité. `peer` = id réseau concerné (0 = local/inconnu).
## N'applique AUCUNE sanction : simple trace exploitable pour analyse.
func sec_log(ev: String, peer: int = 0, detail: String = "") -> void:
	var t := int(Time.get_unix_time_from_system())
	_sec_events.append({"t": t, "ev": ev, "peer": peer, "detail": detail})
	if _sec_events.size() > SEC_LOG_MAX:
		_sec_events.pop_front()
	_sec_counts[ev] = int(_sec_counts.get(ev, 0)) + 1
	if peer > 1:                                   # les clients (>1) accumulent un score de suspicion
		_sec_peer_strikes[peer] = int(_sec_peer_strikes.get(peer, 0)) + 1
	if t / 60 != _sec_window:
		_sec_window = t / 60
		_sec_lines = 0
	_sec_lines += 1
	if _sec_lines > SEC_LINES_PER_MIN:
		return
	_sec_write_disk(t, ev, peer, detail)
	if OS.is_debug_build() or ("--secdebug" in OS.get_cmdline_args()):
		print("[SEC] ev=%s peer=%d %s" % [ev, peer, detail])

## Ajoute une ligne au journal disque, avec rotation si le fichier courant dépasse la limite.
## Robuste : tout échec d'I/O est ignoré (le journal mémoire reste la source primaire).
func _sec_write_disk(t: int, ev: String, peer: int, detail: String) -> void:
	if sandbox and sec_file.begins_with("user://"):
		return      # script outil : le vrai journal du joueur n'est jamais touché
	# `detail` est déjà technique (nombres) mais on retire tabulations/sauts de ligne par sûreté.
	var safe := detail.replace("\t", " ").replace("\n", " ").substr(0, 200)
	var line := "%d\t%s\tpeer=%d\t%s\n" % [t, ev, peer, safe]
	# Rotation : si le fichier courant atteint la limite, il devient l'archive (écrase l'ancienne).
	if FileAccess.file_exists(sec_file):
		var fr := FileAccess.open(sec_file, FileAccess.READ)
		if fr != null:
			var sz := fr.get_length()
			fr.close()
			if sz >= SEC_FILE_MAX:
				if FileAccess.file_exists(sec_file_prev()):
					DirAccess.remove_absolute(sec_file_prev())
				DirAccess.rename_absolute(sec_file, sec_file_prev())
	var f: FileAccess
	if FileAccess.file_exists(sec_file):
		f = FileAccess.open(sec_file, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(sec_file, FileAccess.WRITE)
	if f != null:
		f.store_string(line)
		f.close()

## Résumé des compteurs par type d'événement (pour un rapport / une revue).
func sec_summary() -> Dictionary:
	return {"counts": _sec_counts.duplicate(), "peer_strikes": _sec_peer_strikes.duplicate(), "total": _sec_events.size()}

## Score de suspicion d'un peer (nombre d'événements suspects attribués). Jamais un bannissement
## automatique : sert à prioriser une revue manuelle / un signalement.
func sec_peer_score(peer: int) -> int:
	return int(_sec_peer_strikes.get(peer, 0))

## Signalement MANUEL d'un joueur (Phase 9) : enregistre une plainte, sans sanction.
func sec_report_player(peer: int, reason: String = "manual") -> void:
	sec_log("player_reported", peer, reason)

func _ready() -> void:
	launch_debug = OS.is_debug_build() or ("--launchdebug" in OS.get_cmdline_args())
	_setup_input_map()
	load_ach_catalog()          # catalogue de succès (généré par tools/achievements)
	load_daily_catalog()        # défis quotidiens (générés par tools/daily)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	# ALWAYS : la musique (et son fondu) continue pendant la PAUSE du jeu.
	_music_a.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_a)
	add_child(_music_b)
	_music_cur = _music_a
	_setup_audio_buses()
	_setup_sfx()
	load_settings()
	apply_deadzone()            # zone morte des sticks (défaut si pas de sauvegarde)
	load_meta()
	check_achievements()        # rattrape les succès déjà remplis au lancement
	apply_audio_volumes()
	apply_video()
	apply_colorblind()
	# Détection manette : icône coin haut-droit, mise à jour au branchement/débranchement.
	Input.joy_connection_changed.connect(func(_device, connected):
		if connected:
			_ensure_joy_mappings()
		_update_gamepad_indicator())
	_ensure_joy_mappings()
	_update_gamepad_indicator()
	if is_mobile():
		setup_mobile_ui.call_deferred()

# ------------------------------------------------------------------ mobile : UI adaptée au toucher
## Trois adaptations RÉELLES de l'interface sur téléphone (sans effet sur PC) :
##  1. ZONES SÛRES : chaque couche d'interface (HUD, menus, dialogues, popups) est ramenée dans la
##     zone sûre de l'écran (encoche, coins arrondis, barre gestuelle) par une mise à l'échelle
##     uniforme + décalage de la couche entière -> ancrages et entrées tactiles restent justes.
##     Les couches d'EFFET plein écran (filtres, fondus, brume, bandes ciné) gardent tout l'écran :
##     elles portent la méta « fullscreen_fx » (ou layer < 5 : monde, post-traitement, rendu 3D).
##  2. CIBLES TACTILES : tout bouton d'interface mesure au moins 48 dp de haut (recommandation
##     Android Material, ≈ 7,6 mm) quel que soit l'écran (converti via le DPI réel).
##  3. ÉNERGIE : 30 i/s hors action (menus, lobby, jeu en pause) ; la limite choisie en jeu.
var mobile_ui_test := false          # tests : force ces adaptations hors mobile
var safe_area_test := Rect2()        # tests : zone sûre simulée (coordonnées canvas) ; vide = réelle
var dpi_test := 0.0                  # tests : DPI simulé ; 0 = réel
var _mobile_ui_on := false
const TOUCH_TARGET_DP := 48.0
const MENU_FPS := 30

## Colonne du HUD (haut-gauche) : les lignes (salle, PV, objectif, objet…) s'EMPILENT selon leur
## hauteur réelle -> aucun chevauchement quelle que soit la taille du texte (option 120 %, profil
## mobile) ou une ligne qui passe sur 2 lignes (défi quotidien ajouté à l'objectif).
func hud_column(layer: CanvasLayer) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.position = Vector2(20, 14)
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(col)
	return col

func mobile_ui_active() -> bool:
	return _mobile_ui_on

func setup_mobile_ui() -> void:
	if _mobile_ui_on:
		return
	_mobile_ui_on = true
	get_tree().node_added.connect(_on_node_added_mobile)
	get_viewport().size_changed.connect(refit_safe_ui)   # rotation / redimensionnement
	var tick := Timer.new()
	tick.wait_time = 0.5
	tick.process_mode = Node.PROCESS_MODE_ALWAYS   # GameData est figé en pause : ce minuteur, non
	tick.timeout.connect(_update_power_save)
	add_child(tick)
	tick.start()
	var ts := _TouchScroller.new()
	ts.gd = self
	ts.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ts)
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		_fit_layer(n)
	for n in get_tree().root.find_children("*", "BaseButton", true, false):
		_touch_min(n)

## Zone sûre en coordonnées du CANVAS (1280×720 étiré). Écran entier si l'API est absente ou
## aberrante (même garde-fou que les commandes tactiles).
func ui_safe_rect() -> Rect2:
	var full := get_viewport().get_visible_rect()
	if safe_area_test.size != Vector2.ZERO:
		return safe_area_test.intersection(full)
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return full
	var k := full.size / win
	var r := Rect2(safe.position * k, safe.size * k).intersection(full)
	if r.size.x < full.size.x * 0.6 or r.size.y < full.size.y * 0.6:
		return full
	return r

func _is_ui_layer(l: CanvasLayer) -> bool:
	return l.layer >= 5 and not bool(l.get_meta("fullscreen_fx", false)) and not l.has_method("_safe_rect")

func _on_node_added_mobile(n: Node) -> void:
	if n is CanvasLayer:
		_fit_layer.call_deferred(n)      # différé : le numéro de couche / la méta sont posés après
	elif n is BaseButton:
		_touch_min.call_deferred(n)

func _fit_layer(l) -> void:
	if l == null or not is_instance_valid(l) or not (l is CanvasLayer) or not _is_ui_layer(l):
		return
	var full := get_viewport().get_visible_rect()
	var s := ui_safe_rect()
	var k := minf(s.size.x / full.size.x, s.size.y / full.size.y)
	l.scale = Vector2(k, k)
	l.offset = s.position + (s.size - full.size * k) * 0.5
	if not l.is_in_group("safe_ui"):
		l.add_to_group("safe_ui")
	# Les FONDS d'écran, eux, débordent de la zone sûre : sans cela une bande du jeu restait visible
	# à côté de l'encoche et sous la barre de gestes.
	for c in l.get_children():
		if (c is ColorRect or c is TextureRect) and c.anchor_right - c.anchor_left == 1.0 and c.anchor_bottom - c.anchor_top == 1.0:
			c.offset_left = -full.size.x * 0.2
			c.offset_right = full.size.x * 0.2
			c.offset_top = -full.size.y * 0.2
			c.offset_bottom = full.size.y * 0.2

func refit_safe_ui() -> void:
	for l in get_tree().get_nodes_in_group("safe_ui"):
		_fit_layer(l)

## Hauteur minimale d'un bouton (canvas px) = 48 dp physiques, bornée pour rester raisonnable.
func touch_target_px() -> float:
	var dpi := dpi_test if dpi_test > 0.0 else float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = 160.0
	var win_h := float(DisplayServer.window_get_size().y)
	var canvas_h := get_viewport().get_visible_rect().size.y
	if win_h <= 0.0:
		win_h = canvas_h
	var px_window := TOUCH_TARGET_DP * dpi / 160.0
	return clampf(px_window * canvas_h / win_h, 40.0, 96.0)

func _touch_min(b) -> void:
	if b == null or not is_instance_valid(b) or not (b is BaseButton):
		return
	# Au doigt, pas de survol pour deviner ce qui se touche : tout bouton a un cadre visible.
	if b is Button and not (b is CheckBox or b is CheckButton) and not b.flat and not b.has_theme_stylebox_override("normal"):
		UI.style_button(b)
	# Seuls les boutons PLACÉS PAR UN CONTENEUR (menus, listes) grandissent : un bouton posé à la main
	# (ancré à un coin) grandirait hors de l'écran et sa position a été choisie exprès.
	if not (b.get_parent() is Container):
		return
	var t := touch_target_px()
	if b.custom_minimum_size.y < t:
		b.custom_minimum_size.y = t

## Économie d'énergie : 30 i/s quand rien ne bouge (menus, lobby, pause), sinon la limite réglée.
func _update_power_save() -> void:
	if not _mobile_ui_on:
		return
	var idle: bool = get_tree().paused or get_tree().get_nodes_in_group("players").is_empty()
	var want: int = MENU_FPS if idle else FPS_VALUES[clampi(fps_limit_idx, 0, 3)]
	if want != 0 and FPS_VALUES[clampi(fps_limit_idx, 0, 3)] != 0:
		want = mini(want, FPS_VALUES[clampi(fps_limit_idx, 0, 3)])
	if Engine.max_fps != want:
		Engine.max_fps = want

# ------------------------------------------------------------------ audio
## Crée les bus Music/SFX et pose un égaliseur sur la musique : MOINS d'aigu,
## PLUS de basses (règle le "son 8-bit qui casse les oreilles" nativement).
func _setup_audio_buses() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	var mi := AudioServer.get_bus_index("Music")
	while AudioServer.get_bus_effect_count(mi) > 0:
		AudioServer.remove_bus_effect(mi, 0)
	var eq := AudioEffectEQ10.new()
	# 31,62,125,250,500,1k,2k,4k,8k,16k Hz -> basses boostées, aigus atténués.
	var gains := [3.0, 4.0, 4.0, 2.0, 0.0, 0.0, -2.0, -4.0, -8.0, -10.0]
	for i in gains.size():
		eq.set_band_gain_db(i, gains[i])
	AudioServer.add_bus_effect(mi, eq)
	_music_a.bus = "Music"
	_music_b.bus = "Music"

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")

const SFX := {
	"attack": preload("res://assets/sounds/attack.wav"),
	"hit": preload("res://assets/sounds/hit.wav"),
	"collect": preload("res://assets/sounds/collect.wav"),
	"gameover": preload("res://assets/sounds/gameover.wav"),
	"victory": preload("res://assets/sounds/victory.wav"),
	"room_clear": preload("res://assets/sounds/room_clear.ogg"),
	"room_fail": preload("res://assets/sounds/room_fail.ogg"),
	# SFX générés localement (algorithme sfxr, outils libres).
	"sfx_coin": preload("res://assets/sounds/sfx_coin.wav"),
	"sfx_shoot": preload("res://assets/sounds/sfx_shoot.wav"),
	"sfx_hit": preload("res://assets/sounds/sfx_hit.wav"),
	"sfx_hurt": preload("res://assets/sounds/sfx_hurt.wav"),
	"sfx_explosion": preload("res://assets/sounds/sfx_explosion.wav"),
	"sfx_powerup": preload("res://assets/sounds/sfx_powerup.wav"),
	"sfx_blip": preload("res://assets/sounds/sfx_blip.wav"),
	"sfx_dash": preload("res://assets/sounds/sfx_dash.wav"),
	"sfx_boss_roar": preload("res://assets/sounds/sfx_boss_roar.wav"),
	# SFX ORIGINAUX synthétisés hors ligne (tools/sfxgen, Go — CC0). Identité par classe
	# (mêlée lourde/légère, flèche, sort, lumière, ombre, bouclier) + variété d'impacts.
	"sfx_melee_heavy": preload("res://assets/sounds/sfx_melee_heavy.wav"),
	"sfx_slash_light": preload("res://assets/sounds/sfx_slash_light.wav"),
	"sfx_arrow": preload("res://assets/sounds/sfx_arrow.wav"),
	"sfx_magic": preload("res://assets/sounds/sfx_magic.wav"),
	"sfx_holy": preload("res://assets/sounds/sfx_holy.wav"),
	"sfx_rage": preload("res://assets/sounds/sfx_rage.wav"),
	"sfx_shadow": preload("res://assets/sounds/sfx_shadow.wav"),
	"sfx_shield": preload("res://assets/sounds/sfx_shield.wav"),
	"sfx_impact_light": preload("res://assets/sounds/sfx_impact_light.wav"),
	"sfx_impact_heavy": preload("res://assets/sounds/sfx_impact_heavy.wav"),
	"sfx_crit": preload("res://assets/sounds/sfx_crit.wav"),
	"sfx_hit_boss": preload("res://assets/sounds/sfx_hit_boss.wav"),
	"sfx_kill": preload("res://assets/sounds/sfx_kill.wav"),
	# Bouclier, armes NG+ et transformation de boss (tools/sfxgen, sons en couches).
	"sfx_block": preload("res://assets/sounds/sfx_block.wav"),
	"sfx_parry": preload("res://assets/sounds/sfx_parry.wav"),
	"sfx_guard_break": preload("res://assets/sounds/sfx_guard_break.wav"),
	"sfx_reaper": preload("res://assets/sounds/sfx_reaper.wav"),
	"sfx_quake": preload("res://assets/sounds/sfx_quake.wav"),
	"sfx_void": preload("res://assets/sounds/sfx_void.wav"),
	"sfx_star": preload("res://assets/sounds/sfx_star.wav"),
	"sfx_curse": preload("res://assets/sounds/sfx_curse.wav"),
	"sfx_transform": preload("res://assets/sounds/sfx_transform.wav"),
}
var _sfx_players: Array = []
var _sfx_idx := 0

func _setup_sfx() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)

func play_sfx(name: String, volume_db: float = 0.0) -> void:
	if not SFX.has(name) or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	p.stream = SFX[name]
	p.volume_db = volume_db
	p.pitch_scale = Secret.pitch_mult(true)   # « Laboratoire » : pitch/aléa éventuel
	# Légère variation de hauteur sur les sons TRÈS répétés → moins mécanique/lassant.
	if name in VARIED_SFX:
		p.pitch_scale *= randf_range(0.93, 1.07)
	p.play()

## Sons fréquents qui gagnent une micro-variation de hauteur (anti-répétition).
const VARIED_SFX := ["hit", "attack", "collect", "sfx_dash", "coin",
	"sfx_melee_heavy", "sfx_slash_light", "sfx_arrow", "sfx_magic",
	"sfx_impact_light", "sfx_impact_heavy", "sfx_crit", "sfx_kill",
	"sfx_block", "sfx_reaper", "sfx_quake", "sfx_void", "sfx_star", "sfx_curse"]

## Petit son d'UI (navigation/validation des menus), plus discret.
## Volume d'interface réglable séparément des SFX (50 = défaut).
func play_ui() -> void:
	play_sfx("collect", -8.0 + (ui_volume - 50.0) * 0.26)

func apply_audio_volumes() -> void:
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(master_volume / 100.0, 0.0001, 1.0)))  # Master
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, linear_to_db(clampf(music_volume / 100.0, 0.0001, 1.0)))
	if si >= 0:
		AudioServer.set_bus_volume_db(si, linear_to_db(clampf(sfx_volume / 100.0, 0.0001, 1.0)))

# Musiques de boss par monde (à télécharger depuis mintodog, cf. AUDIO_CREDITS.md).
# Repli sur music_boss.ogg si le fichier n'est pas présent.
const BOSS_MUSIC := [
	"res://assets/sounds/boss_w0.ogg",  # Roi Gobelin      -> Hard Boss Battle 1
	"res://assets/sounds/boss_w1.ogg",  # Roi Liche        -> Trance Boss Battle
	"res://assets/sounds/boss_w2.ogg",  # Reine Démoniaque -> Hard Battle 2
	"res://assets/sounds/boss_w3.ogg",  # Roi Golem        -> Hard Dungeon
	"res://assets/sounds/boss_w4.ogg",  # Aetherax         -> Heavy Battle 1
	"res://assets/sounds/boss_w5.ogg",  # Le Créateur      -> Heavy Boss Battle 1
	"res://assets/sounds/boss_w6.ogg",  # L'Ombre Primordiale (final) -> Heavy Boss Battle 2
]
func boss_music(world_idx: int) -> String:
	return BOSS_MUSIC[clampi(world_idx, 0, BOSS_MUSIC.size() - 1)]

## Joue une piste. Si le fichier n'existe pas, tente `fallback` (pour rester compatible
## tant que les nouveaux fichiers ne sont pas déposés). `loop=false` pour un jingle.
## Musique d'ambiance par biome (composée algorithmiquement, assets/audio/music/).
## Repli sur la piste de monde existante pour les biomes sans ambiance dédiée.
const BIOME_MUSIC := {0: "amb_cavern", 1: "amb_ice", 2: "amb_hell",
	3: "amb_stone", 4: "amb_ether", 5: "amb_divine", 6: "amb_abyss"}
func biome_music(biome: int) -> String:
	if BIOME_MUSIC.has(biome):
		var p := "res://assets/audio/music/%s.ogg" % BIOME_MUSIC[biome]
		if ResourceLoader.exists(p):
			return p
	return "res://assets/sounds/music_world.ogg"

## Joue une piste avec FONDU ENCHAÎNÉ depuis la musique en cours. `fade` = durée du croisement
## (s) : adaptée au contexte par l'appelant (monde ~1.2, entrée boss ~0.7, retour lobby ~1.4,
## jingle ~0.5). Ne relance pas une piste déjà en cours. Gère les changements rapides (le fondu
## précédent est repris sans coupure). Le volume JOUEUR reste géré par le bus Music.
func play_music(path: String, fallback: String = "", loop: bool = true, fade: float = 1.2) -> void:
	var use := path
	if not ResourceLoader.exists(use):
		use = fallback
		if use == "" or not ResourceLoader.exists(use):
			return   # aucun fichier disponible : on ne change pas la musique
	# Déjà en cours (et le lecteur actif joue) -> ne rien faire (pas de redémarrage).
	if use == _current_music and _music_cur != null and _music_cur.playing:
		return
	_current_music = use
	var stream := load(use)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = loop
	# Pas encore de musique (démarrage à froid) : lance directement sans croisement audible.
	var cold: bool = _music_cur == null or not _music_cur.playing
	var nxt: AudioStreamPlayer = _music_b if _music_cur == _music_a else _music_a
	var cur: AudioStreamPlayer = _music_cur
	nxt.stream = stream
	nxt.volume_db = MUSIC_SILENT_DB if not cold else 0.0
	nxt.play()
	# Reprend proprement un fondu en cours (changement rapide) sans empiler les tweens.
	if _music_fade_tw != null and _music_fade_tw.is_valid():
		_music_fade_tw.kill()
	if not cold:
		var dur: float = maxf(0.05, fade)
		# Tween porté par un lecteur ALWAYS -> le fondu continue pendant la pause.
		_music_fade_tw = nxt.create_tween().set_parallel(true)
		_music_fade_tw.tween_property(nxt, "volume_db", 0.0, dur)
		if cur != null:
			_music_fade_tw.tween_property(cur, "volume_db", MUSIC_SILENT_DB, dur)
			# À la fin : coupe l'ancien lecteur (libère la voix).
			_music_fade_tw.chain().tween_callback(cur.stop)
	_music_cur = nxt

# ------------------------------------------------------------------ vidéo
func apply_video() -> void:
	apply_display_mode()
	apply_vsync()
	apply_fps()

func apply_display_mode() -> void:
	# Tests et captures (--script) : jamais devant le bureau. Fenêtre hors écran, sans prise de focus.
	if sandbox:
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_position(Vector2i(-8000, -8000))
		return
	match window_mode:
		2:   # Plein écran exclusif
			fullscreen = true
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		1:   # Fenêtré sans bordure (plein écran « fenêtré »)
			fullscreen = true
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:   # Fenêtré : applique la résolution choisie + recentre
			fullscreen = false
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var sz: Vector2i = RESOLUTIONS[clampi(resolution_idx, 0, RESOLUTIONS.size() - 1)]
			DisplayServer.window_set_size(sz)
			var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
			DisplayServer.window_set_position((screen - sz) / 2)

func apply_vsync() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func apply_fps() -> void:
	Engine.max_fps = FPS_VALUES[clampi(fps_limit_idx, 0, 3)]

## Libère une gerbe à usage unique une fois éteinte. Pas via `finished` : en NEXT le monde 2D est
## masqué, une particule invisible n'avance plus et ne l'émet jamais (elle restait dans la salle).
func free_when_done(p: CPUParticles2D) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.autostart = true
	t.wait_time = p.lifetime * (2.0 - p.explosiveness) + 0.3
	t.timeout.connect(p.queue_free)
	p.add_child(t)

## Multiplicateur de densité de particules (lu à la création des CPUParticles2D).
func particle_scale() -> float:
	if next_active:
		return float(Gfx.next(next_quality).particles)
	return Gfx.PARTICLES[clampi(particle_level, 0, 3)]

# ------------------------------------------------------------------ profils graphiques
## Profil OG en cours, déduit des réglages réels : -1 = « Personnalisé » (un réglage a été changé à
## la main). Rien n'est enregistré en double, le profil affiché ne peut donc pas mentir.
func og_profile() -> int:
	for i in Gfx.OG.size():
		var same := true
		for k in Gfx.OG[i]:
			if get(k) != Gfx.OG[i][k]:
				same = false
		if same:
			return i
	return -1

func apply_og_profile(i: int) -> void:
	var d: Dictionary = Gfx.OG[clampi(i, 0, 3)]
	for k in d:
		set(k, d[k])
	apply_live_video()

## Bloom et torche vont ensemble (world_fx) : régler l'un ajuste l'autre, jamais un réglage sans effet.
func set_shaders(on: bool) -> void:
	shaders_enabled = on
	if on:
		dynamic_lights = true
	apply_live_video()

func set_dynamic_lights(on: bool) -> void:
	dynamic_lights = on
	if not on:
		shaders_enabled = false
		torch_shadows = 0
	apply_live_video()

func set_torch_shadows(v: int) -> void:
	torch_shadows = clampi(v, 0, 2)
	if torch_shadows > 0:
		dynamic_lights = true
	apply_live_video()

func apply_recommended_gfx() -> Dictionary:
	var r: Dictionary = Gfx.recommend(is_mobile())
	apply_og_profile(int(r.og))
	next_quality = int(r.next)
	return r

func gfx_name(i: int) -> String:
	return L(["gfx_low", "gfx_mid", "gfx_high", "gfx_ultra"][i]) if i >= 0 and i <= 3 else L("gfx_custom")

## Ce que le profil active vraiment, en clair (affiché sous le choix).
func gfx_details(next_mode: bool) -> String:
	var yes := func(b: bool) -> String: return L("gfx_on") if b else L("gfx_off")
	if next_mode:
		var d: Dictionary = Gfx.next(next_quality)
		var full := Gfx.full_renderer()
		return L("gfx_d_next") % [int(d.scale * 100), [0, 2, 4, 8][int(d.msaa)], int(d.sun_shadow), yes.call(d.glow),
			yes.call(d.ssao and full), yes.call(d.volumetric and full), int(d.particles * 100), int(d.far)]
	return L("gfx_d_og") % [int(Gfx.PARTICLES[particle_level] * 100), yes.call(dynamic_lights),
		L(["gfx_sh0", "gfx_sh1", "gfx_sh2"][torch_shadows]), yes.call(world_fx()), shot_lights if dynamic_lights else 0]

## Mesures en direct, pour les réglages et le compteur.
func perf_line() -> String:
	var fps := maxf(1.0, Engine.get_frames_per_second())
	return L("gfx_perf") % [int(fps), 1000.0 / fps,
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)]

## Surveillance : 10 s de jeu nettement sous la cible -> conseil, une fois par profil. On ne change
## JAMAIS les réglages à la place du joueur. En NEXT déjà au plus bas, on conseille le rendu OG.
signal perf_advice(text: String)
const PERF_SPAN := 10.0
var _perf_t := 0.0
var _perf_slow := 0.0
var _perf_told := {}
func _watch_perf(delta: float) -> void:
	if get_tree().paused or Engine.time_scale < 0.99 or get_tree().get_first_node_in_group("players") == null:
		_perf_t = 0.0
		_perf_slow = 0.0
		return
	_perf_t += delta
	var goal := 30.0 if fps_limit_idx == 0 else 60.0
	if delta > 1.0 / (goal * 0.7):          # image sous 70 % de la cadence visée
		_perf_slow += delta
	if _perf_t < PERF_SPAN:
		return
	var bad := _perf_slow > _perf_t * 0.5
	_perf_t = 0.0
	_perf_slow = 0.0
	if not bad:
		return
	var prof := next_quality if next_active else og_profile()
	var key := "%s%d" % [next_active, prof]
	if _perf_told.has(key):
		return
	_perf_told[key] = true
	if next_active and prof <= 0:
		perf_advice.emit(L("gfx_advice_og"))
	elif prof != 0:
		perf_advice.emit(L("gfx_advice_lower") % gfx_name(maxi(0, prof - 1)))

# ------------------------------------------------------------------ détection manette
## Famille de la 1re manette connectée d'après son nom ("" si aucune).
# Disposition « Switch Pro » standard (indices HID SDL habituels des manettes
# Nintendo). Sert de mapping de secours pour les manettes trop récentes pour la
# base interne de Godot 4.7 (ex. Switch 2 / Joy-Con 2, sorties en 2025) : sans
# mapping, les boutons/sticks arrivent à des indices inconnus -> ni navigation
# menu ni remap possibles. On associe le VRAI GUID du périphérique à cette
# disposition pour que A/B/X/Y, croix, sticks et gâchettes tombent aux bons
# indices (best-effort : si la manette expose un ordre HID différent, le remap
# manuel dans Réglages > Contrôles reste le filet de sécurité).
const SWITCH_PRO_BODY := "a:b0,b:b1,x:b2,y:b3,back:b4,guide:b5,start:b6,leftstick:b7,rightstick:b8,leftshoulder:b9,rightshoulder:b10,dpup:b11,dpdown:b12,dpleft:b13,dpright:b14,leftx:a0,lefty:a1,rightx:a2,righty:a3,lefttrigger:b15,righttrigger:b16"

func _ensure_joy_mappings() -> void:
	for dev in Input.get_connected_joypads():
		# Ne touche pas aux manettes déjà reconnues par Godot (Xbox/PS/anciennes Switch).
		if Input.is_joy_known(dev):
			continue
		var nm := Input.get_joy_name(dev).to_lower()
		var is_nintendo := ("nintendo" in nm or "switch" in nm or "joy-con" in nm
			or "joycon" in nm or "pro controller" in nm)
		if not is_nintendo:
			continue
		var guid := Input.get_joy_guid(dev)
		if guid == "" or guid == "00000000000000000000000000000000":
			continue
		var plat := "Windows"
		match OS.get_name():
			"Linux", "FreeBSD", "NetBSD", "OpenBSD": plat = "Linux"
			"macOS": plat = "Mac OS X"
			"Android": plat = "Android"
		var mapping := "%s,%s,%s,platform:%s," % [guid, Input.get_joy_name(dev), SWITCH_PRO_BODY, plat]
		Input.add_joy_mapping(mapping, true)

func gamepad_family(device: int = -1) -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	var dev: int = device if device >= 0 else pads[0]
	var n := Input.get_joy_name(dev).to_lower()
	if "xbox" in n or "xinput" in n:
		return "xbox"
	if "playstation" in n or "ps4" in n or "ps5" in n or "dualshock" in n or "dualsense" in n or "sony" in n or "wireless controller" in n:
		return "ps"
	if "nintendo" in n or "switch" in n or "joy-con" in n or "joycon" in n or "pro controller" in n:
		return "nintendo"
	return "generic"

## Vibration de la manette (si connectée et réglage activé).
func rumble(weak: float, strong: float, dur: float) -> void:
	if not rumble_enabled or rumble_intensity <= 0.0:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var k := rumble_intensity / 100.0        # intensité réglable
	Input.start_joy_vibration(pads[0], clampf(weak * k, 0.0, 1.0), clampf(strong * k, 0.0, 1.0), dur)

func gamepad_family_color(fam: String) -> Color:
	match fam:
		"xbox": return Color(0.2, 0.78, 0.38)       # vert Xbox
		"ps": return Color(0.35, 0.55, 0.98)        # bleu PlayStation
		"nintendo": return Color(0.92, 0.25, 0.25)  # rouge Nintendo
		_: return Color(0.78, 0.78, 0.85)           # générique

func gamepad_family_label(fam: String) -> String:
	match fam:
		"xbox": return "Xbox"
		"ps": return "PlayStation"
		"nintendo": return "Nintendo"
		"generic": return "Manette"
		_: return ""

func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)

## Silhouette de manette (tintée par famille au runtime).
func gamepad_icon_texture() -> Texture2D:
	if _tex_cache.has("gamepad"):
		return _tex_cache["gamepad"]
	var w := 64
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var lc := Vector2(20, 23)
	var rc := Vector2(44, 23)
	for y in h:
		for x in w:
			var inside := Vector2(x, y).distance_to(lc) < 15.0 or Vector2(x, y).distance_to(rc) < 15.0
			if x >= 20 and x <= 44 and y >= 10 and y <= 31:
				inside = true                                   # corps central
			if Vector2(x, y).distance_to(Vector2(32, 5)) < 12.0:
				inside = false                                  # creux du haut
			if inside:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	var dark := Color(0.12, 0.12, 0.15, 1)
	for d in [Vector2(44, 17), Vector2(44, 29), Vector2(39, 23), Vector2(49, 23)]:
		_disc(img, d, 2.3, dark)                                # 4 boutons (droite)
	_disc(img, Vector2(20, 23), 1.6, dark)                      # stick/dpad (gauche)
	for dd in [Vector2(16, 23), Vector2(24, 23), Vector2(20, 19), Vector2(20, 27)]:
		_disc(img, dd, 1.4, dark)                               # croix directionnelle
	var t := ImageTexture.create_from_image(img)
	_tex_cache["gamepad"] = t
	return t

var _gp_layer: CanvasLayer
var _gp_icon: TextureRect
var _gp_label: Label
## Icône coin haut-droit : affichée quand une manette est connectée (couleur = famille).
func _update_gamepad_indicator() -> void:
	var fam := gamepad_family()
	if fam == "":
		if _gp_layer:
			_gp_layer.visible = false
		return
	if _gp_layer == null:
		_gp_layer = CanvasLayer.new()
		_gp_layer.layer = 90
		add_child(_gp_layer)
		var box := HBoxContainer.new()
		box.anchor_left = 1.0; box.anchor_right = 1.0
		box.offset_left = -240; box.offset_right = -14; box.offset_top = 12; box.offset_bottom = 46
		box.alignment = BoxContainer.ALIGNMENT_END
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gp_layer.add_child(box)
		_gp_label = Label.new()
		_gp_label.add_theme_font_size_override("font_size", 18)
		_gp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_gp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(_gp_label)
		_gp_icon = TextureRect.new()
		_gp_icon.texture = gamepad_icon_texture()
		_gp_icon.custom_minimum_size = Vector2(48, 30)
		_gp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_gp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(_gp_icon)
	_gp_layer.visible = true
	var col := gamepad_family_color(fam)
	_gp_icon.modulate = col
	_gp_label.text = gamepad_family_label(fam)
	_gp_label.add_theme_color_override("font_color", col)

# ------------------------------------------------------------------ #13 accessibilité
## Taille de police d'UI mise à l'échelle par le réglage « Taille du texte ».
func fs(base: int) -> int:
	return int(round(base * text_scale))

var _cb_layer: CanvasLayer
var _cb_rect: ColorRect
const CB_SHADER := """
shader_type canvas_item;
uniform int mode = 0;
uniform sampler2D screen : hint_screen_texture, filter_linear;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	if (mode == 0) { COLOR = vec4(c, 1.0); }
	else {
		float L = 17.8824*c.r + 43.5161*c.g + 4.11935*c.b;
		float M = 3.45565*c.r + 27.1554*c.g + 3.86714*c.b;
		float S = 0.0299566*c.r + 0.184309*c.g + 1.46709*c.b;
		float l = L; float m = M; float s = S;
		if (mode == 1) { l = 2.02344*M - 2.52581*S; }
		else if (mode == 2) { m = 0.494207*L + 1.24827*S; }
		else if (mode == 3) { s = -0.395913*L + 0.801109*M; }
		vec3 sim;
		sim.r = 0.0809444479*l - 0.130504409*m + 0.116721066*s;
		sim.g = -0.0102485335*l + 0.0540193266*m - 0.113614708*s;
		sim.b = -0.000365296938*l - 0.00412161469*m + 0.693511405*s;
		vec3 err = c - sim;
		vec3 corr = vec3(0.0, 0.7*err.r + err.g, 0.7*err.r + err.b);
		COLOR = vec4(clamp(c + corr, 0.0, 1.0), 1.0);
	}
}
"""

## Applique/retire le filtre daltonien (overlay plein écran, autoload → persiste partout).
func apply_colorblind() -> void:
	if colorblind == 0:
		if _cb_layer:
			_cb_layer.visible = false
		return
	if _cb_layer == null:
		_cb_layer = CanvasLayer.new()
		_cb_layer.layer = 100
		_cb_layer.set_meta("fullscreen_fx", true)   # filtre daltonien : TOUT l'écran (pas de zone sûre)
		add_child(_cb_layer)
		_cb_rect = ColorRect.new()
		_cb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = CB_SHADER
		mat.shader = sh
		_cb_rect.material = mat
		_cb_layer.add_child(_cb_rect)
	_cb_layer.visible = true
	_cb_rect.material.set_shader_parameter("mode", colorblind)

## Construit un WorldEnvironment avec bloom (réglage « Shaders (glow) »).
func build_glow_env() -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	return we

# ------------------------------------------------------------------ shaders (relief + post)
## Relief procédural : éclaire les tuiles plates à partir du gradient de luminance (faux normal
## map + lumière directionnelle) → profondeur sur les sols/murs sans dessiner de texture.
const RELIEF_SHADER := """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 2.0) = 0.9;
uniform vec2 light_dir = vec2(-0.5, -0.8);
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float l  = dot(texture(TEXTURE, UV).rgb, vec3(0.299, 0.587, 0.114));
	float lx = dot(texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
	float ly = dot(texture(TEXTURE, UV + vec2(0.0, px.y)).rgb, vec3(0.299, 0.587, 0.114));
	vec3 n = normalize(vec3(l - lx, l - ly, 0.55));
	vec3 ld = normalize(vec3(light_dir, 0.8));
	float diff = clamp(dot(n, ld), 0.0, 1.0);
	float shade = mix(1.0 - 0.38 * strength, 1.0 + 0.28 * strength, diff);
	COLOR = vec4(base.rgb * shade, base.a);
}
"""
## Post-traitement plein écran : color grading (par biome) + saturation/contraste + vignette
## + grain fin. Donne une image « étalonnée » cohérente, comme un jeu commercial.
const POST_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette : hint_range(0.0, 1.0) = 0.26;
uniform float grain : hint_range(0.0, 0.2) = 0.02;
uniform float contrast : hint_range(0.5, 2.0) = 1.06;
uniform float saturation : hint_range(0.0, 2.0) = 1.12;
uniform vec3 grade : source_color = vec3(1.0);
void fragment() {
	vec3 c = max(texture(screen_tex, SCREEN_UV).rgb, vec3(0.0));
	// Écran HDR = valeurs LINÉAIRES : le contraste s'applique en valeurs perçues, sinon « moins 0.03 »
	// écrase tous les tons sombres du donjon et la torche ne se voit presque plus.
	c = pow(c, vec3(1.0 / 2.2));
	c = max((c - 0.5) * contrast + 0.5, vec3(0.0));
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, saturation);
	c *= grade;
	vec2 d = SCREEN_UV - 0.5;
	float v = smoothstep(0.85, 0.22, length(d) * 1.2);
	c *= mix(1.0 - vignette, 1.0, v);
	float n = fract(sin(dot(SCREEN_UV + vec2(TIME * 0.1), vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain;
	COLOR = vec4(pow(clamp(c, 0.0, 1.0), vec3(2.2)), 1.0);
}
"""

## Brume volumétrique 2D : fbm animé, teinté par biome, concentré sur les bords (profondeur).
## Donne un décor « vivant » et de la profondeur sans art de fond (adapté à la vue de dessus).
const FOG_SHADER := """
shader_type canvas_item;
uniform vec3 fog_color : source_color = vec3(0.5, 0.55, 0.7);
uniform float density : hint_range(0.0, 1.0) = 0.16;
// Hachage sans sinus : avec sin(), certaines cartes rendaient des cases au bord net dans la brume.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = hash(i), b = hash(i + vec2(1.0, 0.0)), c = hash(i + vec2(0.0, 1.0)), d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.0 + 17.3; a *= 0.5; } return v; }
void fragment() {
	vec2 uv = SCREEN_UV * vec2(2.4, 1.4) + vec2(TIME * 0.018, TIME * 0.009);
	float f = smoothstep(0.35, 0.95, fbm(uv * 3.0));
	float edge = smoothstep(0.1, 0.75, length(SCREEN_UV - 0.5));
	COLOR = vec4(fog_color, f * density * (0.45 + 0.85 * edge));
}
"""

## Dissolution : la sprite se désagrège par petits blocs (style pixel) avec un liseré incandescent.
const DISSOLVE_SHADER := """
shader_type canvas_item;
uniform float threshold : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_color : source_color = vec3(1.0, 0.55, 0.15);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE / 3.0);
	float n = hash(cell);
	float a = tex.a * step(threshold, n);
	float edge = step(n, threshold + 0.12) * step(threshold, n) * step(0.01, tex.a);
	COLOR = vec4(mix(tex.rgb, edge_color, edge), a);
}
"""
## Onde de choc : anneau de distorsion qui s'étend depuis un point (chute de boss, explosion).
const SHOCKWAVE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture;
uniform vec2 center = vec2(0.5);
uniform float radius : hint_range(0.0, 1.5) = 0.0;
uniform float ring_width = 0.07;
uniform float strength = 0.025;
uniform float aspect = 1.78;
void fragment() {
	vec2 raw = SCREEN_UV - center;
	vec2 dir = raw; dir.x *= aspect;
	float dist = length(dir);
	float ring = smoothstep(radius - ring_width, radius, dist) * (1.0 - smoothstep(radius, radius + ring_width, dist));
	float rl = length(raw);
	vec2 nd = rl > 0.001 ? raw / rl : vec2(0.0);
	COLOR = texture(screen_tex, SCREEN_UV - nd * ring * strength);
}
"""

var _relief_mat: ShaderMaterial
var _post_shader_res: Shader
var _fog_shader_res: Shader
var _dissolve_shader_res: Shader
var _shockwave_shader_res: Shader

## Matériau de relief partagé par toutes les tuiles (une seule compilation, réutilisé partout).
func tile_relief_material() -> ShaderMaterial:
	if _relief_mat == null:
		var sh := Shader.new()
		sh.code = RELIEF_SHADER
		_relief_mat = ShaderMaterial.new()
		_relief_mat.shader = sh
	return _relief_mat

## === VRAIES NORMAL MAPS (fichiers générés par tools/gen_normalmaps.gd) =========
## Renvoie une CanvasTexture (diffus + normale) éclairée PAR PIXEL par les PointLight2D
## existants (torches). Si la normale n'existe pas ou que l'éclairage dynamique est
## coupé, renvoie simplement la texture diffuse -> aucune régression.
var _ct_cache := {}

func _normal_path_for(diffuse_path: String) -> String:
	var base := diffuse_path.get_file().get_basename()
	return "res://assets/textures/normals/%s_n.png" % base

func normal_mapped_texture(diffuse_path: String) -> Texture2D:
	var diff := load(diffuse_path) as Texture2D
	if diff == null:
		return null
	if not dynamic_lights:
		return diff
	if _ct_cache.has(diffuse_path):
		return _ct_cache[diffuse_path]
	var np := _normal_path_for(diffuse_path)
	if not ResourceLoader.exists(np):
		return diff
	var nrm := load(np) as Texture2D
	if nrm == null:
		return diff
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diff
	ct.normal_texture = nrm
	_ct_cache[diffuse_path] = ct
	return ct

## Applique la normale à un Sprite2D déjà texturé (conserve hframes/frame/flip).
func apply_normal_map(spr: Sprite2D, diffuse_path: String) -> void:
	if not dynamic_lights:
		return
	var np := _normal_path_for(diffuse_path)
	if not ResourceLoader.exists(np):
		return
	var diff := spr.texture
	if diff is CanvasTexture:
		return
	var nrm := load(np) as Texture2D
	if nrm == null or diff == null:
		return
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diff
	ct.normal_texture = nrm
	spr.texture = ct

## === VRAIES ANIMATIONS (pack dessiné Soldier/Orc, strips 100x100) ==============
## Construit une ressource SpriteFrames à partir des strips horizontaux du pack.
## set_name = "soldier" | "orc". Chaque strip = N frames carrées côte à côte.
const CHAR_ANIMS := {
	"soldier": {
		"idle":   {"file": "idle",     "fps": 8,  "loop": true},
		"walk":   {"file": "walk",     "fps": 12, "loop": true},
		"attack": {"file": "attack01", "fps": 14, "loop": false},
		"hurt":   {"file": "hurt",     "fps": 12, "loop": false},
		"death":  {"file": "death",    "fps": 10, "loop": false},
	},
	"orc": {
		"idle":   {"file": "idle",     "fps": 8,  "loop": true},
		"walk":   {"file": "walk",     "fps": 12, "loop": true},
		"attack": {"file": "attack01", "fps": 14, "loop": false},
		"hurt":   {"file": "hurt",     "fps": 12, "loop": false},
		"death":  {"file": "death",    "fps": 10, "loop": false},
	},
	# Wizard Pack (LuizMelo, CC0) — frames NON carrées (231x190) : nb de frames explicite.
	"wizard": {
		"idle":   {"file": "idle",   "fps": 8,  "loop": true,  "frames": 6},
		"walk":   {"file": "walk",   "fps": 12, "loop": true,  "frames": 8},
		"attack": {"file": "attack", "fps": 14, "loop": false, "frames": 8},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false, "frames": 4},
		"death":  {"file": "death",  "fps": 10, "loop": false, "frames": 7},
	},
	# Huntress (LuizMelo, CC0) — cellules carrées 150x150.
	"huntress": {
		"idle":   {"file": "idle",   "fps": 10, "loop": true},
		"walk":   {"file": "walk",   "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false},
		"death":  {"file": "death",  "fps": 10, "loop": false},
	},
	# Martial Hero (LuizMelo, CC0) — carré 200x200.
	"martial_hero": {
		"idle":   {"file": "idle",   "fps": 10, "loop": true},
		"walk":   {"file": "walk",   "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 15, "loop": false},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false},
		"death":  {"file": "death",  "fps": 10, "loop": false},
	},
	# Fantasy Warrior (LuizMelo, CC0) — carré 162x162.
	"fantasy_warrior": {
		"idle":   {"file": "idle",   "fps": 10, "loop": true},
		"walk":   {"file": "walk",   "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false},
		"death":  {"file": "death",  "fps": 10, "loop": false},
	},
	# Hero Knight (LuizMelo, CC0) — carré 180x180.
	"hero_knight": {
		"idle":   {"file": "idle",   "fps": 10, "loop": true},
		"walk":   {"file": "walk",   "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false},
		"death":  {"file": "death",  "fps": 10, "loop": false},
	},
	# Monsters Creatures Fantasy (LuizMelo, CC0) — carrés 150x150. Monstres distincts.
	"goblin": {
		"idle": {"file": "idle", "fps": 8, "loop": true}, "walk": {"file": "walk", "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt": {"file": "hurt", "fps": 12, "loop": false}, "death": {"file": "death", "fps": 10, "loop": false},
	},
	"skeleton": {
		"idle": {"file": "idle", "fps": 8, "loop": true}, "walk": {"file": "walk", "fps": 10, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt": {"file": "hurt", "fps": 12, "loop": false}, "death": {"file": "death", "fps": 10, "loop": false},
	},
	"flying_eye": {
		"idle": {"file": "idle", "fps": 12, "loop": true}, "walk": {"file": "walk", "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 13, "loop": false},
		"hurt": {"file": "hurt", "fps": 12, "loop": false}, "death": {"file": "death", "fps": 10, "loop": false},
	},
	"mushroom": {
		"idle": {"file": "idle", "fps": 8, "loop": true}, "walk": {"file": "walk", "fps": 12, "loop": true},
		"attack": {"file": "attack", "fps": 14, "loop": false},
		"hurt": {"file": "hurt", "fps": 12, "loop": false}, "death": {"file": "death", "fps": 10, "loop": false},
	},
	# Casters ennemis = recolors dessinés du Wizard Pack (LuizMelo, CC0) : palettes distinctes
	# (sorcerer=feu, necromancer=toxique) ≠ mage joueur. Mêmes cellules non carrées (231x190).
	"sorcerer": {
		"idle":   {"file": "idle",   "fps": 8,  "loop": true,  "frames": 6},
		"walk":   {"file": "walk",   "fps": 12, "loop": true,  "frames": 8},
		"attack": {"file": "attack", "fps": 14, "loop": false, "frames": 8},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false, "frames": 4},
		"death":  {"file": "death",  "fps": 10, "loop": false, "frames": 7},
	},
	"necromancer": {
		"idle":   {"file": "idle",   "fps": 8,  "loop": true,  "frames": 6},
		"walk":   {"file": "walk",   "fps": 12, "loop": true,  "frames": 8},
		"attack": {"file": "attack", "fps": 14, "loop": false, "frames": 8},
		"hurt":   {"file": "hurt",   "fps": 12, "loop": false, "frames": 4},
		"death":  {"file": "death",  "fps": 10, "loop": false, "frames": 7},
	},
}
var _frames_cache := {}

func build_char_frames(set_name: String) -> SpriteFrames:
	if _frames_cache.has(set_name):
		return _frames_cache[set_name]
	if not CHAR_ANIMS.has(set_name):
		return null
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim_name in CHAR_ANIMS[set_name].keys():
		var cfg: Dictionary = CHAR_ANIMS[set_name][anim_name]
		var path := "res://assets/characters/%s/%s.png" % [set_name, cfg["file"]]
		var tex := load(path) as Texture2D
		if tex == null:
			continue
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, float(cfg["fps"]))
		sf.set_animation_loop(anim_name, bool(cfg["loop"]))
		var h := int(tex.get_height())
		var n: int
		var fw: int
		if cfg.has("frames"):          # frames NON carrées : nb explicite -> largeur de cellule
			n = int(cfg["frames"])
			fw = int(tex.get_width() / max(1, n))
		else:                          # frames carrées : nb = largeur / hauteur
			n = int(tex.get_width() / max(1, h))
			fw = h
		for i in range(n):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, 0, fw, h)
			sf.add_frame(anim_name, at)
	_frames_cache[set_name] = sf
	return sf

func has_char_set(set_name: String) -> bool:
	return ResourceLoader.exists("res://assets/characters/%s/idle.png" % set_name)

## Teinte d'étalonnage par monde (palette cohérente par biome). Subtil pour rester lisible.
func biome_grade(biome: int) -> Vector3:
	var grades := [
		Vector3(1.05, 1.00, 0.92),   # 0 cavernes / terre : chaud ambré
		Vector3(0.93, 0.98, 1.08),   # 1 glace : froid bleuté
		Vector3(1.08, 0.94, 0.98),   # 2 enfer / démoniaque : rouge
		Vector3(0.98, 1.02, 0.95),   # 3 pierre / golem : neutre verdâtre
		Vector3(1.00, 0.97, 1.08),   # 4 éther : violet
		Vector3(1.04, 1.01, 0.96),   # 5 créateur : or pâle
		Vector3(0.90, 0.92, 1.05),   # 6 abysse / ombre : bleu sombre
	]
	return grades[clampi(biome, 0, grades.size() - 1)]

## Couche de post-traitement plein écran (au-dessus du monde+HUD, sous les menus).
## Gated par shaders_enabled chez l'appelant. `grade` = teinte du biome courant.
func build_post_layer(biome: int) -> CanvasLayer:
	if _post_shader_res == null:
		_post_shader_res = Shader.new()
		_post_shader_res.code = POST_SHADER
	var layer := CanvasLayer.new()
	layer.layer = 3
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _post_shader_res
	mat.set_shader_parameter("grade", biome_grade(biome))
	rect.material = mat
	layer.add_child(rect)
	layer.set_meta("grade_rect", rect)
	return layer

## Couche de brume volumétrique 2D (au-dessus du monde, sous le post-traitement et les menus).
func build_fog_layer(biome: int) -> CanvasLayer:
	if _fog_shader_res == null:
		_fog_shader_res = Shader.new()
		_fog_shader_res.code = FOG_SHADER
	var layer := CanvasLayer.new()
	layer.layer = 2
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _fog_shader_res
	var g := biome_grade(biome)
	mat.set_shader_parameter("fog_color", Vector3(0.45 * g.x, 0.5 * g.y, 0.62 * g.z))
	rect.material = mat
	layer.add_child(rect)
	return layer

# ------------------------------------------------------------------ VFX combat (shaders)
## Désagrège la sprite d'un ennemi à sa mort : on clone sa sprite et on anime la dissolution,
## puis on libère le clone. Gated par shaders_enabled. (Hôte/solo : les clients voient la
## despawn réseau classique.)
func spawn_dissolve(parent: Node, src: Sprite2D, tint: Color = Color(1.0, 0.55, 0.15)) -> void:
	if not shaders_enabled or parent == null or src == null or not is_instance_valid(src):
		return
	if _dissolve_shader_res == null:
		_dissolve_shader_res = Shader.new()
		_dissolve_shader_res.code = DISSOLVE_SHADER
	var g := Sprite2D.new()
	g.texture = src.texture
	g.hframes = src.hframes
	g.vframes = src.vframes
	g.frame = src.frame
	g.flip_h = src.flip_h
	g.scale = src.scale
	g.global_position = src.global_position
	g.modulate = src.modulate
	g.z_index = 20
	var mat := ShaderMaterial.new()
	mat.shader = _dissolve_shader_res
	mat.set_shader_parameter("threshold", 0.0)
	mat.set_shader_parameter("edge_color", Vector3(tint.r, tint.g, tint.b))
	g.material = mat
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("threshold", v), 0.0, 1.0, 0.45)
	tw.tween_callback(g.queue_free)

## NEXT Mode : explosions récentes (position MONDE) rendues par la couche 3D, et drapeau « couche
## 3D active ». L'onde de choc ci-dessous est calculée en coordonnées ÉCRAN 2D : sous NEXT elle
## tomberait au mauvais endroit ; la 3D affiche l'explosion à sa place. Purement visuel.
var next_active := false
var next_blasts: Array = []
## NEXT Mode : textes du monde (garde, or, énigme…). Posés dans la 2D masquée, ils étaient invisibles.
var next_texts: Array = []

func _note_blast(world_pos: Vector2) -> void:
	note_blast(world_pos, 0.0, "")

## (PB4) Explosion pour la couche NEXT, avec son RAYON de dégâts (px) et son type (couleur).
func note_blast(world_pos: Vector2, radius: float, kind: String) -> void:
	var now := Time.get_ticks_msec()
	next_blasts = next_blasts.filter(func(b): return now - int(b.t) < 1000)
	if next_blasts.size() < 24:
		next_blasts.append({"pos": world_pos, "t": now, "radius": radius, "kind": kind})

## Onde de choc à une position du MONDE (convertie en coordonnées écran). Brève distorsion.
func spawn_shockwave(world_node: Node, world_pos: Vector2, note := true) -> void:
	if note:
		_note_blast(world_pos)
	if next_active:
		return
	if not shaders_enabled or world_node == null:
		return
	var vp := world_node.get_viewport()
	if vp == null:
		return
	if _shockwave_shader_res == null:
		_shockwave_shader_res = Shader.new()
		_shockwave_shader_res.code = SHOCKWAVE_SHADER
	var sp: Vector2 = vp.get_canvas_transform() * world_pos
	var vs: Vector2 = vp.get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var layer := CanvasLayer.new()
	layer.layer = 4
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _shockwave_shader_res
	mat.set_shader_parameter("center", Vector2(sp.x / vs.x, sp.y / vs.y))
	mat.set_shader_parameter("aspect", vs.x / vs.y)
	mat.set_shader_parameter("radius", 0.0)
	mat.set_shader_parameter("strength", 0.028)
	rect.material = mat
	layer.add_child(rect)
	world_node.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("radius", v), 0.0, 0.7, 0.45)
	tw.parallel().tween_method(func(v: float): mat.set_shader_parameter("strength", v), 0.028, 0.0, 0.45)
	tw.tween_callback(layer.queue_free)

# ------------------------------------------------------------------ hazards télégraphés (boss)
## Télégraphe de zone dangereuse (mécanique de boss) : un disque rouge pulsant grandit sur
## place pendant `delay` secondes (fenêtre de réaction CLAIRE), puis détone en éclat + onde.
## PUREMENT COSMÉTIQUE : tourne sur TOUS les postes (solo & clients coop) ; les dégâts sont
## résolus par l'autorité (la salle en solo, l'hôte en coop). `color` donne l'identité du boss.
func spawn_hazard_telegraph(parent: Node, pos: Vector2, radius: float, delay: float, color: Color = Color(0.95, 0.25, 0.2)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var tex := light_texture()
	var sc := radius / 128.0
	# Anneau de contour (télégraphe) : grossit de 0 au rayon plein pendant le délai.
	var ring := Sprite2D.new()
	ring.texture = tex
	ring.global_position = pos
	ring.z_index = -6
	ring.modulate = Color(color.r, color.g, color.b, 0.0)
	ring.scale = Vector2.ZERO
	parent.add_child(ring)
	# Marqueur de zone au sol (opacité faible, délimite clairement le rayon d'impact).
	var fill := Sprite2D.new()
	fill.texture = tex
	fill.global_position = pos
	fill.z_index = -7
	fill.scale = Vector2(sc, sc)
	fill.modulate = Color(color.r, color.g, color.b, 0.0)
	parent.add_child(fill)
	# Rendu NEXT (3D) : la zone est exposée au pont simulation->rendu (aucun effet en OG).
	fill.add_to_group("hazard_telegraph")
	fill.set_meta("hz_radius", radius)
	fill.set_meta("hz_color", color)
	fill.set_meta("hz_end", Time.get_ticks_msec() + int(delay * 1000.0))
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(sc, sc), delay)
	tw.parallel().tween_property(ring, "modulate:a", 0.75, delay * 0.6)
	tw.parallel().tween_property(fill, "modulate:a", 0.32, delay)
	# Pulsation d'alerte à l'approche de la détonation.
	tw.tween_callback(func() -> void:
		if not is_instance_valid(fill): return
		fill.modulate = Color(1.0, 0.95, 0.7, 0.85)   # flash blanc-chaud = IMPACT
		play_sfx("hit", -2.0)
		var out := fill.create_tween()
		out.tween_property(fill, "scale", Vector2(sc * 1.15, sc * 1.15), 0.18)
		out.parallel().tween_property(fill, "modulate:a", 0.0, 0.35)
		out.tween_callback(fill.queue_free))
	tw.parallel().tween_callback(func() -> void:
		if is_instance_valid(ring): ring.queue_free()).set_delay(delay + 0.05)
	spawn_shockwave_delayed(parent, pos, delay)

## Onde de choc différée (synchronisée avec la détonation d'un hazard).
func spawn_shockwave_delayed(world_node: Node, world_pos: Vector2, delay: float) -> void:
	if world_node == null or not is_instance_valid(world_node):
		return
	var t := world_node.get_tree().create_timer(delay)
	t.timeout.connect(func() -> void:
		if is_instance_valid(world_node):
			spawn_shockwave(world_node, world_pos))

# ------------------------------------------------------------------ cinématiques (letterbox)
## Bandes noires cinématographiques qui glissent en place. Réutilisable (éveil de boss, dialogue
## du Reflet, événements). Compatible pause (process_mode ALWAYS). hide_letterbox() pour refermer.
func show_letterbox(parent: Node, ratio: float = 0.11) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.set_meta("fullscreen_fx", true)          # bandes ciné : bords réels de l'écran
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var top := ColorRect.new()
	top.color = Color(0, 0, 0)
	top.anchor_right = 1.0
	top.offset_bottom = 0.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	var bot := ColorRect.new()
	bot.color = Color(0, 0, 0)
	bot.anchor_right = 1.0
	bot.anchor_top = 1.0
	bot.anchor_bottom = 1.0
	bot.offset_top = 0.0
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bot)
	parent.add_child(layer)
	var sh := 720.0
	if parent.get_viewport():
		sh = parent.get_viewport().get_visible_rect().size.y
	var bar := sh * ratio
	layer.set_meta("top", top)
	layer.set_meta("bot", bot)
	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(top, "offset_bottom", bar, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bot, "offset_top", -bar, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return layer

func hide_letterbox(layer: CanvasLayer) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var top = layer.get_meta("top", null)
	var bot = layer.get_meta("bot", null)
	var tw := layer.create_tween().set_parallel(true)
	if top and is_instance_valid(top):
		tw.tween_property(top, "offset_bottom", 0.0, 0.4)
	if bot and is_instance_valid(bot):
		tw.tween_property(bot, "offset_top", 0.0, 0.4)
	tw.chain().tween_callback(layer.queue_free)

## Ajoute un occluder rectangulaire à un corps (pilier/mur) pour que la torche projette son
## ombre. Gated par « Lumières dyn. » (seule la torche est une Light2D). `size` = taille du bloc.
## PNJ SOLIDES (PB5-B) : un PNJ (marchand, forgeron du hub) bloque le passage à ses PIEDS seulement
## (comptoir / socle) — même couche que les piliers (2) : le joueur et les ennemis le contournent,
## les projectiles s'y arrêtent comme sur un pilier. La zone d'INTERACTION reste plus grande
## que le corps : on parle au PNJ en se tenant devant lui. Règle commune donjon + hub.
func add_npc_blocker(parent: Node, center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "NpcBlocker"
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = center
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body

func add_occluder(body: Node2D, size: Vector2) -> void:
	if not dynamic_lights:
		return
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	var h := size * 0.5
	poly.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	occ.occluder = poly
	body.add_child(occ)

## Particules d'ambiance thématiques par biome (braises, neige, spores, poussière) couvrant la
## salle. Donne un monde « vivant ». Gated par « Particules hautes » chez l'appelant.
func build_ambient_particles(biome: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = maxi(8, int(55 * particle_scale()))
	p.lifetime = 9.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = ROOM_SIZE * 0.5
	p.position = ROOM_SIZE * 0.5
	p.z_index = 3
	p.spread = 25.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	match biome:
		1:   # glace : neige qui tombe doucement
			p.direction = Vector2(0.15, 1); p.gravity = Vector2(3, 14)
			p.initial_velocity_min = 8.0; p.initial_velocity_max = 20.0
			p.color = Color(0.92, 0.96, 1.0, 0.55); p.scale_amount_max = 2.0
		2:   # enfer : braises qui montent
			p.direction = Vector2(0, -1); p.gravity = Vector2(0, -7)
			p.initial_velocity_min = 10.0; p.initial_velocity_max = 30.0
			p.color = Color(1.0, 0.5, 0.18, 0.55)
		4:   # éther : lucioles violettes flottantes
			p.direction = Vector2(0, -0.2); p.gravity = Vector2(2, -3)
			p.initial_velocity_min = 4.0; p.initial_velocity_max = 14.0
			p.color = Color(0.75, 0.5, 1.0, 0.5)
		6:   # abysse : spores bleu-violet lentes
			p.direction = Vector2(0, -0.3); p.gravity = Vector2(1, -4)
			p.initial_velocity_min = 3.0; p.initial_velocity_max = 10.0
			p.color = Color(0.55, 0.6, 1.0, 0.45)
		_:   # cavernes / pierre : poussière + pollen à la dérive
			p.direction = Vector2(0.4, 1); p.gravity = Vector2(4, 6)
			p.initial_velocity_min = 3.0; p.initial_velocity_max = 12.0
			p.color = Color(1.0, 0.95, 0.8, 0.14)
	return p

## Réglage « Shaders (glow) » : ajoute un WorldEnvironment avec bloom si activé.
func apply_glow(parent: Node) -> void:
	if not shaders_enabled:
		return
	var vp := parent.get_viewport()
	if vp:
		vp.use_hdr_2d = true                 # nécessaire pour que le glow 2D soit visible
	parent.add_child(build_glow_env())

## Réapplique EN DIRECT les réglages vidéo au monde/joueurs en cours (hot-swap depuis
## le menu Réglages ouvert en pause). Les particules sont déjà lues à chaque spawn.
func apply_live_video() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for w in tree.get_nodes_in_group("world"):
		if w.has_method("apply_video_settings"):
			w.apply_video_settings()
	for w in tree.get_nodes_in_group("coop_world"):
		if w.has_method("apply_video_settings"):
			w.apply_video_settings()
	for p in tree.get_nodes_in_group("players"):
		if p.has_method("apply_dynamic_light"):
			p.apply_dynamic_light()

## Rétro-compat : d'anciens appels utilisent apply_fullscreen().
func apply_fullscreen() -> void:
	apply_display_mode()

## Hit-stop global : brève décélération du temps sur impact (feel, comme en SFML).
func do_hit_stop(strength := 0.06, duration := 0.05) -> void:
	if not hit_stop:
		return
	Engine.time_scale = strength
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ sauvegarde
func save_settings() -> void:
	if sandbox:
		return   # script outil headless : les réglages réels ne sont jamais réécrits
	var c := ConfigFile.new()
	c.set_value("audio", "master", master_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("audio", "sfx", sfx_volume)
	c.set_value("interface", "damage_numbers", damage_numbers)
	c.set_value("interface", "minimap", show_minimap)
	c.set_value("video", "window_mode", window_mode)
	c.set_value("video", "resolution_idx", resolution_idx)
	c.set_value("video", "vsync", vsync)
	c.set_value("video", "fps_limit", fps_limit_idx)
	c.set_value("video", "shaders", shaders_enabled)
	c.set_value("video", "particle_level", particle_level)
	c.set_value("video", "torch_shadows", torch_shadows)
	c.set_value("video", "shot_lights", shot_lights)
	c.set_value("video", "dark_lighting", dark_lighting)
	c.set_value("video", "dynamic_lights", dynamic_lights)
	c.set_value("video", "hd_characters", hd_characters)
	c.set_value("gameplay", "screen_shake", screen_shake)
	c.set_value("gameplay", "hit_stop", hit_stop)
	c.set_value("gameplay", "footprints", footprints)
	c.set_value("gameplay", "shake_intensity", shake_intensity)
	c.set_value("gameplay", "rumble_intensity", rumble_intensity)
	c.set_value("audio", "ui_volume", ui_volume)
	c.set_value("interface", "show_fps", show_fps)
	c.set_value("interface", "brightness", brightness)
	c.set_value("access", "text_scale", text_scale)
	c.set_value("access", "colorblind", colorblind)
	c.set_value("gameplay", "rumble", rumble_enabled)
	c.set_value("game", "language", int(language))
	c.set_value("controls", "binds", key_binds)
	c.set_value("controls", "aim_marker", aim_marker)
	c.set_value("controls", "joy_binds", joy_binds)
	c.set_value("controls", "deadzone", stick_deadzone)
	c.set_value("controls", "icon_family", gamepad_icon_override)
	c.set_value("video", "render_mode", render_mode)
	c.set_value("video", "next_quality", next_quality)
	c.set_value("touch", "mode", touch_mode)
	c.set_value("touch", "opacity", touch_opacity)
	c.set_value("touch", "scale", touch_scale)
	c.set_value("touch", "left_handed", touch_left_handed)
	c.set_value("touch", "layout", touch_layout)
	c.set_value("touch", "sizes", touch_sizes)
	c.save(SETTINGS_PATH)

func load_settings() -> void:
	var c := ConfigFile.new()
	if SafeCfg.load_into(c, SETTINGS_PATH) == OK:
		# Coercition + bornes : un fichier corrompu ou édité à la main ne doit pas
		# planter le jeu (surtout les champs qui servent d'index de tableau).
		master_volume = clampf(_cfg_float(c.get_value("audio", "master", 80.0)), 0.0, 100.0)
		music_volume = clampf(_cfg_float(c.get_value("audio", "music", 50.0)), 0.0, 100.0)
		sfx_volume = clampf(_cfg_float(c.get_value("audio", "sfx", 50.0)), 0.0, 100.0)
		damage_numbers = _cfg_bool(c.get_value("interface", "damage_numbers", true))
		show_minimap = _cfg_bool(c.get_value("interface", "minimap", true))
		# Migration : ancien « display_mode » combiné (0-2 = tailles fenêtrées, 3 = plein écran)
		# → nouveau modèle (window_mode + resolution_idx). On lit les deux, les neufs priment.
		var legacy_dm := _cfg_int(c.get_value("video", "display_mode", -1))
		window_mode = clampi(_cfg_int(c.get_value("video", "window_mode", 1 if legacy_dm >= 3 else 0)), 0, 2)
		var default_res := clampi(legacy_dm, 0, 2) if legacy_dm >= 0 else 0
		resolution_idx = clampi(_cfg_int(c.get_value("video", "resolution_idx", default_res)), 0, RESOLUTIONS.size() - 1)
		vsync = _cfg_bool(c.get_value("video", "vsync", true))
		fps_limit_idx = clampi(_cfg_int(c.get_value("video", "fps_limit", 1)), 0, 3)
		shaders_enabled = _cfg_bool(c.get_value("video", "shaders", true))
		# Ancien réglage à deux positions (hautes / basses) -> niveau équivalent.
		particle_level = clampi(_cfg_int(c.get_value("video", "particle_level", 2 if _cfg_bool(c.get_value("video", "high_particles", true)) else 0)), 0, 3)
		torch_shadows = clampi(_cfg_int(c.get_value("video", "torch_shadows", 1)), 0, 2)
		shot_lights = clampi(_cfg_int(c.get_value("video", "shot_lights", 4)), 0, 10)
		dark_lighting = _cfg_bool(c.get_value("video", "dark_lighting", true))
		dynamic_lights = _cfg_bool(c.get_value("video", "dynamic_lights", true))
		if not dynamic_lights:          # combinaison sans effet (world_fx) : remise en ordre
			shaders_enabled = false
			torch_shadows = 0
		hd_characters = _cfg_bool(c.get_value("video", "hd_characters", true))
		screen_shake = _cfg_bool(c.get_value("gameplay", "screen_shake", true))
		hit_stop = _cfg_bool(c.get_value("gameplay", "hit_stop", true))
		footprints = _cfg_bool(c.get_value("gameplay", "footprints", true))
		shake_intensity = clampf(_cfg_float(c.get_value("gameplay", "shake_intensity", 100.0)), 0.0, 150.0)
		rumble_intensity = clampf(_cfg_float(c.get_value("gameplay", "rumble_intensity", 100.0)), 0.0, 150.0)
		ui_volume = clampf(_cfg_float(c.get_value("audio", "ui_volume", 50.0)), 0.0, 100.0)
		show_fps = _cfg_bool(c.get_value("interface", "show_fps", false))
		brightness = clampf(_cfg_float(c.get_value("interface", "brightness", 100.0)), 70.0, 130.0)
		text_scale = clampf(_cfg_float(c.get_value("access", "text_scale", 1.0)), 0.85, 1.4)
		colorblind = clampi(_cfg_int(c.get_value("access", "colorblind", 0)), 0, 3)
		rumble_enabled = _cfg_bool(c.get_value("gameplay", "rumble", true))
		aim_marker = _cfg_bool(c.get_value("controls", "aim_marker", true))
		fullscreen = (window_mode >= 1)
		language = Language.EN if _cfg_int(c.get_value("game", "language", Language.FR)) == 1 else Language.FR
		var kb = c.get_value("controls", "binds", {})
		key_binds = kb if kb is Dictionary else {}
		for action in key_binds.keys():          # anciens réglages : touches de direction des coups, supprimées
			if not action in REBINDABLE:
				key_binds.erase(action)
		for action in key_binds:
			_apply_bind(action, key_binds[action])
		var jb = c.get_value("controls", "joy_binds", {})
		joy_binds = jb if jb is Dictionary else {}
		for action in joy_binds:
			_apply_joy_bind(action, joy_binds[action])
		stick_deadzone = clampf(_cfg_float(c.get_value("controls", "deadzone", 0.2)), 0.05, 0.6)
		var iff := str(c.get_value("controls", "icon_family", "auto"))
		gamepad_icon_override = iff if iff in ["auto", "xbox", "ps", "nintendo"] else "auto"
		apply_deadzone()
		render_mode = clampi(_cfg_int(c.get_value("video", "render_mode", RenderMode.OG)), 0, 1)
		next_quality = clampi(_cfg_int(c.get_value("video", "next_quality", 0 if is_mobile() else 2)), 0, 3)
		touch_mode = clampi(_cfg_int(c.get_value("touch", "mode", 0)), 0, 2)
		touch_opacity = clampf(_cfg_float(c.get_value("touch", "opacity", 0.55)), 0.2, 0.9)
		touch_scale = clampf(_cfg_float(c.get_value("touch", "scale", 1.0)), 0.75, 1.5)
		touch_left_handed = _cfg_bool(c.get_value("touch", "left_handed", false))
		touch_layout = _sanitize_touch_layout(c.get_value("touch", "layout", {}))
		touch_sizes = _sanitize_touch_sizes(c.get_value("touch", "sizes", {}))
	elif is_mobile():
		apply_mobile_defaults()
	elif DisplayServer.get_name() != "headless":
		apply_recommended_gfx()          # premier lancement : profils adaptés à la carte graphique

## Disposition tactile lue du disque : seules des positions normalisées valides sont gardées.
func _sanitize_touch_layout(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			var p = v[k]
			if k is String and k.length() <= 24 and p is Vector2:
				out[k] = Vector2(clampf(p.x, 0.0, 1.0), clampf(p.y, 0.0, 1.0))
	return out

func _sanitize_touch_sizes(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			if k is String and k.length() <= 24 and (v[k] is float or v[k] is int) and is_finite(float(v[k])):
				out[k] = clampf(float(v[k]), 0.6, 1.8)
	return out

func save_meta() -> void:
	if dev_run or sandbox:
		return   # raccourcis de test : la méta réelle n'est JAMAIS réécrite (cf. dev_begin)
	var c := ConfigFile.new()
	c.set_value("meta", "gold", meta_gold)
	c.set_value("meta", "max_loop", max_loop)
	c.set_value("meta", "coop_max_loop", coop_max_loop)
	c.set_value("meta", "start_tier", start_tier)
	c.set_value("meta", "tutorial_seen", tutorial_seen)
	c.set_value("meta", "unlocks", unlocks)
	c.set_value("meta", "daily_scores", daily_scores)
	c.set_value("meta", "achievements", achievements)
	c.set_value("meta", "meta_stats", meta_stats)
	c.set_value("meta", "earned_titles", earned_titles)
	c.set_value("meta", "active_title", active_title)
	c.set_value("meta", "found_lore", found_lore)
	for k in meta_upgrades:
		c.set_value("upgrades", k, meta_upgrades[k])
	# Forgeron étendu.
	c.set_value("forge", "shards", meta_shards)
	c.set_value("forge", "tier", forge_tier)
	c.set_value("forge", "extra_relics", forge_extra_relics)
	c.set_value("forge", "mastery", weapon_mastery)
	c.set_value("forge", "runes", weapon_rune)
	write_meta_file(c, META_PATH)

## Écriture d'un seul bloc : fichier temporaire relu, l'ancien devient « .prev », puis mise en place.
## Pourquoi : un ConfigFile.save direct coupé (plantage, batterie, disque plein) laissait un meta.cfg
## tronqué ; load_meta repartait alors de zéro et la sauvegarde suivante effaçait TOUTE la progression.
## « .prev » est distinct de « .bak », réservé à la copie gardée avant un import de code de transfert.
func write_meta_file(c: ConfigFile, path: String) -> bool:
	var tmp := path + ".tmp"
	var check := ConfigFile.new()
	if c.save(tmp) != OK or SafeCfg.load_into(check, tmp) != OK or not check.has_section("meta"):
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		var cur := ConfigFile.new()
		if SafeCfg.load_into(cur, path) == OK and cur.has_section("meta"):
			DirAccess.remove_absolute(path + ".prev")
			DirAccess.rename_absolute(path, path + ".prev")
		else:
			DirAccess.remove_absolute(path)          # un principal abîmé n'écrase pas la bonne copie
	return DirAccess.rename_absolute(tmp, path) == OK

## Le fichier principal, sinon sa copie « .prev » (écriture coupée, contenu refusé).
func read_meta_file(c: ConfigFile, path: String) -> bool:
	for p in [path, path + ".prev"]:
		c.clear()
		if SafeCfg.load_into(c, p) == OK and c.has_section("meta"):
			return true
	return false

## Entier lu d'une sauvegarde : un type inattendu (tableau, objet, texte) donne le défaut au lieu
## d'une erreur de script qui interromprait la lecture à moitié.
static func _cfg_int(v, def: int = 0) -> int:
	if v is int or v is float or v is bool:
		return int(v)
	if v is String and v.is_valid_int():
		return v.to_int()
	return def

static func _cfg_bool(v, def: bool = false) -> bool:
	return _cfg_int(v, 1 if def else 0) != 0

static func _cfg_float(v, def: float = 0.0) -> float:
	if v is int or v is float or v is bool:
		return float(v)
	if v is String and v.is_valid_float():
		return v.to_float()
	return def

func load_meta(path: String = META_PATH) -> void:
	var c := ConfigFile.new()
	if read_meta_file(c, path):
		meta_gold = maxi(0, _cfg_int(c.get_value("meta", "gold", 0)))
		max_loop = clampi(_cfg_int(c.get_value("meta", "max_loop", 0)), 0, 100_000)   # bornée sans rogner une vraie progression
		coop_max_loop = clampi(_cfg_int(c.get_value("meta", "coop_max_loop", 0)), 0, 350)
		start_tier = clampi(_cfg_int(c.get_value("meta", "start_tier", 0)), 0, unlocked_tier())
		tutorial_seen = _cfg_int(c.get_value("meta", "tutorial_seen", false)) != 0
		# Dictionnaires : si corrompus en un autre type, on repart d'un dict vide
		# (sinon is_unlocked()/.get() planteraient).
		var u = c.get_value("meta", "unlocks", {})
		unlocks = u if u is Dictionary else {}
		var ds = c.get_value("meta", "daily_scores", {})
		daily_scores = ds if ds is Dictionary else {}
		var ac = c.get_value("meta", "achievements", {})
		achievements = ac if ac is Dictionary else {}
		var ms = c.get_value("meta", "meta_stats", {})
		meta_stats = ms if ms is Dictionary else {}
		var et = c.get_value("meta", "earned_titles", [])
		earned_titles = et if et is Array else []
		active_title = str(c.get_value("meta", "active_title", "")).substr(0, 64)
		var fl = c.get_value("meta", "found_lore", [])
		found_lore = fl if fl is Array else []
		for k in meta_upgrades:
			meta_upgrades[k] = maxi(0, _cfg_int(c.get_value("upgrades", k, 0)))
		# Forgeron étendu (robuste aux types corrompus : repli sur défauts bornés).
		meta_shards = maxi(0, _cfg_int(c.get_value("forge", "shards", 0)))
		forge_tier = clampi(_cfg_int(c.get_value("forge", "tier", 0)), 0, FORGE_TIER_DEFS.size() - 1)
		forge_extra_relics = clampi(_cfg_int(c.get_value("forge", "extra_relics", 0)), 0, 2)
		var wm = c.get_value("forge", "mastery", {})
		if wm is Dictionary:
			for wt in WEAPON_IDS:
				weapon_mastery[wt] = clampi(_cfg_int(wm.get(wt, 0)), 0, WEAPON_MASTERY_MAX)
		var wr = c.get_value("forge", "runes", {})
		if wr is Dictionary:
			for wt in WEAPON_IDS:
				var r := str(wr.get(wt, ""))
				weapon_rune[wt] = r if (r == "" or r in RUNE_IDS) else ""

# ------------------------------------------------------------------ transfert de progression
## Code de TRANSFERT (PC <-> mobile, ou changement de machine) : la progression méta (or, forge,
## succès, stats, lore) en texte copiable. Format « CDP1.<base64 deflate>.<8 hex> » ; le suffixe
## détecte une copie tronquée/altérée par erreur (ce n'est PAS un anti-triche : la sauvegarde locale
## est de toute façon relue avec bornes par load_meta). Les RÉGLAGES ne voyagent pas (propres à
## l'appareil : tactile d'un côté, souris de l'autre). La run en cours non plus (session locale).
const TRANSFER_PREFIX := "CDP1"
const TRANSFER_MAX_BYTES := 65536

func export_progress_code() -> String:
	save_meta()
	var raw := FileAccess.get_file_as_bytes(META_PATH)
	if raw.is_empty():
		# Pas encore de fichier (premier lancement / bac à sable) : on sérialise l'état en mémoire.
		raw = _meta_config().encode_to_text().to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var b64 := Marshalls.raw_to_base64(packed)
	return "%s.%d.%s.%s" % [TRANSFER_PREFIX, raw.size(), b64, b64.sha256_text().substr(0, 8)]

## Importe un code. Renvoie "" si OK, sinon une clé d'erreur localisée. Sauvegarde l'ancienne
## progression dans meta.cfg.bak AVANT de la remplacer (retour arrière possible).
func import_progress_code(code: String) -> String:
	var parts := code.strip_edges().replace("\n", "").replace(" ", "").split(".")
	if parts.size() != 4 or parts[0] != TRANSFER_PREFIX:
		return "transfer_err_format"
	var size := int(parts[1])
	if size <= 0 or size > TRANSFER_MAX_BYTES:
		return "transfer_err_format"
	if parts[2].sha256_text().substr(0, 8) != parts[3]:
		return "transfer_err_damaged"
	var raw := Marshalls.base64_to_raw(parts[2]).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return "transfer_err_damaged"
	var c := ConfigFile.new()
	if SafeCfg.parse_into(c, raw.get_string_from_utf8()) != OK or not c.has_section("meta"):
		return "transfer_err_damaged"
	if dev_run or sandbox:
		return "transfer_err_locked"      # tests / raccourcis DEV : jamais d'écriture réelle
	if FileAccess.file_exists(META_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(META_PATH),
			ProjectSettings.globalize_path(META_PATH + ".bak"))
	if c.save(META_PATH) != OK:
		return "transfer_err_write"
	load_meta()                            # relecture BORNÉE (types, plafonds) du contenu importé
	return ""

## État méta en mémoire -> ConfigFile (même format que save_meta), pour l'export sans fichier.
func _meta_config() -> ConfigFile:
	var c := ConfigFile.new()
	c.set_value("meta", "gold", meta_gold)
	c.set_value("meta", "max_loop", max_loop)
	c.set_value("meta", "coop_max_loop", coop_max_loop)
	c.set_value("meta", "start_tier", start_tier)
	c.set_value("meta", "tutorial_seen", tutorial_seen)
	c.set_value("meta", "unlocks", unlocks)
	c.set_value("meta", "daily_scores", daily_scores)
	c.set_value("meta", "achievements", achievements)
	c.set_value("meta", "meta_stats", meta_stats)
	c.set_value("meta", "earned_titles", earned_titles)
	c.set_value("meta", "active_title", active_title)
	c.set_value("meta", "found_lore", found_lore)
	for k in meta_upgrades:
		c.set_value("upgrades", k, meta_upgrades[k])
	c.set_value("forge", "shards", meta_shards)
	c.set_value("forge", "tier", forge_tier)
	c.set_value("forge", "extra_relics", forge_extra_relics)
	c.set_value("forge", "mastery", weapon_mastery)
	c.set_value("forge", "runes", weapon_rune)
	return c

# ------------------------------------------------------------------ forgeron (upgrades)
func upgrade_cost(key: String) -> int:
	var lvl := int(meta_upgrades[key])
	return int(UPGRADE_DEFS[key]["base"] * (lvl + 1) * (1.0 + 0.5 * (lvl / UPGRADE_STEP)))

## Au-delà du niveau 10, chaque niveau coûte aussi des éclats de forge (butin de boss).
func upgrade_shards(key: String) -> int:
	return 2 * (int(meta_upgrades[key]) / UPGRADE_STEP)

func can_buy_upgrade(key: String) -> bool:
	return not upgrade_at_max(key) and meta_gold >= upgrade_cost(key) and meta_shards >= upgrade_shards(key)

## Bonus cumulé pour un niveau donné (rendement décroissant par tranche de 10).
func upgrade_bonus_at(key: String, lvl: int) -> int:
	var sum := 0.0
	for t in UPGRADE_TIER_CAP + 1:
		sum += clampi(lvl - t * UPGRADE_STEP, 0, UPGRADE_STEP) * float(UPGRADE_FALLOFF[mini(t, UPGRADE_FALLOFF.size() - 1)])
	return int(round(sum * int(UPGRADE_DEFS[key]["per"])))

## Niveau d'une amélioration, ÉCRÊTÉ à son max (borne le bonus même si une sauvegarde
## antérieure au plafond en contenait davantage — cap, sans toucher à la valeur stockée).
func upgrade_level(key: String) -> int:
	return clampi(int(meta_upgrades.get(key, 0)), 0, upgrade_cap())

func upgrade_at_max(key: String) -> bool:
	return int(meta_upgrades.get(key, 0)) >= upgrade_cap()

func meta_bonus(key: String) -> int:
	return upgrade_bonus_at(key, upgrade_level(key))

func buy_upgrade(key: String) -> bool:
	if not can_buy_upgrade(key):           # plafond de la boucle, or ou éclats insuffisants
		return false
	var cost := upgrade_cost(key)
	var sh := upgrade_shards(key)
	if meta_gold >= cost:
		meta_gold -= cost
		meta_shards -= sh
		meta_upgrades[key] += 1
		save_meta()
		return true
	return false

# ------------------------------------------------------------------ #9a arbre de déblocages
func is_unlocked(id: String) -> bool:
	return unlocks.get(id, false)

func unlock_cost(id: String) -> int:
	return int(UNLOCK_DEFS[id]["cost"])

func unlock_label(id: String) -> String:
	var d: Dictionary = UNLOCK_DEFS[id]
	return d["en"] if language == Language.EN else d["fr"]

## Prérequis rempli (nœud parent débloqué, ou racine).
func unlock_available(id: String) -> bool:
	var pre: String = UNLOCK_DEFS[id]["prereq"]
	return pre == "" or is_unlocked(pre)

func can_buy_unlock(id: String) -> bool:
	return not is_unlocked(id) and unlock_available(id) and meta_gold >= unlock_cost(id)

func buy_unlock(id: String) -> bool:
	if not can_buy_unlock(id):
		return false
	meta_gold -= unlock_cost(id)
	unlocks[id] = true
	save_meta()
	if unlocks.size() >= 3:
		unlock_achievement("collector")
	if id == "familiar":
		unlock_achievement("companion")
	return true

# ------------------------------------------------------------------ forgeron étendu
## Nom affiché d'une arme (l'arme de base n'a pas de nom via weapon_name()).
## Armes montrées à la forge : celles de base, puis les armes NG+ une fois leur boucle atteinte.
func forge_weapons() -> Array:
	return WEAPON_IDS.filter(func(w): return int(ARSENAL.wpn(w).get("ng", 0)) <= best_ng_tier())

func weapon_label(wt: int) -> String:
	var n := weapon_name(wt)
	return n if n != "" else L("wpn_basic")

func bosses_beaten() -> int:
	return int(meta_stats.get("bosses_beaten", 0))

# -- Maîtrise d'arme (effets réels en combat) --
func weapon_mastery_cap() -> int:
	return clampi(2 + forge_tier, 2, WEAPON_MASTERY_MAX)   # tier 0->2 … tier 3->5
func weapon_mastery_level(wt: int) -> int:
	return int(weapon_mastery.get(wt, 0))
func weapon_mastery_cost(wt: int) -> Dictionary:
	var lvl := weapon_mastery_level(wt)
	return {"gold": 40 + lvl * 35, "shards": 1 + lvl}
func weapon_mastery_maxed(wt: int) -> bool:
	return weapon_mastery_level(wt) >= weapon_mastery_cap()
func can_master_weapon(wt: int) -> bool:
	if weapon_mastery_maxed(wt):
		return false
	var c := weapon_mastery_cost(wt)
	return meta_gold >= int(c["gold"]) and meta_shards >= int(c["shards"])
func buy_weapon_mastery(wt: int) -> bool:
	# Transaction ATOMIQUE : rien n'est déduit si l'achat n'est pas intégralement payable.
	if not can_master_weapon(wt):
		return false
	var c := weapon_mastery_cost(wt)
	meta_gold -= int(c["gold"]); meta_shards -= int(c["shards"])
	weapon_mastery[wt] = weapon_mastery_level(wt) + 1
	save_meta()
	return true

# -- Multiplicateurs lus en COMBAT (maîtrise + rune) : source unique, pas de stat fictive --
func weapon_dmg_mult(wt: int) -> float:
	var m := float(ARSENAL.wpn(wt).get("dmg", 1.0)) + weapon_mastery_level(wt) * WEAPON_MASTERY_DMG
	if String(weapon_rune.get(wt, "")) == "power": m += 0.12
	return m
func weapon_cooldown_mult(wt: int) -> float:
	var m := 1.0 - weapon_mastery_level(wt) * WEAPON_MASTERY_CDR
	if String(weapon_rune.get(wt, "")) == "swift": m -= 0.12
	return clampf(m, 0.6, 1.0) * float(ARSENAL.wpn(wt).get("cd", 1.0))
func weapon_crit_bonus(wt: int) -> int:
	var b := weapon_mastery_level(wt) * WEAPON_MASTERY_CRIT
	if String(weapon_rune.get(wt, "")) == "keen": b += 8
	return b
func weapon_leech(wt: int) -> int:
	return (1 if String(weapon_rune.get(wt, "")) == "leech" else 0) + int(ARSENAL.wpn(wt).get("leech", 0))

# -- Reforge (rerolle la rune, borné, contrôlé : toujours différente de l'actuelle) --
func rune_label(id: String) -> String:
	if id == "" or not RUNE_DEFS.has(id):
		return L("rune_none")
	return RUNE_DEFS[id]["en"] if language == Language.EN else RUNE_DEFS[id]["fr"]
func weapon_rune_id(wt: int) -> String:
	return String(weapon_rune.get(wt, ""))
func reforge_cost(_wt: int) -> Dictionary:
	return {"gold": 120, "shards": 3}
func can_reforge(wt: int) -> bool:
	if forge_tier < 1:
		return false
	var c := reforge_cost(wt)
	return meta_gold >= int(c["gold"]) and meta_shards >= int(c["shards"])
func reforge_weapon(wt: int) -> String:
	if not can_reforge(wt):
		return ""
	var c := reforge_cost(wt)
	meta_gold -= int(c["gold"]); meta_shards -= int(c["shards"])
	var cur := weapon_rune_id(wt)
	var pool: Array = RUNE_IDS.filter(func(r: String) -> bool: return r != cur)
	var pick: String = pool[randi() % pool.size()]
	weapon_rune[wt] = pick
	save_meta()
	return pick

# -- Paliers de forge (progression : boss battus + coût) --
func forge_tier_next() -> int:
	return forge_tier + 1
func forge_is_max_tier() -> bool:
	return forge_tier_next() >= FORGE_TIER_DEFS.size()
func forge_tier_label(t: int) -> String:
	var d: Dictionary = FORGE_TIER_DEFS[clampi(t, 0, FORGE_TIER_DEFS.size() - 1)]
	return d["en"] if language == Language.EN else d["fr"]
func forge_tier_boss_ok() -> bool:
	if forge_is_max_tier():
		return false
	return bosses_beaten() >= int(FORGE_TIER_DEFS[forge_tier_next()].get("boss", 0))
func forge_tier_cost() -> Dictionary:
	if forge_is_max_tier():
		return {"gold": 0, "shards": 0}
	var d: Dictionary = FORGE_TIER_DEFS[forge_tier_next()]
	return {"gold": int(d.get("gold", 0)), "shards": int(d.get("shards", 0))}
func can_upgrade_forge() -> bool:
	if forge_is_max_tier() or not forge_tier_boss_ok():
		return false
	var c := forge_tier_cost()
	return meta_gold >= int(c["gold"]) and meta_shards >= int(c["shards"])
func upgrade_forge() -> bool:
	if not can_upgrade_forge():
		return false
	var c := forge_tier_cost()
	meta_gold -= int(c["gold"]); meta_shards -= int(c["shards"])
	forge_tier += 1
	save_meta()
	return true

# -- Recettes de fabrication (effets permanents réutilisant l'existant) --
func recipe_label(id: String) -> String:
	var d: Dictionary = RECIPE_DEFS[id]
	return d["en"] if language == Language.EN else d["fr"]
func recipe_available(id: String) -> bool:
	return forge_tier >= int(RECIPE_DEFS[id]["tier"])
func recipe_maxed(id: String) -> bool:
	var d: Dictionary = RECIPE_DEFS[id]
	if id == "relic_pact":
		return forge_extra_relics >= int(d.get("cap", 2))
	return false
func can_craft(id: String) -> bool:
	if not recipe_available(id) or recipe_maxed(id):
		return false
	var d: Dictionary = RECIPE_DEFS[id]
	return meta_gold >= int(d["gold"]) and meta_shards >= int(d["shards"])
func craft_recipe(id: String) -> bool:
	if not can_craft(id):
		return false
	var d: Dictionary = RECIPE_DEFS[id]
	meta_gold -= int(d["gold"]); meta_shards -= int(d["shards"])
	match id:
		"exchange":
			meta_gold += int(d["give_gold"])
		"temper_all":
			for wt in WEAPON_IDS:
				if not weapon_mastery_maxed(wt):
					weapon_mastery[wt] = weapon_mastery_level(wt) + 1
		"relic_pact":
			forge_extra_relics = mini(int(d.get("cap", 2)), forge_extra_relics + 1)
	save_meta()
	return true

## Éclats gagnés en battant un boss (appelé par register_boss_beaten). Immédiat + persisté.
func award_boss_shards(no_hit: bool) -> void:
	var n := 2 + (1 if no_hit else 0) + ngplus_tier()     # boucles NG+ : plus d'éclats
	meta_shards += n
	meta_add("shards_total", n)

# ------------------------------------------------------------------ #9b run quotidienne
func today_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

func daily_seed() -> int:
	var c := daily_config()
	if not c.is_empty():
		return abs(int(c.get("seed", 0)))        # graine déterministe du défi (Go)
	return abs(hash("daily:" + today_key()))

# ------------------------------------------------------------------ défis quotidiens (Go)
## Catalogue déterministe généré par tools/daily (main.go) -> assets/data/daily_challenges.json.
var daily_catalog: Array = []     # liste de configs {day,class,mods,difficulty,objective_*,seed}
var daily_days: int = 0
var daily_mods: Array = []         # modificateurs imposés par le défi du jour (en cours de run)

func load_daily_catalog() -> void:
	var path := "res://assets/data/daily_challenges.json"
	if not FileAccess.file_exists(path):
		push_warning("[GameData] daily_challenges.json absent")
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var ch = data.get("challenges", [])
	daily_catalog = ch if ch is Array else []
	daily_days = maxi(1, int(data.get("days", daily_catalog.size())))

## Jours écoulés depuis l'époque Unix en UTC : identique pour tous les joueurs à une date donnée.
func today_day() -> int:
	return int(Time.get_unix_time_from_system()) / 86400

## Config du défi du jour (ou {} si catalogue absent). Rotation = today_day modulo le nombre de défis.
func daily_config() -> Dictionary:
	if daily_catalog.is_empty():
		return {}
	var idx: int = today_day() % daily_catalog.size()
	var c = daily_catalog[idx]
	return c if c is Dictionary else {}

## Secondes avant la prochaine rotation (minuit UTC).
func daily_seconds_left() -> int:
	var now := int(Time.get_unix_time_from_system())
	return 86400 - (now % 86400)

## Objectif affiché du défi du jour (langue courante).
func daily_objective() -> String:
	var c := daily_config()
	if c.is_empty():
		return ""
	return String(c.get("objective_en" if language == Language.EN else "objective_fr", ""))

# --- Suivi INDIVIDUEL de l'objectif du jour (validation réelle via les stats de run) ---
signal daily_objective_done(reward)
var _daily_obj_done := false

## Réinitialise le suivi au début d'un défi quotidien.
func reset_daily_objective() -> void:
	_daily_obj_done = false

## Valeur courante de l'objectif selon son type (stats de run / progression).
func _daily_obj_current() -> int:
	var c := daily_config()
	match String(c.get("objective_type", "")):
		"rooms":  return int(run_stats.get("rooms", 0))
		"kills":  return int(run_stats.get("kills", 0))
		"gold":   return int(run_stats.get("gold", 0))
		"reach_world": return current_world() + 1
		"boss", "boss_no_dmg": return 1 if _daily_obj_done else 0
		_: return 0

## État complet de l'objectif du jour (pour l'UI / HUD).
func daily_obj_state() -> Dictionary:
	var c := daily_config()
	if c.is_empty():
		return {}
	var tgt := int(c.get("objective_target", 1))
	return {
		"type": String(c.get("objective_type", "")),
		"name": daily_objective(),
		"target": tgt,
		"reward": int(c.get("objective_reward", 0)),
		"cur": mini(_daily_obj_current(), tgt),
		"done": _daily_obj_done,
	}

## Vérifie les objectifs à base de seuil (rooms/kills/gold/reach_world).
func check_daily_objective() -> void:
	if not daily_mode or _daily_obj_done:
		return
	var c := daily_config()
	var t := String(c.get("objective_type", ""))
	if t in ["rooms", "kills", "gold", "reach_world"]:
		if _daily_obj_current() >= int(c.get("objective_target", 1)):
			_mark_daily_done()

## Événement de boss vaincu : valide les objectifs « boss » et « boss sans dégât ».
func _daily_boss_event(no_hit: bool) -> void:
	if not daily_mode or _daily_obj_done:
		return
	var t := String(daily_config().get("objective_type", ""))
	if t == "boss" or (t == "boss_no_dmg" and no_hit):
		_mark_daily_done()

func _mark_daily_done() -> void:
	_daily_obj_done = true
	var reward := int(daily_config().get("objective_reward", 0))
	if reward > 0:
		meta_gold += reward
		save_meta()
	daily_objective_done.emit(reward)

## Score d'une descente à partir de run_stats (kills, salles, or, profondeur, temps).
func compute_run_score() -> int:
	var s := run_stats
	var depth: int = loop_count + 1
	var score := int(s.get("gold", 0)) + int(s.get("kills", 0)) * 5 + int(s.get("elites", 0)) * 15
	score += int(s.get("rooms", 0)) * 10 + depth * 150
	var t := run_elapsed_sec()
	score += maxi(0, 600 - t)              # bonus de rapidité (jusqu'à 10 min)
	return maxi(0, score)

## Enregistre le score du jour s'il bat le précédent. Renvoie true si nouveau record.
func record_daily(score: int) -> bool:
	var k := today_key()
	if score > int(daily_scores.get(k, 0)):
		daily_scores[k] = score
		save_meta()
		return true
	return false

# ------------------------------------------------------------------ #9c modificateurs NG+
func ngplus_tier() -> int:
	return int(loop_count / WORLD_COUNT)

## ids des modificateurs actifs (un de plus par palier NG+, cumulatifs).
func active_ng_mods() -> Array:
	# En défi quotidien, les modificateurs IMPOSÉS priment (les effets gameplay
	# existants réagissent déjà à has_ng_mod, qui lit cette liste).
	if daily_mode and not daily_mods.is_empty():
		return daily_mods.duplicate()
	var out: Array = []
	for i in mini(ngplus_tier(), NGPLUS_MODS.size()):
		out.append(NGPLUS_MODS[i]["id"])
	# Présage de run : son « bane » s'ajoute aux modificateurs actifs.
	if run_omen.has("bane") and not out.has(run_omen["bane"]):
		out.append(run_omen["bane"])
	return out

# ------------------------------------------------------------------ Présages (variété)
## Présage = modificateur de run tiré à l'entrée du donjon : une contrainte (bane, via
## les effets de modificateurs EXISTANTS) compensée par un bonus (boon). Varie les parties.
var run_omen: Dictionary = {}     # {bane, boon, fr, en} ou vide
var omen_relic_given := false     # relique de départ du présage « Famine » déjà accordée ?

const OMENS := [
	{"bane": "elites", "boon": "gold",  "fr": "Nuée vorace — plus d'élites, mais +50 % d'or", "en": "Ravenous swarm — more elites, but +50% gold"},
	{"bane": "tough",  "boon": "dmg",   "fr": "Chair coriace — ennemis endurcis, mais +20 % de dégâts", "en": "Tough flesh — hardened foes, but +20% damage"},
	{"bane": "scarce", "boon": "relic", "fr": "Famine — soins réduits, mais une relique au départ", "en": "Famine — scarce healing, but a starting relic"},
	{"bane": "swift",  "boon": "speed", "fr": "Tempête — ennemis plus rapides, mais +15 % de vitesse", "en": "Storm — swifter foes, but +15% move speed"},
]

## Tire un présage pour la run (40 % de chance), hors quotidien / nocturne. Idempotent par run.
func roll_run_omen() -> void:
	run_omen = {}
	omen_relic_given = false
	if daily_mode or nightmare_mode:
		return
	if randf() < 0.4:
		run_omen = OMENS[randi() % OMENS.size()]

func omen_text() -> String:
	if run_omen.is_empty():
		return ""
	return String(run_omen.get("en" if language == Language.EN else "fr", ""))

func _omen_boon() -> String:
	return String(run_omen.get("boon", ""))

func omen_gold_mult() -> float:
	return 1.5 if _omen_boon() == "gold" else 1.0

func omen_dmg_mult() -> float:
	return 1.2 if _omen_boon() == "dmg" else 1.0

func omen_speed_mult() -> float:
	return 1.15 if _omen_boon() == "speed" else 1.0

func omen_start_relic() -> bool:
	return _omen_boon() == "relic"

func has_ng_mod(id: String) -> bool:
	return id in active_ng_mods()

## #11 — Dernier cycle : le twist « tu es la malédiction » s'exprime mécaniquement
## à partir du 2e cycle NG+ complet (là où le Créateur révèle « Tu es la malédiction »).
func is_curse_cycle() -> bool:
	return ngplus_tier() >= 2

# --- #11 (approfondi) : corruption des salles + prédation + issue finale ---
## Corruption accumulée pendant le cycle-malédiction (salles traversées + créatures dévorées).
## Réinitialisée à chaque MONDE (reset_run_stats à l'entrée du donjon), conservée à la reprise. 0 → CURSE_TAINT_FULL.
var curse_taint := 0
const CURSE_TAINT_FULL := 60.0

## Niveau de corruption 0→1 (borné). Pilote l'assombrissement/violacement des salles.
func curse_corruption() -> float:
	return clampf(float(curse_taint) / CURSE_TAINT_FULL, 0.0, 1.0)

## N'incrémente la corruption QUE dans le cycle-malédiction (sans effet ailleurs).
func add_curse_taint(n: int = 1) -> void:
	if is_curse_cycle():
		# Plafonnée à FULL : au-delà, aucun effet (curse_corruption() est bornée) -> compteur borné,
		# donc valeur sauvegardée/restaurée toujours dans [0, FULL].
		curse_taint = mini(curse_taint + n, int(CURSE_TAINT_FULL))

## Teinte d'ambiance d'une salle corrompue : plus la corruption monte, plus c'est sombre et violacé.
func curse_ambient(base: Color) -> Color:
	var k := curse_corruption()
	var tainted := base.darkened(0.15 + 0.3 * k)
	return tainted.lerp(Color(0.42, 0.18, 0.6), 0.22 + 0.4 * k)

## Bannière de révélation, dont le sous-texte ENFLE monde après monde (la voix du reflet grandit).
func curse_banner(world_idx: int) -> String:
	var subs := [
		L("curse_sub"), L("curse_sub"), L("curse_sub_mid"), L("curse_sub_mid"),
		L("curse_sub_late"), L("curse_sub_late"), L("curse_sub_final"),
	]
	var i := clampi(world_idx, 0, subs.size() - 1)
	return "%s\n%s" % [L("curse_reveal"), subs[i]]

## Issue finale : vaincre le dernier monde en cycle-malédiction. Marque le succès secret.
func mark_curse_ending() -> void:
	meta_mark("curse_ending_seen")

## Texte de l'écran de fin dédié (CurseEnding), révélé ligne à ligne.
func curse_ending_lines() -> Array:
	var out: Array = []
	for i in range(1, 7):
		out.append(L("curse_end_l%d" % i))
	return out

# ------------------------------------------------------------------ « Le Reflet » (monde nocturne)
## Nom du boss-reflet (ta propre classe, corrompue).
func reflet_name() -> String:
	return "The Reflection" if language == Language.EN else "Le Reflet"

## Dialogue OUVERT d'avant-combat (le Reflet, c'est TOI). Chaque entrée : {who, text} ;
## une entrée {who:"choice", choices:[...]} présente un choix libre (sans conséquence mécanique —
## l'issue reste le combat, mais le joueur prend position). Reprend le twist « tu es la malédiction ».
func reflet_dialogue() -> Array:
	if language == Language.EN:
		return [
			{"who": "…", "text": "You climb out of the last world — and the sky is wrong. Starless. Nocturnal. Something waits at its center, wearing your silhouette."},
			{"who": reflet_name(), "text": "\"There it is. The end you begged for. But look at me. You know this face.\""},
			{"who": "choice", "choices": ["\"You are not me.\"", "\"…I know what you are.\""]},
			{"who": reflet_name(), "text": "\"No curse was ever cast upon you. You ARE the curse. Every loop, you carried it deeper — and now it wears a body. Mine. Yours.\""},
			{"who": reflet_name(), "text": "\"Each time you close the loop, I grow stronger. Soon I will be unbeatable. Perhaps I already am. Come — let us find out together.\""},
		]
	return [
		{"who": "…", "text": "Tu émerges du dernier monde — et le ciel est faux. Sans étoiles. Nocturne. En son centre, quelque chose attend, portant ta silhouette."},
		{"who": reflet_name(), "text": "« Te voilà. La fin que tu implorais. Mais regarde-moi. Tu connais ce visage. »"},
		{"who": "choice", "choices": ["« Tu n'es pas moi. »", "« …Je sais ce que tu es. »"]},
		{"who": reflet_name(), "text": "« Aucune malédiction ne t'a frappé. Tu ES la malédiction. À chaque boucle, tu l'as enfouie plus profond — et voilà qu'elle a un corps. Le mien. Le tien. »"},
		{"who": reflet_name(), "text": "« Chaque fois que tu boucles la boucle, je grandis. Bientôt, je serai imbattable. Peut-être le suis-je déjà. Viens — nous allons le découvrir ensemble. »"},
	]

## Réplique du Reflet à chaque changement de phase (2 et 3), + coup de grâce.
func reflet_taunt(phase: int) -> String:
	if language == Language.EN:
		match phase:
			2: return "\"Good. You still fight. I fought too — every single time.\""
			3: return "\"THIS is what you are underneath. Stop pretending you didn't know.\""
			_: return "\"Again. And again. And again…\""
	match phase:
		2: return "« Bien. Tu te débats encore. Moi aussi je me suis débattu — à chaque fois. »"
		3: return "« VOILÀ ce que tu es, dessous. Cesse de faire semblant de l'ignorer. »"
		_: return "« Encore. Et encore. Et encore… »"

func ng_mod_label(id: String) -> String:
	for m in NGPLUS_MODS:
		if m["id"] == id:
			return m["en"] if language == Language.EN else m["fr"]
	return id

# ------------------------------------------------------------------ #10 succès
## Charge le catalogue généré par Go (tools/achievements -> assets/data/achievements.json).
func load_ach_catalog() -> void:
	var path := "res://assets/data/achievements.json"
	if not FileAccess.file_exists(path):
		push_warning("[GameData] achievements.json absent")
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("achievements"):
		push_warning("[GameData] achievements.json illisible")
		return
	ach_catalog.clear(); ach_order.clear()
	for e in data["achievements"]:
		ach_catalog[e["id"]] = e
		ach_order.append(e["id"])

func has_achievement(id: String) -> bool:
	return achievements.get(id, false)

func ach_name(id: String) -> String:
	var d: Dictionary = ach_catalog.get(id, {})
	return String(d.get("name_en" if language == Language.EN else "name_fr", id))

func ach_desc(id: String) -> String:
	var d: Dictionary = ach_catalog.get(id, {})
	return String(d.get("desc_en" if language == Language.EN else "desc_fr", ""))

func ach_is_hidden(id: String) -> bool:
	return bool(ach_catalog.get(id, {}).get("hidden", false))

func ach_category(id: String) -> String:
	return String(ach_catalog.get(id, {}).get("cat", ""))

## Progression courante d'un succès : [valeur, objectif] (pour la barre de progression).
func ach_progress(id: String) -> Array:
	var d: Dictionary = ach_catalog.get(id, {})
	if d.is_empty():
		return [0, 1]
	var goal: int = int(d.get("goal", d.get("need", 1)))
	var cur: int = int(_eval_stats().get(String(d.get("stat", "")), 0))
	return [mini(cur, goal), maxi(1, goal)]

# --- Compteurs persistants (meta_stats) ---------------------------------------
func meta_add(key: String, n: int = 1) -> void:
	meta_stats[key] = int(meta_stats.get(key, 0)) + n
	check_achievements()
func meta_max(key: String, v: int) -> void:
	meta_stats[key] = maxi(int(meta_stats.get(key, 0)), v)
	check_achievements()
func meta_mark(key: String) -> void:    # pose un drapeau 0/1 (événement unique)
	if int(meta_stats.get(key, 0)) < 1:
		meta_stats[key] = 1
		check_achievements()

## Hooks de jeu dédiés (appelés aux sites d'événements) ------------------------
func register_boss_beaten(world_idx: int, no_hit: bool) -> void:
	meta_mark("boss_w%d" % clampi(world_idx, 0, 6))
	var n := 0
	for w in range(7):
		n += int(meta_stats.get("boss_w%d" % w, 0))
	meta_stats["bosses_beaten"] = n
	award_boss_shards(no_hit)          # éclats de forge (ressource de run), persistés ci-dessous
	save_meta()
	if no_hit:
		meta_add("no_hit_bosses")
	if nightmare_mode:
		meta_mark("reflection_beaten")
	_daily_boss_event(no_hit)          # objectif du jour « boss » / « boss sans dégât »
	discover_lore("boss_%d" % clampi(world_idx, 0, 6))   # fragment de lore du boss
	check_achievements()
func register_class_played(class_idx: int) -> void:
	meta_mark("class_%d" % clampi(class_idx, 0, 5))
	var n := 0
	for c in range(6):
		n += int(meta_stats.get("class_%d" % c, 0))
	meta_stats["classes_played"] = n
	check_achievements()
func register_world_reached(world_idx: int) -> void:
	meta_mark("world_%d" % clampi(world_idx, 0, 6))
	meta_max("max_world", world_idx)
	# Boucle NG+ atteinte : relève le plafond des statistiques (hors défi du jour et essais DEV).
	register_loop_reached()
	discover_lore("world_%d" % clampi(world_idx, 0, 6))   # fragment de lore du lieu
	if daily_mode:
		check_daily_objective()        # objectif du jour « atteindre le monde N »

# ------------------------------------------------------------------ Lore / Codex
signal lore_discovered(id)
var found_lore: Array = []   # ids des fragments découverts (persistant)

## Fragments de lore : narration environnementale découverte par la progression.
## Chaque LIEU (world_N) se révèle en l'atteignant ; chaque BOSS (boss_N) en le vainquant.
const LORE_FRAGMENTS := {
	"world_0": {"fr": ["Les Cavernes de Fortune", "On raconte qu'il suffit de descendre pour s'enrichir. Les os qui tapissent l'entrée racontent une autre histoire : personne n'est jamais remonté les poches pleines."],
		"en": ["The Caverns of Fortune", "They say one need only descend to grow rich. The bones lining the entrance tell another tale: none ever climbed back out with full pockets."]},
	"world_1": {"fr": ["Les Catacombes sans Fin", "Ici, la mort fut abolie — non par miracle, mais par malédiction. Les morts ne reposent pas : ils attendent, patients, que tu les rejoignes."],
		"en": ["The Endless Catacombs", "Here death was abolished — not by miracle, but by curse. The dead do not rest: they wait, patient, for you to join them."]},
	"world_2": {"fr": ["Les Jardins de Chair", "Un parfum doux masque la pourriture. Chaque âme qui s'attarde y laisse sa marque — et en emporte une autre, battant sous la peau."],
		"en": ["The Gardens of Flesh", "A sweet scent masks the rot. Every soul that lingers leaves its mark — and carries away another, beating beneath the skin."]},
	"world_3": {"fr": ["Le Seuil de Pierre", "De vastes gardiens furent façonnés pour tenir cette porte. Ils n'ont jamais demandé à exister. Comme toi, ils obéissent à une volonté qui les dépasse."],
		"en": ["The Stone Threshold", "Vast guardians were shaped to hold this gate. They never asked to exist. Like you, they obey a will beyond them."]},
	"world_4": {"fr": ["La Spirale d'Aetherax", "Le temps s'y replie sur lui-même. Les inscriptions murales se répètent, identiques, à des siècles d'intervalle. Tu les as déjà lues. Tu les reliras."],
		"en": ["Aetherax's Spiral", "Here time folds upon itself. The wall-carvings repeat, identical, centuries apart. You have read them before. You will read them again."]},
	"world_5": {"fr": ["L'Atelier du Créateur", "Tout, ici, a été conçu : les monstres, les pièges, l'espoir que tu ressens. Un puits sans fond où l'on croit monter en descendant."],
		"en": ["The Creator's Workshop", "Everything here was designed: the monsters, the traps, the hope you feel. A bottomless pit where one believes they climb by descending."]},
	"world_6": {"fr": ["Sous le Créateur", "Il n'y a pas de nom pour ce qui vit plus bas. Le Créateur lui-même n'était qu'une porte. Tu n'aurais pas dû la franchir."],
		"en": ["Beneath the Creator", "There is no name for what dwells below. The Creator itself was only a door. You should not have opened it."]},
	"boss_0": {"fr": ["Le Roi Gobelin", "Jadis un simple pilleur, il descendit si profond qu'il oublia le chemin du retour. Sa couronne est faite des dents de ceux qu'il a devancés."],
		"en": ["The Goblin King", "Once a mere looter, he delved so deep he forgot the way back. His crown is made of the teeth of those he outlasted."]},
	"boss_1": {"fr": ["Le Roi Liche", "Un érudit qui chercha à vaincre la mort. Il réussit. C'est précisément là son châtiment : ne plus jamais finir."],
		"en": ["The Lich King", "A scholar who sought to defeat death. He succeeded. That, precisely, is his punishment: to never end again."]},
	"boss_2": {"fr": ["La Reine Démoniaque", "Elle n'enchaîne personne : elle offre. Chaque pacte semble un cadeau, jusqu'à ce que l'on sente la marque battre, et comprenne qu'on lui appartient."],
		"en": ["The Demon Queen", "She chains no one: she offers. Each pact seems a gift, until you feel the mark beat, and realize you are hers."]},
	"boss_3": {"fr": ["Le Roi Golem", "Le plus ancien gardien. Il a vu passer des milliers d'aventuriers. Il se souvient de chacun. Il espère, à chaque fêlure, que ce sera la dernière."],
		"en": ["The Golem King", "The oldest guardian. He has watched thousands of adventurers pass. He remembers each. With every crack, he hopes it will be his last."]},
	"boss_4": {"fr": ["Aetherax l'Infini", "Il ne garde pas une porte : il garde la boucle. Le détruire ne change rien. Il existe à travers chaque répétition, indifférent, éternel."],
		"en": ["Aetherax the Endless", "He guards no door: he guards the loop. Destroying him changes nothing. He exists across every repetition, indifferent, eternal."]},
	"boss_5": {"fr": ["Le Créateur", "Il te connaît. Il t'a vu vaincre et recommencer d'innombrables fois. Sa tristesse n'est pas feinte : il sait ce que tu refuses encore de voir."],
		"en": ["The Creator", "He knows you. He has watched you win and begin again countless times. His sorrow is not feigned: he knows what you still refuse to see."]},
	"boss_6": {"fr": ["L'Ombre Primordiale", "Avant le Créateur, avant la boucle, avant les mots : elle était. On ne la vainc pas. On ne fait que retarder son silence."],
		"en": ["The Primordial Shadow", "Before the Creator, before the loop, before words: it was. One does not defeat it. One only delays its silence."]},
}
const LORE_ORDER := ["world_0", "boss_0", "world_1", "boss_1", "world_2", "boss_2",
	"world_3", "boss_3", "world_4", "boss_4", "world_5", "boss_5", "world_6", "boss_6"]

func discover_lore(id: String) -> void:
	if not LORE_FRAGMENTS.has(id) or found_lore.has(id):
		return
	found_lore.append(id)
	save_meta()
	lore_discovered.emit(id)

func lore_title(id: String) -> String:
	var f: Dictionary = LORE_FRAGMENTS.get(id, {})
	var a: Array = f.get("en" if language == Language.EN else "fr", ["", ""])
	return a[0]

func lore_text(id: String) -> String:
	var f: Dictionary = LORE_FRAGMENTS.get(id, {})
	var a: Array = f.get("en" if language == Language.EN else "fr", ["", ""])
	return a[1]

func has_lore(id: String) -> bool:
	return found_lore.has(id)

# ------------------------------------------------------------------ événements de salle
## Événements de salle : variété à l'échelle de la rencontre (en plus des présages de run).
## Chaque entrée : cat (catégorie), min_world (profondeur requise), weight (fréquence relative).
## L'affectation est SEEDÉE dans WorldGenerator -> reproductible à graine égale (parité solo/coop,
## reprise de partie). Les effets sont appliqués par Room (solo) et SharedWorld (coop, combat).
const EVENT_CHANCE := 0.5      # (0,33 -> 0,5 : chaque événement porte désormais un effet réel, cf. RoomFx)
var rfx = preload("res://scripts/RoomFx.gd").new()   # effet de la salle en cours (bonus / malus)
const ROOM_EVENTS := {
	# Combat
	"ambush":     {"cat": "combat", "min_world": 0, "weight": 5},
	"horde":      {"cat": "combat", "min_world": 0, "weight": 4},
	"elite_pack": {"cat": "combat", "min_world": 1, "weight": 4},
	# Exploration
	"cache":      {"cat": "explore", "min_world": 0, "weight": 4},
	"lore":       {"cat": "explore", "min_world": 0, "weight": 3},
	# Récompense
	"merchant":   {"cat": "reward", "min_world": 1, "weight": 2},
	"blessing":   {"cat": "reward", "min_world": 1, "weight": 2},
	"gilded":     {"cat": "reward", "min_world": 0, "weight": 3},
	# Risque / décision
	"bargain":    {"cat": "risk", "min_world": 2, "weight": 2},
	"glass":      {"cat": "risk", "min_world": 1, "weight": 2},
	# Environnemental (identité de biome plus marquée aux mondes profonds)
	"volatile":   {"cat": "env", "min_world": 2, "weight": 3},
	"dark":       {"cat": "env", "min_world": 1, "weight": 3},
	# Effets seuls (aucune rencontre ajoutée) : bénéfiques puis néfastes.
	"fury":       {"cat": "reward", "min_world": 0, "weight": 3},
	"spring":     {"cat": "reward", "min_world": 0, "weight": 3},
	"focus":      {"cat": "reward", "min_world": 0, "weight": 3},
	"ward":       {"cat": "reward", "min_world": 0, "weight": 3},
	"gale":       {"cat": "reward", "min_world": 0, "weight": 2},
	"weak":       {"cat": "risk", "min_world": 1, "weight": 3},
	"stone":      {"cat": "risk", "min_world": 0, "weight": 3},
	"frenzy":     {"cat": "risk", "min_world": 1, "weight": 3},
	"wither":     {"cat": "risk", "min_world": 1, "weight": 2},
	"leaden":     {"cat": "risk", "min_world": 1, "weight": 2},
	"embers":     {"cat": "env", "min_world": 2, "weight": 3},
}

## Libellé localisé court d'un événement (bannière en jeu). fr/en inline (hors grande table L).
func event_label(id: String) -> String:
	var fr := {
		"ambush": "Embuscade !", "horde": "Déferlante", "elite_pack": "Meute d'élite",
		"cache": "Cache secrète", "lore": "Murmure ancien", "merchant": "Marchand errant",
		"blessing": "Bénédiction", "gilded": "Salle dorée", "bargain": "Pacte tentant",
		"glass": "Fil du rasoir", "volatile": "Air instable", "dark": "Ténèbres",
	}
	var en := {
		"ambush": "Ambush!", "horde": "Onslaught", "elite_pack": "Elite pack",
		"cache": "Hidden cache", "lore": "Ancient whisper", "merchant": "Wandering merchant",
		"blessing": "Blessing", "gilded": "Gilded room", "bargain": "Tempting pact",
		"glass": "Razor's edge", "volatile": "Volatile air", "dark": "Darkness",
	}
	var d: Dictionary = en if language == Language.EN else fr
	if not d.has(id) and rfx.TABLE.has(id):
		return str(rfx.TABLE[id]["en" if language == Language.EN else "fr"])
	return d.get(id, "")

## Couleur de la bannière d'événement (par catégorie).
func event_color(id: String) -> Color:
	match ROOM_EVENTS.get(id, {}).get("cat", ""):
		"combat": return Color(1.0, 0.45, 0.35)
		"explore": return Color(0.6, 0.85, 1.0)
		"reward": return Color(1.0, 0.85, 0.35)
		"risk": return Color(0.85, 0.4, 0.9)
		"env": return Color(0.65, 0.95, 0.65)
		_: return Color.WHITE

## Table de stats APLATIE (méta persistantes + run courante + dérivées) évaluée par les conditions.
func _eval_stats() -> Dictionary:
	var s := meta_stats.duplicate(true)
	s["max_loop"] = max_loop
	s["gold_total"] = int(meta_stats.get("gold_total", 0))
	s["perks_unlocked"] = unlocks.size()
	s["familiars_unlocked"] = 1 if unlocks.has("familiar") else 0
	# run courante (préfixe run_)
	s["run_kills"] = int(run_stats.get("kills", 0))
	s["run_elites"] = int(run_stats.get("elites", 0))
	s["run_gold"] = int(run_stats.get("gold", 0))
	s["run_damage"] = int(run_stats.get("damage", 0))
	s["run_max_combo"] = int(run_stats.get("max_combo", 0))
	s["run_flawless_rooms"] = int(run_stats.get("flawless_rooms", 0))
	return s

## Débloque un succès (idempotent). Émet le signal (toast) + accorde le titre éventuel.
func unlock_achievement(id: String) -> void:
	if not ach_catalog.has(id) or achievements.get(id, false):
		return
	achievements[id] = true
	var e: Dictionary = ach_catalog[id]
	if String(e.get("title_fr", "")) != "" and not earned_titles.has(id):
		earned_titles.append(id)               # titre cosmétique débloqué
	save_meta()
	achievement_unlocked.emit(id)
	# TODO Steam: si NetManager.steam_available() → Steam.setAchievement(id)

## Titre lisible (langue courante) associé à un id de succès (pour l'affichage du profil/lobby).
func title_text(id: String) -> String:
	var e: Dictionary = ach_catalog.get(id, {})
	return String(e.get("title_en" if language == Language.EN else "title_fr", ""))

## Évalue TOUT le catalogue : débloque chaque succès dont la condition (stat >= need) est remplie.
func check_achievements() -> void:
	if ach_catalog.is_empty():
		return
	var s := _eval_stats()
	for id in ach_order:
		if achievements.get(id, false):
			continue
		var e: Dictionary = ach_catalog[id]
		if int(s.get(String(e.get("stat", "")), 0)) >= int(e.get("need", 1)):
			unlock_achievement(id)

# ------------------------------------------------------------------ remap clavier
func _apply_bind(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	# Retire uniquement les événements CLAVIER (garde manette/souris).
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var k := InputEventKey.new()
	k.keycode = keycode
	InputMap.action_add_event(action, k)

func rebind(action: String, keycode: int) -> void:
	key_binds[action] = keycode
	_apply_bind(action, keycode)
	save_settings()

func current_key_name(action: String) -> String:
	if key_binds.has(action):
		return OS.get_keycode_string(key_binds[action])
	# Défaut : première touche déclarée dans l'InputMap.
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.keycode)
	return "?"

# --- Remap MANETTE (boutons) ---
func _apply_joy_bind(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	# Retire uniquement les événements BOUTON de manette (garde clavier/souris/axes).
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			InputMap.action_erase_event(action, ev)
	var b := InputEventJoypadButton.new()
	b.button_index = button
	InputMap.action_add_event(action, b)

func rebind_joy(action: String, button: int) -> void:
	joy_binds[action] = button
	_apply_joy_bind(action, button)
	save_settings()

## Nom lisible d'un bouton de manette (index JOY_BUTTON_*).
const JOY_BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
}
func joy_button_name(button: int) -> String:
	return JOY_BUTTON_NAMES.get(button, "B%d" % button)

## Icône (fichier) d'un bouton de manette → affichage graphique au lieu du texte.
const JOY_BUTTON_ICON := {
	JOY_BUTTON_A: "btn_a", JOY_BUTTON_B: "btn_b", JOY_BUTTON_X: "btn_x", JOY_BUTTON_Y: "btn_y",
	JOY_BUTTON_LEFT_SHOULDER: "btn_lb", JOY_BUTTON_RIGHT_SHOULDER: "btn_rb",
	JOY_BUTTON_LEFT_STICK: "btn_l3", JOY_BUTTON_RIGHT_STICK: "btn_r3",
	JOY_BUTTON_BACK: "btn_back", JOY_BUTTON_START: "btn_start", JOY_BUTTON_GUIDE: "btn_guide",
	JOY_BUTTON_DPAD_UP: "dpad_up", JOY_BUTTON_DPAD_DOWN: "dpad_down",
	JOY_BUTTON_DPAD_LEFT: "dpad_left", JOY_BUTTON_DPAD_RIGHT: "dpad_right",
}
## Choix MANUEL du jeu d'icônes : "auto" (suit la manette détectée) ou xbox/ps/nintendo.
var gamepad_icon_override := "auto"

## Famille d'icônes EFFECTIVE : override manuel si défini, sinon la manette détectée.
## Replis : "" / "generic" -> "xbox" (jeu par défaut, dossier racine).
func active_icon_family() -> String:
	var f := gamepad_icon_override
	if f == "auto":
		f = gamepad_family()
	if f == "" or f == "generic":
		f = "xbox"
	return f

## Sous-dossier d'icônes d'une famille ("" = racine = jeu Xbox/générique).
func _icon_dir(fam: String) -> String:
	match fam:
		"ps": return "ps/"
		"nintendo": return "nintendo/"
		_: return ""

func joy_button_icon(button: int) -> Texture2D:
	var n: String = JOY_BUTTON_ICON.get(button, "")
	if n == "":
		return null
	var fam := active_icon_family()
	var p := "res://assets/ui/gamepad/%s%s.png" % [_icon_dir(fam), n]
	if not ResourceLoader.exists(p):
		p = "res://assets/ui/gamepad/%s.png" % n   # repli jeu racine (Xbox)
	return load(p) if ResourceLoader.exists(p) else null

## Étiquettes TEXTE des boutons par famille (prompts HUD/tuto). Nintendo : A/B/X/Y
## échangés par rapport à la position physique ; PlayStation : symboles géométriques.
const JOY_LABELS_FAMILY := {
	"xbox": {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_GUIDE: "Guide",
	},
	"ps": {
		JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_BACK: "Share", JOY_BUTTON_START: "Options", JOY_BUTTON_GUIDE: "PS",
	},
	"nintendo": {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		JOY_BUTTON_BACK: "-", JOY_BUTTON_START: "+", JOY_BUTTON_GUIDE: "Home",
	},
}
## Libellé texte d'un bouton adapté à la famille active (repli sur les noms Xbox).
func joy_button_label(button: int) -> String:
	var m: Dictionary = JOY_LABELS_FAMILY.get(active_icon_family(), {})
	return m.get(button, joy_button_name(button))

## Index du bouton de manette associé à une action (bind courant ou défaut), -1 si aucun.
func current_joy_button(action: String) -> int:
	if joy_binds.has(action):
		return int(joy_binds[action])
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return ev.button_index
	return -1

func current_joy_name(action: String) -> String:
	if joy_binds.has(action):
		return joy_button_label(joy_binds[action])   # libellé adapté à la famille active
	# Défaut : premier bouton de manette déclaré dans l'InputMap.
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return joy_button_label(ev.button_index)
	return "—"

## Détection de CONFLIT : renvoie l'action qui utilise déjà cette touche (hors `action`), ou "".
func key_conflict(action: String, keycode: int) -> String:
	for other in InputMap.get_actions():
		if other == action or String(other).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(other):
			if ev is InputEventKey and ev.keycode == keycode:
				return other
	return ""

## Restaure TOUTES les commandes par défaut (clavier + manette + souris + zone morte).
func reset_controls() -> void:
	key_binds.clear()
	joy_binds.clear()
	for a in InputMap.get_actions():
		if String(a).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(a):
			InputMap.action_erase_event(a, ev)
	_setup_input_map()                 # réinjecte les événements par défaut
	stick_deadzone = 0.2
	apply_deadzone()
	save_settings()

## Zone morte des sticks (manette) : appliquée aux actions de déplacement.
var stick_deadzone: float = 0.2
func apply_deadzone() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, clampf(stick_deadzone, 0.05, 0.6))

## Manette connectée : nom lisible, ou "" si aucune.
func connected_gamepad_name() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	return Input.get_joy_name(pads[0])

# Périphérique actif : bascule au dernier type d'entrée utilisé (pour afficher la bonne
# touche dans les prompts). Mis à jour par _input (l'autoload reçoit tous les événements).
var using_gamepad := false

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		using_gamepad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		using_gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		using_gamepad = false

# ------------------------------------------------------------------ mobile : listes au doigt
## GLISSER AU DOIGT dans toute liste défilante (forge, inventaire, réglages, menus longs), y compris
## en partant d'un BOUTON : au-delà d'un petit seuil, le geste devient un défilement et le bouton
## touché ne se déclenche PAS au lâcher (un tap simple, lui, reste un appui normal).
## Travaille sur les événements souris (le toucher est émulé en souris par le moteur) avant l'UI.
const TOUCH_DRAG_MM := 2.5
## Reçoit les entrées MÊME EN PAUSE (inventaire, forge, réglages de pause) — l'autoload, lui, est figé.
class _TouchScroller extends Node:
	var gd: Node
	func _input(event: InputEvent) -> void:
		gd._touch_scroll(event)
var _drag_sc: ScrollContainer = null
var _drag_from := Vector2.ZERO
var _drag_scroll0 := 0
var _drag_on := false
var _drag_btn: BaseButton = null

func _touch_scroll(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_on = false
			_drag_from = event.position
			_drag_sc = _scroll_at(event.position)
			if _drag_sc:
				_drag_scroll0 = _drag_sc.scroll_vertical
		else:
			if _drag_on:
				var b := _drag_btn
				if b != null and is_instance_valid(b):
					(func(): if is_instance_valid(b): b.disabled = false).call_deferred()
			_drag_sc = null
			_drag_btn = null
			_drag_on = false
	elif event is InputEventMouseMotion and _drag_sc != null:
		if not is_instance_valid(_drag_sc) or not _drag_sc.is_visible_in_tree() \
				or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_drag_sc = null
			return
		var dy: float = event.position.y - _drag_from.y
		var k := _drag_sc.get_global_transform_with_canvas().get_scale().y
		if not _drag_on:
			if absf(dy) < TOUCH_DRAG_MM * touch_target_px() / 7.6:   # ≈ 2,5 mm physiques
				return
			_drag_on = true
			# Le bouton sous le doigt est neutralisé le temps du geste : pas d'appui au lâcher.
			_drag_btn = _button_at(_drag_sc, _drag_from)
			if _drag_btn != null and not _drag_btn.disabled:
				_drag_btn.disabled = true
			else:
				_drag_btn = null
			_drag_from = event.position
			_drag_scroll0 = _drag_sc.scroll_vertical
			dy = 0.0
		_drag_sc.scroll_vertical = int(_drag_scroll0 - dy / maxf(k, 0.01))
		get_viewport().set_input_as_handled()

## Liste défilante (réellement défilable) sous le point écran `p`, la plus haute à l'affichage.
func _scroll_at(p: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	var best_layer := -999999
	for sc in get_tree().root.find_children("*", "ScrollContainer", true, false):
		if not sc.is_visible_in_tree() or sc.get_v_scroll_bar().max_value <= sc.size.y + 1.0:
			continue
		var r: Rect2 = sc.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, sc.size)
		if not r.has_point(p):
			continue
		var cl = sc.get_canvas_layer_node()
		var lay: int = cl.layer if cl else 0
		if lay >= best_layer:
			best_layer = lay
			best = sc
	return best

func _button_at(sc: ScrollContainer, p: Vector2) -> BaseButton:
	for b in sc.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and (b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)).has_point(p):
			return b
	return null

## Étiquette de touche pour un prompt, adaptée au périphérique actif (ex. « E » ou « X »).
func prompt_key(action: String) -> String:
	if touch_controls_enabled() and not using_gamepad:
		# Mobile : on désigne le BOUTON À L'ÉCRAN (pas une touche de clavier inexistante).
		return L("touch_btn_" + action) if STRINGS.has("touch_btn_" + action) else L("touch_btn_generic")
	return current_joy_name(action) if using_gamepad else current_key_name(action)

# ------------------------------------------------------------------ localisation FR/EN
const STRINGS := {
	"play": {"fr": "Jouer", "en": "Play"},
	"new_game": {"fr": "Nouvelle partie", "en": "New game"},
	"aim_marker": {"fr": "Repère de visée", "en": "Aim marker"},
	"shield_block": {"fr": "BLOQUÉ", "en": "BLOCKED"},
	"attack_lbl": {"fr": "Attaquer", "en": "Attack"},
	"shoot_lbl": {"fr": "Tirer", "en": "Shoot"},
	"block_lbl": {"fr": "Bouclier (maintenir)", "en": "Shield (hold)"},
	"bomb_lbl": {"fr": "Bombe", "en": "Bomb"},
	"inv_lbl": {"fr": "Inventaire", "en": "Inventory"},
	"touch_btn_block": {"fr": "Bouclier", "en": "Shield"},
	"shield_break": {"fr": "GARDE BRISÉE", "en": "GUARD BROKEN"},
	"shield_perfect": {"fr": "PARADE !", "en": "PARRY!"},
	"chest_shield": {"fr": "Bouclier trouvé : ", "en": "Shield found: "},
	"shop_shield": {"fr": "Bouclier : ", "en": "Shield: "},
	"upgrade_cap_hint": {"fr": "Termine une boucle de plus (NG+) pour monter jusqu'à %d", "en": "Complete one more loop (NG+) to reach %d"},
	"ver_title": {"fr": "Versions différentes", "en": "Version mismatch"},
	"ver_both": {"fr": "Hôte : %s   ·   Vous : %s", "en": "Host: %s   ·   You: %s"},
	"ver_old": {"fr": "version plus ancienne", "en": "older version"},
	"ver_help": {"fr": "Installez la même version du jeu sur tous les appareils, puis réessayez.", "en": "Install the same version of the game on every device, then try again."},
	"ver_refused": {"fr": "Joueur refusé : version %s, ici %s", "en": "Player refused: version %s, yours is %s"},
	"ver_refused_old": {"fr": "Joueur refusé : version du jeu trop ancienne", "en": "Player refused: their game is too old"},
	"net_failed": {"fr": "Connexion impossible", "en": "Connection failed"},
	"cat_progress": {"fr": "Progression", "en": "Progress"},
	"cat_options": {"fr": "Options", "en": "Options"},
	"settings": {"fr": "Réglages", "en": "Settings"},
	"quit": {"fr": "Quitter", "en": "Quit"},
	"quit_confirm": {"fr": "Quitter le jeu ?", "en": "Quit the game?"},
	"difficulty": {"fr": "Difficulté", "en": "Difficulty"},
	"easy": {"fr": "Facile", "en": "Easy"},
	"normal": {"fr": "Normal", "en": "Normal"},
	"hard": {"fr": "Difficile", "en": "Hard"},
	"back": {"fr": "Retour", "en": "Back"},
	"yes": {"fr": "Oui", "en": "Yes"},
	"confirm_leave": {"fr": "Quitter la partie ?\nLa progression de cette run sera perdue.", "en": "Leave the run?\nThis run's progress will be lost."},
	"opt_touch": {"fr": "Commandes tactiles", "en": "Touch controls"},
	"touch_auto": {"fr": "Auto (mobile)", "en": "Auto (mobile)"},
	"touch_on": {"fr": "Activées", "en": "On"},
	"touch_off": {"fr": "Désactivées", "en": "Off"},
	"opt_touch_left": {"fr": "Mode gaucher (joystick à droite)", "en": "Left-handed (stick on the right)"},
	"touch_layout": {"fr": "Disposition des commandes tactiles", "en": "Touch controls layout"},
	"touch_edit_hint": {"fr": "Touche une commande pour la choisir, glisse-la pour la déplacer.", "en": "Tap a control to select it, drag it to move it."},
	"touch_smaller": {"fr": "Plus petit", "en": "Smaller"},
	"touch_bigger": {"fr": "Plus grand", "en": "Bigger"},
	"touch_editor_title": {"fr": "Commandes tactiles", "en": "Touch controls"},
	"touch_all": {"fr": "Toutes les commandes", "en": "All controls"},
	"touch_reset_one": {"fr": "Réinitialiser celle-ci", "en": "Reset this one"},
	"touch_cancel": {"fr": "Annuler", "en": "Cancel"},
	"touch_clash": {"fr": "Des commandes se chevauchent (en rouge).", "en": "Some controls overlap (in red)."},
	"tc_stick": {"fr": "Déplacement", "en": "Movement"},
	"tc_attack": {"fr": "Attaque", "en": "Attack"},
	"tc_shoot": {"fr": "Tir", "en": "Shoot"},
	"tc_dash": {"fr": "Esquive", "en": "Dash"},
	"tc_item": {"fr": "Compétence (objet)", "en": "Skill (item)"},
	"tc_bomb": {"fr": "Bombe", "en": "Bomb"},
	"tc_weapon": {"fr": "Changer d'arme", "en": "Switch weapon"},
	"tc_block": {"fr": "Bouclier", "en": "Shield"},
	"tc_interact": {"fr": "Interaction", "en": "Interact"},
	"tc_pause": {"fr": "Pause", "en": "Pause"},
	"tc_inv": {"fr": "Inventaire", "en": "Inventory"},
	"tc_minimap": {"fr": "Mini-carte", "en": "Minimap"},
	"touch_fainter": {"fr": "Plus discret", "en": "Fainter"},
	"touch_stronger": {"fr": "Plus visible", "en": "Stronger"},
	"touch_reset": {"fr": "Tout réinitialiser", "en": "Reset all"},
	"touch_done": {"fr": "Enregistrer", "en": "Save"},
	"touch_btn_interact": {"fr": "Action", "en": "Action"},
	"touch_btn_dash": {"fr": "Esquive", "en": "Dash"},
	"touch_btn_active_item": {"fr": "Objet", "en": "Item"},
	"touch_btn_generic": {"fr": "bouton", "en": "button"},
	"transfer_title": {"fr": "Transférer ma progression", "en": "Transfer my progress"},
	"transfer_help": {"fr": "Copie ton code ici, colle-le sur l'autre appareil (PC ou mobile).\nOr, forge, succès et stats sont transférés ; les réglages restent propres à chaque appareil.", "en": "Copy your code here, paste it on the other device (PC or mobile).\nGold, forge, achievements and stats are transferred; settings stay per device."},
	"transfer_copy": {"fr": "Copier mon code", "en": "Copy my code"},
	"transfer_paste": {"fr": "Coller un code", "en": "Paste a code"},
	"transfer_copied": {"fr": "Code copié dans le presse-papiers", "en": "Code copied to clipboard"},
	"transfer_confirm": {"fr": "Remplacer ta progression par celle du code ?\n(L'actuelle est gardée en secours : meta.cfg.bak)", "en": "Replace your progress with the code's?\n(The current one is kept as backup: meta.cfg.bak)"},
	"transfer_ok": {"fr": "Progression importée", "en": "Progress imported"},
	"transfer_err_format": {"fr": "Ce n'est pas un code de progression valide", "en": "This is not a valid progress code"},
	"transfer_err_damaged": {"fr": "Code incomplet ou abîmé : recopie-le en entier", "en": "Code incomplete or damaged: copy it again in full"},
	"transfer_err_locked": {"fr": "Import impossible pendant une partie de test", "en": "Import unavailable during a test run"},
	"transfer_err_write": {"fr": "Écriture impossible (stockage plein ?)", "en": "Could not write (storage full?)"},
	"opt_next_quality": {"fr": "Graphismes NEXT (3D)", "en": "NEXT graphics (3D)"},
	"opt_og_profile": {"fr": "Graphismes OG (2D)", "en": "OG graphics (2D)"},
	"gfx_low": {"fr": "Faible", "en": "Low"},
	"gfx_mid": {"fr": "Moyen", "en": "Medium"},
	"gfx_high": {"fr": "Élevé", "en": "High"},
	"gfx_ultra": {"fr": "Ultra", "en": "Ultra"},
	"gfx_custom": {"fr": "Personnalisé", "en": "Custom"},
	"gfx_on": {"fr": "oui", "en": "on"},
	"gfx_off": {"fr": "non", "en": "off"},
	"gfx_sh0": {"fr": "aucune", "en": "none"},
	"gfx_sh1": {"fr": "douces", "en": "soft"},
	"gfx_sh2": {"fr": "très douces", "en": "very soft"},
	"gfx_d_og": {"fr": "Particules %d %% · Torche %s · Ombres %s · Bloom et brume %s · Tirs lumineux %d", "en": "Particles %d%% · Torch %s · Shadows %s · Bloom and fog %s · Glowing shots %d"},
	"gfx_d_next": {"fr": "Rendu %d %% · Anticrénelage ×%d · Ombres %d px · Halo %s · Occlusion %s · Brume volumétrique %s · Particules %d %% · Vue %d m", "en": "Render %d%% · Antialiasing ×%d · Shadows %d px · Glow %s · Occlusion %s · Volumetric fog %s · Particles %d%% · View %d m"},
	"gfx_perf": {"fr": "%d i/s · %.1f ms · %d appels de dessin · %d Mo vidéo", "en": "%d FPS · %.1f ms · %d draw calls · %d MB video"},
	"gfx_auto": {"fr": "Choisir les profils conseillés", "en": "Use recommended profiles"},
	"gfx_auto_done": {"fr": "Conseillé sur cet appareil : OG %s, NEXT %s", "en": "Recommended on this device: OG %s, NEXT %s"},
	"gfx_next_hard": {"fr": "Cet appareil risque de mal faire tourner NEXT 3D : le rendu OG 2D est conseillé.", "en": "This device may struggle with NEXT 3D: the OG 2D renderer is recommended."},
	"gfx_advice_lower": {"fr": "Le jeu ralentit : essaie le profil graphique « %s » (Réglages > Vidéo)", "en": "The game is slowing down: try the \"%s\" graphics profile (Settings > Video)"},
	"gfx_advice_og": {"fr": "NEXT 3D est trop lourd ici : le rendu OG 2D est conseillé (Réglages > Vidéo)", "en": "NEXT 3D is too heavy here: the OG 2D renderer is recommended (Settings > Video)"},
	"opt_torch_shadows": {"fr": "Ombres de la torche", "en": "Torch shadows"},
	"opt_render_mode": {"fr": "Rendu", "en": "Rendering"},
	"render_og": {"fr": "OG — 2D d'origine", "en": "OG — original 2D"},
	"render_next": {"fr": "NEXT — 3D", "en": "NEXT — 3D"},
	"confirm_restart": {"fr": "Recommencer depuis le monde 1 ?\nLe stuff et la progression de cette run seront perdus.", "en": "Restart from world 1?\nThis run's gear and progress will be lost."},
	"pause_hint": {"fr": "%s : Reprendre", "en": "%s: Resume"},
	"music": {"fr": "Musique", "en": "Music"},
	"sfx": {"fr": "Effets (SFX)", "en": "Effects (SFX)"},
	"fullscreen": {"fr": "Plein écran", "en": "Fullscreen"},
	"language": {"fr": "Langue", "en": "Language"},
	"controls": {"fr": "Contrôles", "en": "Controls"},
	"press_key": {"fr": "Appuyez sur une touche…", "en": "Press a key…"},
	"resume": {"fr": "Reprendre", "en": "Resume"},
	"main_menu": {"fr": "Menu principal", "en": "Main menu"},
	"pause": {"fr": "PAUSE", "en": "PAUSE"},
	"you_died": {"fr": "VOUS ÊTES MORT", "en": "YOU DIED"},
	"loop_pick": {"fr": "Choisir la boucle", "en": "Choose the loop"},
	"loop_first": {"fr": "Première boucle", "en": "First loop"},
	"loop_best": {"fr": "Progression maximale : %s", "en": "Furthest progress: %s"},
	"loop_foes": {"fr": "Ennemis au départ : PV ×%.1f, dégâts ×%.1f", "en": "Foes at the start: HP ×%.1f, damage ×%.1f"},
	"loop_mods": {"fr": "Modificateurs", "en": "Modifiers"},
	"loop_none": {"fr": "aucun", "en": "none"},
	"loop_bonus": {"fr": "Bonus : %d reliques de départ, +%d éclat(s) par boss, équipement rare de boss", "en": "Bonus: %d starting relics, +%d shard(s) per boss, rare boss gear"},
	"loop_curse": {"fr": "Cycle de la malédiction : le héros est corrompu", "en": "Curse cycle: the hero is corrupted"},
	"loop_bonus_toast": {"fr": "%s : %d reliques de départ", "en": "%s: %d starting relics"},
	"loop_locked": {"fr": "verrouillée, terminez la boucle précédente", "en": "locked, finish the previous loop"},
	"loop_start": {"fr": "Commencer ici", "en": "Start here"},
	"loop_lbl": {"fr": "Boucle", "en": "Loop"},
	"resume_daily": {"fr": "Reprendre le défi du jour : %s", "en": "Resume daily run: %s"},
	"resume_solo": {"fr": "Reprendre (solo) : %s", "en": "Resume (solo): %s"},
	"run_broken": {"fr": "Sauvegarde de partie illisible : mise de côté", "en": "Unreadable run save: set aside"},
	"coop_continue": {"fr": "Reprendre la descente : %s", "en": "Continue the descent: %s"},
	"host_left_help1": {"fr": "La session est fermée. Le monde atteint et votre équipement restent enregistrés.", "en": "The session is closed. The world reached and your gear are still saved."},
	"host_left_help2": {"fr": "L'hôte peut rouvrir un salon et choisir « Reprendre la descente ».", "en": "The host can reopen a lobby and pick \"Continue the descent\"."},
	"return_camp": {"fr": "Retour au campement", "en": "Back to camp"},
	"world_cleared": {"fr": "MONDE VAINCU !", "en": "WORLD CLEARED!"},
	"continue_next": {"fr": "Continuer (monde suivant)", "en": "Continue (next world)"},
	"continue_run": {"fr": "Reprendre la partie", "en": "Continue run"},
	"forge": {"fr": "FORGERON", "en": "BLACKSMITH"},
	"merchant": {"fr": "MARCHAND", "en": "MERCHANT"},
	"close": {"fr": "Fermer", "en": "Close"},
	"not_enough": {"fr": "Pas assez d'or.", "en": "Not enough gold."},
	"bought": {"fr": "Acheté : ", "en": "Bought: "},
	"gold": {"fr": "Or", "en": "Gold"},
	"level": {"fr": "niv.", "en": "lv."},
	# --- Forgeron étendu ---
	"shards": {"fr": "Éclats", "en": "Shards"},
	"wpn_basic": {"fr": "Arme de base", "en": "Basic weapon"},
	"rune_none": {"fr": "Aucune rune", "en": "No rune"},
	"forge_cat_weapons": {"fr": "Armes", "en": "Weapons"},
	"forge_cat_reforge": {"fr": "Reforge", "en": "Reforge"},
	"forge_cat_upgrades": {"fr": "Stats", "en": "Stats"},
	"forge_cat_recipes": {"fr": "Recettes", "en": "Recipes"},
	"forge_cat_unlocks": {"fr": "Déblocages", "en": "Unlocks"},
	"forge_cat_forge": {"fr": "Forge", "en": "Forge"},
	"forge_desc_weapons": {"fr": "Maîtrise permanente par arme : dégâts, cadence, critique.", "en": "Permanent per-weapon mastery: damage, speed, crit."},
	"forge_desc_reforge": {"fr": "Grave une rune de spécialisation sur une arme (relançable).", "en": "Etch a specialization rune onto a weapon (re-rollable)."},
	"forge_desc_upgrades": {"fr": "Bonus de stats permanents : vie, dégâts, armure, vitesse.", "en": "Permanent stat bonuses: health, damage, armor, speed."},
	"forge_desc_recipes": {"fr": "Fabrique des effets permanents avec tes éclats.", "en": "Craft permanent effects with your shards."},
	"forge_desc_unlocks": {"fr": "Perks permanents à prérequis (bombes, dash, familier…).", "en": "Permanent perks with prerequisites (bombs, dash, familiar…)."},
	"forge_desc_forge": {"fr": "Améliore l'atelier : débloque reforge, recettes, paliers de maîtrise.", "en": "Upgrade the workshop: unlock reforge, recipes, mastery tiers."},
	"forge_buy": {"fr": "Améliorer", "en": "Upgrade"},
	"forge_reforge": {"fr": "Reforger", "en": "Reforge"},
	"forge_craft": {"fr": "Fabriquer", "en": "Craft"},
	"forge_maxed": {"fr": "Niveau max", "en": "Max level"},
	"forge_locked_tier": {"fr": "Requiert : %s", "en": "Requires: %s"},
	"forge_need_boss": {"fr": "Bats %d boss d'abord", "en": "Beat %d bosses first"},
	"forge_cur": {"fr": "Actuel", "en": "Current"},
	"forge_next": {"fr": "Après", "en": "After"},
	"forge_rune_cur": {"fr": "Rune : %s", "en": "Rune: %s"},
	"forge_tier_cur": {"fr": "Atelier : %s", "en": "Workshop: %s"},
	"forge_cost": {"fr": "%d or · %d éclats", "en": "%d gold · %d shards"},
	"forge_dmg": {"fr": "Dégâts", "en": "Damage"},
	"forge_rate": {"fr": "Cadence", "en": "Rate"},
	"forge_crit": {"fr": "Critique", "en": "Crit"},
	"forge_insufficient": {"fr": "Ressources insuffisantes", "en": "Insufficient resources"},
	"forge_owned": {"fr": "✔ Possédé", "en": "✔ Owned"},
	"run_shards": {"fr": "+%d éclats de forge", "en": "+%d forge shards"},
	"forge_nav_hint": {"fr": "↑↓ naviguer · ←→ / LB-RB (Q-E) changer de catégorie · Entrée/A valider · Échap/B fermer",
		"en": "↑↓ navigate · ←→ / LB-RB (Q-E) switch category · Enter/A confirm · Esc/B close"},
	"hub_hint": {
		"fr": "CAMPEMENT — statue (%s) = classe · forgeron (%s) = améliorations · porte (%s) = donjon",
		"en": "CAMP — statue (%s) = class · blacksmith (%s) = upgrades · door (%s) = dungeon",
	},
	"class_chosen": {"fr": "Classe choisie : ", "en": "Class: "},
	"multiplayer": {"fr": "Multijoueur", "en": "Multiplayer"},
	"coop_soon": {
		"fr": "Le mode multijoueur arrive dans une prochaine mise à jour.\nRestez à l'affût !",
		"en": "Multiplayer is coming in a future update.\nStay tuned!",
	},
	"host": {"fr": "Héberger (LAN)", "en": "Host (LAN)"},
	"join": {"fr": "Rejoindre (IP)", "en": "Join (IP)"},
	"lobby": {"fr": "Salon", "en": "Lobby"},
	"ready": {"fr": "Prêt", "en": "Ready"},
	"not_ready": {"fr": "Pas prêt", "en": "Not ready"},
	"start": {"fr": "Démarrer", "en": "Start"},
	"connect_btn": {"fr": "Se connecter", "en": "Connect"},
	"conn_failed": {"fr": "Connexion échouée", "en": "Connection failed"},
	"leave_lobby": {"fr": "Quitter le salon", "en": "Leave lobby"},
	"waiting_ready": {"fr": "En attente que tous soient prêts…", "en": "Waiting for everyone to be ready…"},
	"launching": {"fr": "Lancement…", "en": "Launching…"},
	"friendly_fire": {"fr": "Tir ami", "en": "Friendly fire"},
	"credits": {"fr": "Crédits", "en": "Credits"},
	"licenses": {"fr": "Licences", "en": "Licenses"},
	"objective": {"fr": "Objectif", "en": "Objective"},
	"obj_explore": {"fr": "Explore le donjon et trouve l'Antre de la Bête", "en": "Explore the dungeon and find the Beast's Lair"},
	"obj_find_boss": {"fr": "Rejoins la salle du Gardien (en rouge sur la carte)", "en": "Reach the Guardian's room (red on the map)"},
	"obj_fight_boss": {"fr": "Affronte le Gardien !", "en": "Face the Guardian!"},
	"obj_done": {"fr": "Monde vaincu !", "en": "World cleared!"},
	"obj_portal": {"fr": "Rejoins le portail (%s) pour descendre plus bas", "en": "Reach the portal (%s) to descend deeper"},
	"obj_return_portal": {"fr": "Le portail est ouvert : retourne dans l'Antre de la Bête pour descendre", "en": "The portal is open: return to the Beast's Lair to descend"},
	"obj_challenge": {"fr": "Approche le Gardien et appuie sur %s pour le défier", "en": "Approach the Guardian and press %s to challenge it"},
	"world_lbl": {"fr": "Monde", "en": "World"},
	"room_cleared_toast": {"fr": "Salle nettoyée !", "en": "Room cleared!"},
	"inventory_title": {"fr": "INVENTAIRE", "en": "INVENTORY"},
	"inv_class": {"fr": "Classe", "en": "Class"},
	"weapon_next": {"fr": "Changer d'arme", "en": "Switch weapon"},
	"weapon_hint": {"fr": "%s : changer d'arme", "en": "%s: switch weapon"},
	"weapon_owned": {"fr": "possédée — équiper", "en": "owned — equip"},
	"weapon_pick": {"fr": "Choisir l'arme", "en": "Choose weapon"},
	"touch_btn_weapon_next": {"fr": "Arme", "en": "Weapon"},
	"inv_weapon": {"fr": "Arme", "en": "Weapon"},
	"inv_item": {"fr": "Objet actif", "en": "Active item"},
	"inv_relics": {"fr": "Reliques", "en": "Relics"},
	"inv_none": {"fr": "aucune", "en": "none"},
	"inv_basic": {"fr": "Attaque de base", "en": "Basic attack"},
	"inv_hint": {"fr": "TAB / Échap / (Select) pour fermer", "en": "TAB / Esc / (Select) to close"},
	"inv_stats": {"fr": "Statistiques", "en": "Stats"},
	"inv_equipment": {"fr": "Équipement", "en": "Equipment"},
	"inv_consumables": {"fr": "Consommables", "en": "Consumables"},
	"inv_damage": {"fr": "Dégâts", "en": "Damage"},
	"inv_speed": {"fr": "Vitesse", "en": "Speed"},
	"inv_armor": {"fr": "Armure", "en": "Armor"},
	"inv_crit": {"fr": "Critique", "en": "Crit"},
	"inv_ready": {"fr": "prêt", "en": "ready"},
	"inv_cooldown": {"fr": "recharge", "en": "cooldown"},
	"inv_ranged": {"fr": "À distance", "en": "Ranged"},
	"inv_melee": {"fr": "Mêlée", "en": "Melee"},
	"wpn_basic_desc": {"fr": "Attaque de base de la classe (Rôdeur : volée de 3 flèches ; Mage : orbe à distance).", "en": "Class basic attack (Ranger: 3-arrow volley; Mage: ranged orb)."},
	"wpn_shotgun_desc": {"fr": "Fusil à pompe : 4 projectiles en éventail, cadence lente. Dévastateur au contact.", "en": "Shotgun: 4-projectile spread, slow rate. Devastating up close."},
	"wpn_laser_desc": {"fr": "Laser : trait très rapide et précis, cadence élevée, longue portée.", "en": "Laser: very fast, precise bolt, high fire rate, long range."},
	"wpn_boomerang_desc": {"fr": "Boomerang : ricoche sur les murs (jusqu'à 4 fois), touche plusieurs cibles.", "en": "Boomerang: ricochets off walls (up to 4×), hits several targets."},
	"wpn_piercer_desc": {"fr": "Perceur : trait rapide qui TRAVERSE les ennemis alignés.", "en": "Piercer: fast bolt that PIERCES through lined-up enemies."},
	"item_medkit_desc": {"fr": "Trousse de soin : rend 40 PV. Recharge 20 s.", "en": "Medkit: restores 40 HP. 20 s cooldown."},
	"item_shield_desc": {"fr": "Bouclier : encaisse le prochain coup (invincible ~5 s). Recharge 15 s.", "en": "Shield: absorbs the next hit (invincible ~5 s). 15 s cooldown."},
	"item_overdrive_desc": {"fr": "Overdrive : +50 % dégâts, vitesse et cadence pendant 4 s. Recharge 25 s.", "en": "Overdrive: +50% damage, speed and fire rate for 4 s. 25 s cooldown."},
	"item_blink_desc": {"fr": "Clignotement : téléportation vers la visée + bref instant d'invincibilité.", "en": "Blink: teleport toward aim + a brief moment of invincibility."},
	"obj_rooms": {"fr": "Salles nettoyées", "en": "Rooms cleared"},
	"acc_gold": {"fr": "Or accumulé", "en": "Accumulated gold"},
	"max_loop_lbl": {"fr": "Boucle max", "en": "Max loop"},
	"up": {"fr": "Haut", "en": "Up"},
	"down": {"fr": "Bas", "en": "Down"},
	"left": {"fr": "Gauche", "en": "Left"},
	"right": {"fr": "Droite", "en": "Right"},
	"dash_lbl": {"fr": "Esquive", "en": "Dash"},
	"interact_lbl": {"fr": "Interagir", "en": "Interact"},
	"item_lbl": {"fr": "Objet actif", "en": "Active item"},
	"col_keyboard": {"fr": "Clavier", "en": "Keyboard"},
	"col_gamepad": {"fr": "Manette", "en": "Gamepad"},
	"press_button": {"fr": "…bouton", "en": "…button"},
	"casino_ouch": {"fr": "AÏE !", "en": "OUCH!"},
	"casino_nothing": {"fr": "RIEN…", "en": "NOTHING…"},
	"casino_jackpot": {"fr": "JACKPOT !", "en": "JACKPOT!"},
	"casino_heal": {"fr": "SOIN !", "en": "HEAL!"},
	"opt_textsize": {"fr": "Taille du texte", "en": "Text size"},
	"opt_colorblind": {"fr": "Daltonisme", "en": "Colorblind"},
	"cb_off": {"fr": "Aucun", "en": "None"},
	"cb_prot": {"fr": "Protanopie", "en": "Protanopia"},
	"cb_deut": {"fr": "Deutéranopie", "en": "Deuteranopia"},
	"cb_trit": {"fr": "Tritanopie", "en": "Tritanopia"},
	"curse_reveal": {"fr": "TU ES LA MALÉDICTION", "en": "YOU ARE THE CURSE"},
	"curse_sub": {"fr": "Les créatures des Profondeurs te fuient, désormais…", "en": "The creatures of the Depths now flee from you…"},
	"curse_sub_mid": {"fr": "Les salles elles-mêmes se corrompent à ton passage.", "en": "The very rooms rot at your passing."},
	"curse_sub_late": {"fr": "Il ne reste qu'une voix pour oser t'affronter : la tienne.", "en": "Only one voice still dares face you: your own."},
	"curse_sub_final": {"fr": "Au bout t'attend ton reflet. L'un de vous doit cesser d'exister.", "en": "At the end your reflection waits. One of you must cease to exist."},
	"curse_feed": {"fr": "DÉVORÉ", "en": "DEVOURED"},
	"curse_end_title": {"fr": "LA BOUCLE", "en": "THE LOOP"},
	"curse_end_l1": {"fr": "Tu croyais descendre vers une fin.", "en": "You thought you were descending toward an ending."},
	"curse_end_l2": {"fr": "Il n'y en a pas. Il n'y en a jamais eu.", "en": "There is none. There never was."},
	"curse_end_l3": {"fr": "Les créatures ne fuyaient pas un héros : elles fuyaient ce que tu es devenu.", "en": "The creatures were not fleeing a hero: they were fleeing what you have become."},
	"curse_end_l4": {"fr": "Le Créateur ne t'a jamais maudit. Il t'a seulement montré ton visage.", "en": "The Creator never cursed you. He only showed you your own face."},
	"curse_end_l5": {"fr": "La malédiction ne t'attendait pas au fond. Tu la portais en descendant.", "en": "The curse was not waiting at the bottom. You carried it down with you."},
	"curse_end_l6": {"fr": "Ton reflet t'attend. L'affronter ne brise rien — mais c'est tout ce qu'il te reste.", "en": "Your reflection awaits. Facing it breaks nothing — but it is all you have left."},
	"curse_end_face": {"fr": "Affronter ton reflet", "en": "Face your reflection"},
	"curse_end_skip": {"fr": "Appuie sur une touche pour tout afficher", "en": "Press any key to show everything"},
	"curse_end_footer": {"fr": "Cycle NG+%d achevé  ·  Créatures dévorées : %d", "en": "Cycle NG+%d completed  ·  Creatures devoured: %d"},
	# --- Écran de stats de fin de run ---
	"run_summary": {"fr": "Résumé de la descente", "en": "Run summary"},
	"st_world": {"fr": "Monde atteint", "en": "World reached"},
	"st_kills": {"fr": "Ennemis vaincus", "en": "Enemies slain"},
	"st_elites": {"fr": "dont élites", "en": "incl. elites"},
	"st_rooms": {"fr": "Salles nettoyées", "en": "Rooms cleared"},
	"st_gold": {"fr": "Or amassé", "en": "Gold gathered"},
	"st_damage": {"fr": "Dégâts subis", "en": "Damage taken"},
	"st_time": {"fr": "Temps", "en": "Time"},
	"ngplus": {"fr": "NG+", "en": "NG+"},
	# --- Tutoriel / onboarding ---
	"tuto_title": {"fr": "COMMENT JOUER", "en": "HOW TO PLAY"},
	"tuto_move_touch": {"fr": "Se déplacer : pose le pouce à gauche et glisse", "en": "Move: put your thumb on the left and slide"},
	"tuto_attack_touch": {"fr": "Attaquer : touche l'épée (vise seul l'ennemi proche), glisse pour viser toi-même", "en": "Attack: tap the sword (auto-aims nearby foes), slide to aim yourself"},
	"tuto_dash_touch": {"fr": "Maintiens l'écu pour parer, les chevrons pour esquiver", "en": "Hold the shield to block, tap the chevrons to dash"},
	"tuto_interact_touch": {"fr": "Cercle : coffres et personnages. Touche la mini-carte pour l'agrandir.", "en": "Circle: chests and characters. Tap the minimap to enlarge it."},
	"tuto_move": {"fr": "Se déplacer : ZQSD / flèches / stick gauche", "en": "Move: WASD / arrows / left stick"},
	"tuto_attack": {"fr": "Viser : souris / stick droit — Attaquer : J ou clic gauche / RB — Tirer : K ou clic droit / LB — Bouclier : Maj / LT", "en": "Aim: mouse / right stick — Attack: J or left click / RB — Shoot: K or right click / LB — Shield: Shift / LT"},
	"tuto_dash": {"fr": "Esquive : Espace / A — Objet : R / Y", "en": "Dash: Space / A — Item: R / Y"},
	"tuto_interact": {"fr": "Interagir (coffres, PNJ) : E / X — Bombe : F", "en": "Interact (chests, NPCs): E / X — Bomb: F"},
	"tuto_goal": {"fr": "But : nettoie les salles, trouve le boss, descends toujours plus bas.", "en": "Goal: clear rooms, find the boss, delve ever deeper."},
	"tuto_got_it": {"fr": "C'est parti !", "en": "Let's go!"},
	"tuto_show": {"fr": "Revoir le tutoriel", "en": "Show tutorial"},
	# --- HUD ---
	"hp_short": {"fr": "PV", "en": "HP"},
	"keys_short": {"fr": "Clés", "en": "Keys"},
	"bombs_short": {"fr": "Bombes", "en": "Bombs"},
	"relics_short": {"fr": "Reliques", "en": "Relics"},
	# --- Armes / objets (noms) ---
	"wpn_shotgun": {"fr": "Fusil à pompe", "en": "Shotgun"},
	"wpn_laser": {"fr": "Laser", "en": "Laser"},
	"wpn_boomerang": {"fr": "Boomerang", "en": "Boomerang"},
	"wpn_piercer": {"fr": "Perceur", "en": "Piercer"},
	"item_medkit": {"fr": "Trousse de soin", "en": "Medkit"},
	"item_shield": {"fr": "Bouclier", "en": "Shield"},
	"item_overdrive": {"fr": "Overdrive", "en": "Overdrive"},
	"item_blink": {"fr": "Clignotement", "en": "Blink"},
	# --- Toasts coffre / relique / pacte ---
	"relic_got": {"fr": "Relique : ", "en": "Relic: "},
	"relic_new": {"fr": "NOUVELLE RELIQUE", "en": "NEW RELIC"},
	"room_dark": {"fr": "Salle obscure…", "en": "Dark room…"},
	"room_fog": {"fr": "Salle embrumée…", "en": "Foggy room…"},
	"reflet_intro_title": {"fr": "Un monde nocturne s'ouvre", "en": "A nocturnal world opens"},
	"reflet_intro_sub": {"fr": "Tu as bouclé la boucle. Au-delà, un ciel sans étoiles — et quelque chose qui porte ton visage.", "en": "You have closed the loop. Beyond lies a starless sky — and something wearing your face."},
	"reflet_enter": {"fr": "Entrer dans la nuit", "en": "Step into the night"},
	"reflet_cleared": {"fr": "Le Reflet s'efface… pour l'instant.", "en": "The Reflection fades… for now."},
	"reflet_challenge": {"fr": "Affronter ton reflet (E)", "en": "Face your reflection (E)"},
	"devil_done": {"fr": "Pacte obscur : -20 PV max, +2 reliques !", "en": "Dark pact: -20 max HP, +2 relics!"},
	"chest_relic": {"fr": "Coffre : relique — ", "en": "Chest: relic — "},
	"chest_weapon": {"fr": "Coffre : nouvelle arme ! ", "en": "Chest: new weapon! "},
	"chest_item": {"fr": "Coffre : objet actif ! (R pour l'utiliser)", "en": "Chest: active item! (R to use)"},
	"chest_gold_heal": {"fr": "Coffre : de l'or et un peu de soin.", "en": "Chest: gold and a little healing."},
	# --- Boutique ---
	"shop_full_heal": {"fr": "Soin complet", "en": "Full heal"},
	"shop_maxhp": {"fr": "+30 PV max", "en": "+30 max HP"},
	"menu_tagline": {"fr": "Brise la malédiction. Encore. Et encore.", "en": "Break the curse. Again. And again."},
	"tab_interface": {"fr": "Interface", "en": "Interface"},
	"opt_master": {"fr": "Volume général", "en": "Master volume"},
	"opt_ambience": {"fr": "Ambiance", "en": "Ambience"},
	"opt_ui_scale": {"fr": "Taille de l'interface", "en": "UI scale"},
	"opt_damage_numbers": {"fr": "Nombres de dégâts", "en": "Damage numbers"},
	"opt_minimap": {"fr": "Mini-carte", "en": "Minimap"},
	"opt_deadzone": {"fr": "Zone morte (sticks)", "en": "Stick deadzone"},
	"opt_icon_family": {"fr": "Icônes de manette", "en": "Gamepad icons"},
	"icon_auto": {"fr": "Auto (détectée)", "en": "Auto (detected)"},
	"opt_ui_volume": {"fr": "Volume interface", "en": "UI volume"},
	"opt_shake_intensity": {"fr": "Intensité des secousses", "en": "Shake intensity"},
	"opt_rumble_intensity": {"fr": "Intensité de la vibration", "en": "Rumble intensity"},
	"opt_show_fps": {"fr": "Compteur de FPS", "en": "FPS counter"},
	"opt_brightness": {"fr": "Luminosité", "en": "Brightness"},
	"lab_title": {"fr": "LE LABORATOIRE", "en": "THE LABORATORY"},
	"lab_btn": {"fr": "Laboratoire (secret)", "en": "Laboratory (secret)"},
	"lab_warn": {"fr": "Réglages expérimentaux — effets visuels/sonores inhabituels. N'affecte ni les sauvegardes, ni les commandes, ni le multijoueur.", "en": "Experimental settings — unusual visual/audio effects. Does not affect saves, controls or multiplayer."},
	"lab_warn_photo": {"fr": "effet visuel intense (photosensibilité)", "en": "intense visual effect (photosensitivity)"},
	"lab_warn_audio": {"fr": "effet sonore inhabituel", "en": "unusual audio effect"},
	"lab_reset": {"fr": "Tout réinitialiser", "en": "Reset all"},
	"lab_unlocked": {"fr": "Laboratoire débloqué !", "en": "Laboratory unlocked!"},
	"daily_briefing": {"fr": "RUN QUOTIDIENNE", "en": "DAILY RUN"},
	"daily_class_forced": {"fr": "Classe imposée", "en": "Forced class"},
	"daily_mods_lbl": {"fr": "Modificateurs", "en": "Modifiers"},
	"daily_objective_lbl": {"fr": "Objectif", "en": "Objective"},
	"daily_difficulty_lbl": {"fr": "Difficulté", "en": "Difficulty"},
	"daily_next_rotation": {"fr": "Prochain défi dans %dh %02dm", "en": "Next challenge in %dh %02dm"},
	"daily_start": {"fr": "Lancer le défi", "en": "Start the challenge"},
	"daily_best_today": {"fr": "Ton meilleur score du jour : %d", "en": "Your best score today: %d"},
	"daily_none": {"fr": "Aucun défi disponible (catalogue manquant).", "en": "No challenge available (missing catalog)."},
	"daily_obj_done": {"fr": "Objectif du jour accompli !  +%d or", "en": "Daily objective complete!  +%d gold"},
	"daily_obj_hud": {"fr": "Défi : %s  (%d/%d)", "en": "Challenge: %s  (%d/%d)"},
	"daily_obj_hud_done": {"fr": "Défi accompli : %s ✓", "en": "Challenge complete: %s ✓"},
	"rp_menu": {"fr": "Dans le menu principal", "en": "In the main menu"},
	"rp_lobby": {"fr": "Dans un salon", "en": "In a lobby"},
	"rp_lobby_sub": {"fr": "Prépare une partie", "en": "Preparing a game"},
	"rp_solo": {"fr": "En jeu — solo", "en": "In game — solo"},
	"rp_coop": {"fr": "En coopération", "en": "In co-op"},
	"rp_daily": {"fr": "Run quotidienne", "en": "Daily run"},
	"rp_players": {"fr": "joueur(s)", "en": "player(s)"},
	"host_tag": {"fr": "HÔTE", "en": "HOST"},
	"codex": {"fr": "Codex", "en": "Codex"},
	"lore_found": {"fr": "Fragment de lore : %s", "en": "Lore fragment: %s"},
	"lore_locked": {"fr": "Fragment non découvert", "en": "Undiscovered fragment"},
	"codex_progress": {"fr": "Fragments : %d / %d", "en": "Fragments: %d / %d"},
	"pad_connected": {"fr": "Manette : %s", "en": "Gamepad: %s"},
	"pad_none": {"fr": "Aucune manette connectée — clavier & souris", "en": "No gamepad connected — keyboard & mouse"},
	"mouse_binds": {"fr": "La souris oriente les coups, les tirs et le bouclier. Clic gauche : attaquer. Clic droit : tirer, ou se protéger sans arme à distance.", "en": "The mouse aims blows, shots and the shield. Left click: attack. Right click: shoot, or block without a ranged weapon."},
	"reset_controls": {"fr": "Restaurer les défauts", "en": "Restore defaults"},
	"shop_weapon": {"fr": "Arme : ", "en": "Weapon: "},
	"shop_item": {"fr": "Objet : ", "en": "Item: "},
	"shop_bombs": {"fr": "+3 Bombes (F pour poser)", "en": "+3 Bombs (F to place)"},
	# --- Coop (en jeu) ---
	"coop_lever_hint": {
		"fr": "COOP — Tire le levier (E) de ta salle : il ouvre la PORTE de ton voisin. Rejoins ta zone verte.",
		"en": "CO-OP — Pull the lever (E) in your room: it opens your neighbor's DOOR. Reach your green zone.",
	},
	"coop_you": {"fr": "toi", "en": "you"},
	"coop_obj_pull_self": {"fr": "Tire tes leviers (E) : chacun ouvre la herse de sa couleur", "en": "Pull your levers (E): each one opens the gate of its colour"},
	"coop_obj_pull": {"fr": "Tire tes leviers (E) : ils ouvrent les herses de %s", "en": "Pull your levers (E): they open %s's gates"},
	"coop_obj_wait": {"fr": "Ta herse est fermée : %s doit tirer le levier de la même couleur", "en": "Your gate is shut: %s must pull the lever of the same colour"},
	"coop_obj_seal": {"fr": "Herses ouvertes : rejoins le sceau au fond de ta salle", "en": "Gates open: reach the seal at the back of your room"},
	"coop_obj_hold": {"fr": "Reste sur le sceau — équipe prête : %d/%d", "en": "Stay on the seal — team ready: %d/%d"},
	"coop_gate_opened": {"fr": "Herse ouverte par %s !", "en": "Gate opened by %s!"},
	"coop_shared_hint": {"fr": "Combattez ensemble — relevez vos alliés à terre", "en": "Fight together — revive downed allies"},
	"coop_mode": {"fr": "Mode", "en": "Mode"},
	"coop_mode_shared": {"fr": "Donjon partagé", "en": "Shared dungeon"},
	"coop_mode_puzzle": {"fr": "Énigmes (salles croisées)", "en": "Puzzles (cross rooms)"},
	"coop_room": {"fr": "Salle", "en": "Room"},
	"boss_enraged": {"fr": "ENRAGÉ !", "en": "ENRAGED!"},
	"hud_phase": {"fr": "PHASE %s", "en": "PHASE %s"},
	"hud_downed": {"fr": "À TERRE", "en": "DOWN"},
	"hud_disconnected": {"fr": "Déconnecté", "en": "Disconnected"},
	"puzzle_hint": {"fr": "Reproduis la séquence des dalles !", "en": "Repeat the tiles' sequence!"},
	"puzzle_solved": {"fr": "Relique déverrouillée !", "en": "Relic unlocked!"},
	"map_title": {"fr": "CARTE DU DONJON", "en": "DUNGEON MAP"},
	"map_hint": {"fr": "M / Échap pour fermer", "en": "M / Esc to close"},
	"map_seen": {"fr": "%d / %d salles", "en": "%d / %d rooms"},
	"map_legend": {"fr": "Actuelle · Boss · Boutique · Trésor · Pacte · Maudite", "en": "Current · Boss · Shop · Treasure · Deal · Cursed"},
	"coop_victory": {"fr": "VICTOIRE COOPÉRATIVE !", "en": "CO-OP VICTORY!"},
	"coop_team_keys": {"fr": "Clés d'équipe : ", "en": "Team keys: "},
	"boss_lair": {"fr": "Antre du Boss", "en": "Boss Lair"},
	"coop_defeat": {"fr": "DÉFAITE — toute l'équipe est à terre", "en": "DEFEAT — the whole team is down"},
	"coop_guardian_waits": {"fr": "LE GARDIEN VOUS ATTEND…", "en": "THE GUARDIAN AWAITS…"},
	# --- Noms de salles ---
	"room_camp": {"fr": "Campement de Fortune", "en": "Makeshift Camp"},
	"room_safe": {"fr": "Entrée Sécurisée", "en": "Secured Entrance"},
	"room_shop": {"fr": "Échoppe Mystérieuse", "en": "Mysterious Shop"},
	"room_treasure": {"fr": "Chambre des Reliques", "en": "Relic Chamber"},
	"room_boss": {"fr": "Antre de la Bête", "en": "Beast's Lair"},
	"room_challenge": {"fr": "Arène Sanglante", "en": "Bloody Arena"},
	"room_cursed": {"fr": "Salle Maudite", "en": "Cursed Room"},
	"room_devil": {"fr": "Pacte Obscur", "en": "Dark Pact"},
	"room_depths": {"fr": "Salle des Profondeurs", "en": "Room of the Depths"},
	"coop_loading": {"fr": "Synchronisation de l'équipe", "en": "Synchronising the party"},
	"world_load_failed": {"fr": "Le donjon n'a pas pu être généré. Relance une partie (détails dans le journal).", "en": "The dungeon could not be generated. Start a new run (details in the log)."},
	"host_left_title": {"fr": "L'hôte a quitté la partie", "en": "The host left the game"},
	# --- Réglages : onglets + options (repris de la version SFML) ---
	"tab_video": {"fr": "Vidéo", "en": "Video"},
	"tab_audio": {"fr": "Audio", "en": "Audio"},
	"tab_gameplay": {"fr": "Jeu", "en": "Gameplay"},
	"on_lbl": {"fr": "Oui", "en": "On"},
	"off_lbl": {"fr": "Non", "en": "Off"},
	"opt_display": {"fr": "Affichage", "en": "Display"},
	"opt_window_mode": {"fr": "Mode d'affichage", "en": "Window mode"},
	"win_windowed": {"fr": "Fenêtré", "en": "Windowed"},
	"win_borderless": {"fr": "Sans bordure", "en": "Borderless"},
	"win_fullscreen": {"fr": "Plein écran", "en": "Fullscreen"},
	"opt_resolution": {"fr": "Résolution", "en": "Resolution"},
	"opt_vsync": {"fr": "VSync", "en": "VSync"},
	"opt_fps": {"fr": "FPS max", "en": "Max FPS"},
	"fps_unlimited": {"fr": "Illimité", "en": "Unlimited"},
	"opt_shaders": {"fr": "Shaders (glow)", "en": "Shaders (glow)"},
	"opt_particles": {"fr": "Particules", "en": "Particles"},
	"opt_lighting": {"fr": "Éclairage", "en": "Lighting"},
	"lighting_dark": {"fr": "Sombre", "en": "Dark"},
	"lighting_full": {"fr": "Complet", "en": "Full"},
	"opt_dynlights": {"fr": "Lumières dyn.", "en": "Dyn. lights"},
	"opt_hdchars": {"fr": "Perso. animés (HD)", "en": "HD animated hero"},
	"opt_shake": {"fr": "Secousses écran", "en": "Screen shake"},
	"opt_hitstop": {"fr": "Hit-stop", "en": "Hit-stop"},
	"opt_footprints": {"fr": "Traces de pas", "en": "Footprints"},
	"opt_rumble": {"fr": "Vibration manette", "en": "Controller rumble"},
	"restart_run": {"fr": "Recommencer la run", "en": "Restart run"},
	# --- #9 : forgeron (déblocages), run quotidienne, modificateurs NG+ ---
	"unlocks_title": {"fr": "— Déblocages —", "en": "— Unlocks —"},
	"unlock_owned": {"fr": "✓ ", "en": "✓ "},
	"unlock_locked": {"fr": "🔒 Requiert : ", "en": "🔒 Requires: "},
	"daily_run": {"fr": "Run quotidienne", "en": "Daily run"},
	"leaderboard": {"fr": "Classement", "en": "Leaderboard"},
	"daily_today": {"fr": "Défi du jour", "en": "Today's challenge"},
	"daily_best": {"fr": "Meilleur score", "en": "Best score"},
	"score": {"fr": "Score", "en": "Score"},
	"new_record": {"fr": "NOUVEAU RECORD !", "en": "NEW RECORD!"},
	"no_scores": {"fr": "Aucun score enregistré.", "en": "No scores yet."},
	"lb_friends": {"fr": "Amis", "en": "Friends"},
	"lb_personal": {"fr": "Perso", "en": "Personal"},
	"lb_daily": {"fr": "Quotidien", "en": "Daily"},
	"lb_global_soon": {"fr": "Classement mondial : disponible via Steam (à venir).", "en": "Global ranking: available via Steam (coming soon)."},
	"friends_title": {"fr": "Mes amis", "en": "My friends"},
	"my_code": {"fr": "Ton code d'ami", "en": "Your friend code"},
	"my_name": {"fr": "Ton pseudo", "en": "Your name"},
	"avatar_pick": {"fr": "Photo de profil", "en": "Profile picture"},
	"avatar_0": {"fr": "L'Ombre", "en": "The Shadow"},
	"avatar_1": {"fr": "Chevalier", "en": "Knight"},
	"avatar_2": {"fr": "Assassin", "en": "Assassin"},
	"avatar_3": {"fr": "Mage", "en": "Mage"},
	"avatar_4": {"fr": "Berserker", "en": "Berserker"},
	"avatar_5": {"fr": "Rôdeur", "en": "Ranger"},
	"avatar_6": {"fr": "Paladin", "en": "Paladin"},
	"copy": {"fr": "Copier", "en": "Copy"},
	"copied": {"fr": "Copié !", "en": "Copied!"},
	"add_friend": {"fr": "Ajouter un ami", "en": "Add friend"},
	"friend_code_ph": {"fr": "Code d'ami (XXXX-XXXX)", "en": "Friend code (XXXX-XXXX)"},
	"friend_name_ph": {"fr": "Pseudo (optionnel)", "en": "Nickname (optional)"},
	"add": {"fr": "Ajouter", "en": "Add"},
	"remove": {"fr": "Retirer", "en": "Remove"},
	"no_friends": {"fr": "Aucun ami pour l'instant. Partage ton code ou joue en LAN !", "en": "No friends yet. Share your code or play on LAN!"},
	"fr_offline": {"fr": "Amis en ligne non configurés", "en": "Online friends not set up"},
	"fr_unavailable": {"fr": "Serveur indisponible — réessaie plus tard", "en": "Server unavailable — try again later"},
	"fr_connecting": {"fr": "Connexion au service…", "en": "Connecting to service…"},
	"fr_connected": {"fr": "Connecté", "en": "Connected"},
	"fr_request_sent": {"fr": "Demande envoyée ✓", "en": "Request sent ✓"},
	"fr_setup_hint": {"fr": "Pour tester en local : lance le service Go (server/friends) puis connecte-toi.", "en": "Local test: run the Go service (server/friends), then connect."},
	"fr_server_url": {"fr": "URL du serveur", "en": "Server URL"},
	"fr_connect": {"fr": "Se connecter", "en": "Connect"},
	"fr_incoming": {"fr": "Demandes reçues", "en": "Incoming requests"},
	"fr_invites": {"fr": "Invitations à rejoindre", "en": "Join invitations"},
	"fr_invite_from": {"fr": "Invitation de %s", "en": "Invitation from %s"},
	"fr_join": {"fr": "Rejoindre", "en": "Join"},
	"fr_my_friends": {"fr": "Amis", "en": "Friends"},
	"fr_accept": {"fr": "Accepter", "en": "Accept"},
	"fr_refuse": {"fr": "Refuser", "en": "Refuse"},
	"fr_invite": {"fr": "Inviter", "en": "Invite"},
	"fr_invited": {"fr": "Invité ✓", "en": "Invited ✓"},
	"fr_change_server": {"fr": "Changer de serveur", "en": "Change server"},
	"bad_code": {"fr": "Code invalide.", "en": "Invalid code."},
	"friends_hint": {"fr": "Partage ton code ; les scores des amis rencontrés en réseau local s'ajoutent automatiquement.", "en": "Share your code; friends met over LAN update automatically."},
	"lb_loop": {"fr": "Boucle", "en": "Loop"},
	"ngplus_active": {"fr": "Modificateurs NG+", "en": "NG+ modifiers"},
	"achievements": {"fr": "Succès", "en": "Achievements"},
	"ach_unlocked_toast": {"fr": "Succès débloqué", "en": "Achievement unlocked"},
	"ach_locked": {"fr": "???", "en": "???"},
}

# Génération des noms de salles "normales" : préfixe + biome, localisés.
const BIOMES_FR := ["Caves", "Glacier", "Enfer", "Abîme", "Noyau", "Néant", "Abysse"]
const BIOMES_EN := ["Caves", "Glacier", "Inferno", "Abyss", "Core", "Void", "Nether"]
const BIOMES_FR_OF := ["des Caves", "du Glacier", "de l'Enfer", "de l'Abîme", "du Noyau", "du Néant", "de l'Abysse"]      # accord du nom de salle
const PREFIXES_FR := ["Couloir", "Ruines", "Tombe", "Fosse"]
const PREFIXES_EN := ["Hall", "Ruins", "Tomb", "Pit"]
func biome_name(world_idx: int) -> String:
	var arr := BIOMES_EN if language == Language.EN else BIOMES_FR
	return arr[clampi(world_idx, 0, arr.size() - 1)]
func room_prefix(i: int) -> String:
	var arr := PREFIXES_EN if language == Language.EN else PREFIXES_FR
	return arr[clampi(i, 0, arr.size() - 1)]
## Nom complet d'une salle normale (« Couloir du Glacier », « Hall of the Glacier »).
func room_title(i: int, world_idx: int) -> String:
	if language == Language.EN:
		return room_prefix(i) + " of the " + biome_name(world_idx)
	return room_prefix(i) + " " + BIOMES_FR_OF[clampi(world_idx, 0, BIOMES_FR_OF.size() - 1)]

# Nom localisé d'une arme (index Player.Weapon : 0 basique, 1 shotgun, 2 laser, 3 boomerang).
## Construit un panneau de menu standard, DÉFILANT si le contenu dépasse l'écran
## (corrige les options coupées du forgeron/boutique/contrôles, surtout en gros texte).
## L'appelant remplit `body` (VBox) et branche `close.pressed`. `title` est un Label
## mis à jour librement. Le titre et le bouton Fermer restent fixes ; seules les
## options défilent (avec `follow_focus` pour la navigation manette/clavier).
## Retour : { layer, body, title, close, scroll }.
func build_menu_panel(parent: Node, title_text: String, est_rows: int = 8, panel_w: float = 620.0) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.set_meta("menu_screen", true)
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.09, 0.94)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.09, 0.14, 0.98)
	sb.border_color = Color(0.82, 0.66, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(fs(20))
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", fs(10))
	panel.add_child(outer)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", fs(34))
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	outer.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var vh := 720.0
	if parent.get_viewport():
		vh = parent.get_viewport().get_visible_rect().size.y
	var cap := vh - fs(160)                       # place pour titre + Fermer + marges
	var est := est_rows * fs(52)
	if _mobile_ui_on:            # téléphone : panneau large, deux colonnes, boutons à 48 dp
		var vw := get_viewport().get_visible_rect().size.x
		# Page de menu : le bouton Retour fixe (haut-gauche) suffit, celui du bas rendrait la liste plus
		# courte ; on lui garde sa colonne. Par-dessus la partie (marchand) : pleine largeur et « Fermer ».
		var page := parent.has_method("go_back")
		panel_w = minf(vw - 420.0 if page else vw * 0.92, 1240.0) / text_scale
		cap = vh - fs(34 + 60) - fs(40) - (0.0 if page else touch_target_px()) - 30.0
		est = est_rows * (touch_target_px() + fs(8))
	scroll.custom_minimum_size = Vector2(fs(panel_w), minf(est, cap))
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", fs(8))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var grid: Container = body
	if _mobile_ui_on:
		grid = GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", fs(10))
		grid.add_theme_constant_override("v_separation", fs(8))
		body.add_child(grid)
	var close := Button.new()
	close.text = L("close")
	close.custom_minimum_size = Vector2(0, fs(46))
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.add_theme_font_size_override("font_size", fs(22))
	outer.add_child(close)
	close.visible = not (_mobile_ui_on and parent.has_method("go_back"))
	parent.add_child(layer)
	panel.modulate.a = 0.0                      # apparition en fondu (UI moderne)
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return {"layer": layer, "body": body, "title": title, "close": close, "scroll": scroll, "grid": grid}

func weapon_name(idx: int) -> String:
	match idx:
		1: return L("wpn_shotgun")
		2: return L("wpn_laser")
		3: return L("wpn_boomerang")
		4: return L("wpn_piercer")
		_: return str(ARSENAL.wpn(idx).get("en" if language == Language.EN else "fr", ""))

func shield_name(id: int) -> String:
	return str(ARSENAL.SHIELDS.get(id, {}).get("en" if language == Language.EN else "fr", ""))

func shield_desc(id: int) -> String:
	var d: Dictionary = ARSENAL.SHIELDS.get(id, {})
	if d.is_empty():
		return ""
	var en := language == Language.EN
	return "%s\n%s %d %%  ·  %s %d  ·  %s" % [d["den" if en else "dfr"], "Blocks" if en else "Bloque", int(d.block * 100),
		"Guard" if en else "Endurance", int(d.guard), rarity_name(int(d.rar))]

func rarity_name(r: int) -> String:
	return ARSENAL.RARITY[clampi(r, 0, 4)]["en" if language == Language.EN else "fr"]

func rarity_color(r: int) -> Color:
	return ARSENAL.RARITY[clampi(r, 0, 4)].col

# Nom localisé d'un objet actif (index Player.ActiveItem : 1 medkit, 2 shield, 3 overdrive, 4 blink).
func item_name(idx: int) -> String:
	match idx:
		1: return L("item_medkit")
		2: return L("item_shield")
		3: return L("item_overdrive")
		4: return L("item_blink")
		_: return ""

## Description d'une arme (index Player.Weapon). Vide si inconnue.
func weapon_desc(idx: int) -> String:
	match idx:
		0: return L("wpn_basic_desc")
		1: return L("wpn_shotgun_desc")
		2: return L("wpn_laser_desc")
		3: return L("wpn_boomerang_desc")
		4: return L("wpn_piercer_desc")
		_: return str(ARSENAL.wpn(idx).get("den" if language == Language.EN else "dfr", ""))

## Description d'un objet actif (index Player.ActiveItem). Vide si aucun.
func item_desc(idx: int) -> String:
	match idx:
		1: return L("item_medkit_desc")
		2: return L("item_shield_desc")
		3: return L("item_overdrive_desc")
		4: return L("item_blink_desc")
		_: return ""

## ------------------------------------------------------------------ Inventaire (partagé)
## Construit l'écran d'inventaire pour UN joueur donné. Source UNIQUE utilisée par le solo
## (World) ET le coop (SharedWorld) → parité garantie (mêmes stats, équipement, reliques).
## `on_close` : Callable appelé par le bouton Fermer / raccourci (inventory / pause).
func build_inventory_panel(player: Node, on_close: Callable) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.add_to_group("needs_cursor")
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color(0.04, 0.04, 0.08, 0.94)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var inv = load("res://scripts/ui/InventoryPanel.gd").create(player, on_close)
	layer.add_child(inv)
	layer.set_meta("close_button", inv.first_focus())     # élément à mettre au premier plan à l'ouverture
	layer.set_meta("inventory", inv)
	return layer

func L(key: String) -> String:
	var lang := "en" if language == Language.EN else "fr"
	if STRINGS.has(key):
		return STRINGS[key][lang]
	return key

func upgrade_label(key: String) -> String:
	return UPGRADE_DEFS[key]["en" if language == Language.EN else "fr"]

# ------------------------------------------------------------------ sauvegarde de RUN
const RUN_SAVE := preload("res://scripts/RunSave.gd")
const SafeCfg := preload("res://scripts/SafeCfg.gd")   # lecture sans construction d objet (voir SafeCfg.gd)
var last_run_saved: Dictionary = {}      # dernière partie demandée à l'enregistrement (lue par les tests)
func save_run(d: Dictionary) -> void:
	last_run_saved = d
	if dev_run or sandbox:
		return   # raccourcis de test : ne remplace pas la run réelle reprenable
	if not RUN_SAVE.write(run_path(), d):
		push_warning("Partie en cours non enregistrée (écriture refusée) : la précédente est conservée")

func load_run(daily := false) -> Dictionary:
	return RUN_SAVE.read(run_path(daily))

## Vrai seulement si une partie est RÉELLEMENT reprenable (un fichier présent mais illisible ne suffit pas).
func has_run() -> bool:
	return not load_run().is_empty()

## Fichier présent mais irrécupérable : mis de côté une fois pour toutes. Renvoie vrai si c'était le cas.
func drop_broken_run() -> bool:
	if sandbox or not RUN_SAVE.exists(RUN_PATH) or has_run():
		return false
	RUN_SAVE.quarantine(RUN_PATH)
	return true

## « Monde 3/7 · NG+1 · Guerrier » : ce que « Reprendre » va rouvrir.
func run_summary(d: Dictionary) -> String:
	return "%s · %s" % [loop_world_text(int(d.get("loop", 0))), class_display(int(d.get("class", 0)))]
func loop_world_text(l: int) -> String:
	var s := "%s %d/%d" % [L("st_world"), l % WORLD_COUNT + 1, WORLD_COUNT]
	return s + (" · NG+%d" % (l / WORLD_COUNT) if l >= WORLD_COUNT else "")

## Avancement commun à toutes les étapes de reprise (bilan, présage, défi du jour).
func run_extras() -> Dictionary:
	var st := run_stats.duplicate()
	st["elapsed"] = run_elapsed_sec()
	st.erase("start_ms")
	return {"stats": st, "omen": run_omen.duplicate(), "omen_given": omen_relic_given,
		"daily": today_key() if daily_mode else ""}
func restore_run_extras(d: Dictionary) -> void:
	reset_run_stats()
	var st: Dictionary = d.get("stats", {})
	for k in ["kills", "elites", "rooms", "gold", "damage", "max_combo"]:
		if st.get(k, 0) is int or st.get(k, 0) is float:
			run_stats[k] = maxi(0, int(st.get(k, 0)))
	if st.get("elapsed", 0) is int:
		run_stats["start_ms"] = Time.get_ticks_msec() - 1000 * clampi(int(st.get("elapsed", 0)), 0, 360000)
	run_omen = {}
	for o in OMENS:                          # seul un présage CONNU est rendu
		if str(d.get("omen", {}).get("bane", "")) == o["bane"]:
			run_omen = o
	omen_relic_given = str(d.get("omen_given", true)) == "true"
	# Défi du jour : repris comme tel le jour même ; le lendemain il continue en partie ordinaire.
	daily_mode = str(d.get("daily", "")) == today_key()
	daily_mods = []
	if daily_mode:
		for m in daily_config().get("mods", []):
			daily_mods.append(String(m))

# ------------------------------------------------------------------ reprise COOP (fichier distinct)
## Une session réseau ne se « reprend » pas : l'hôte la ROUVRE. On garde donc, sur chaque poste, le
## monde atteint par le groupe et son propre équipement ; ils resservent au prochain salon.
const COOP_PATH := "user://coop.cfg"
var coop_loadout: Dictionary = {}        # équipement du joueur local pour le prochain monde coop
var coop_save: Dictionary = {}           # {loop, difficulty, mode, + équipement} ou vide
func save_coop_point(d: Dictionary) -> void:
	coop_save = d
	if not (dev_run or sandbox):
		RUN_SAVE.write(COOP_PATH, d)
func load_coop_point() -> Dictionary:
	if coop_save.is_empty() and not sandbox:
		coop_save = RUN_SAVE.read(COOP_PATH)
	return coop_save
func clear_coop_point() -> void:
	coop_save = {}
	coop_loadout = {}
	if not (dev_run or sandbox):
		RUN_SAVE.clear(COOP_PATH)

# ------------------------------------------------------------------ choix de la boucle (NG+)
## Une boucle est débloquée quand la précédente a été terminée (les sept mondes) : c'est le record
## « max_loop » du profil, jamais le choix lui-même, qui fait foi.
const START_RELICS_PER_TIER := 3         # on commence une boucle haute sans l'équipement des précédentes
const START_RELICS_MAX := 9
var start_tier := 0                      # dernière boucle choisie (enregistrée)
var coop_max_loop := 0                   # monde le plus loin atteint en coop (débloque les boucles COOP)
func unlocked_tier() -> int:
	return maxi(0, max_loop / WORLD_COUNT)
func coop_unlocked_tier() -> int:
	return maxi(unlocked_tier(), coop_max_loop / WORLD_COUNT)
func set_start_tier(t: int) -> void:
	start_tier = clampi(t, 0, unlocked_tier())
	save_meta()
func start_relics() -> int:
	return mini(ngplus_tier() * START_RELICS_PER_TIER, START_RELICS_MAX)
func register_loop_reached() -> void:
	if daily_mode or dev_run or NetManager.active:
		return
	if loop_count > max_loop:
		max_loop = loop_count
		save_meta()
func tier_name(t: int) -> String:
	return L("loop_first") if t == 0 else "NG+%d" % t
## Lignes descriptives d'une boucle, tirées des MÊMES formules que le jeu.
func tier_lines(t: int) -> Array:
	var l := t * WORLD_COUNT
	var out: Array = [L("loop_foes") % [enemy_hp_curve(l), enemy_dmg_curve(l)]]
	var names: Array = []
	for i in mini(t, NGPLUS_MODS.size()):
		names.append(NGPLUS_MODS[i]["en" if language == Language.EN else "fr"])
	out.append("%s : %s" % [L("loop_mods"), ", ".join(names) if not names.is_empty() else L("loop_none")])
	if t > 0:
		out.append(L("loop_bonus") % [mini(t * START_RELICS_PER_TIER, START_RELICS_MAX), t])
	if t >= 2:
		out.append(L("loop_curse"))
	return out

func clear_run() -> void:
	if dev_run or sandbox:
		return   # raccourcis de test : n'efface pas la run réelle reprenable
	RUN_SAVE.clear(run_path())

# ------------------------------------------------------------------ raccourcis de test (DEV)
## Raccourcis de validation en jeu (accès direct monde / boss / NG+ / Reflet) — BUILD DEBUG
## UNIQUEMENT (éditeur ou export debug) ; absents d'un export release. Une run « dev » est
## ISOLÉE des sauvegardes : méta, run reprenable et classement ne sont jamais écrits, et la méta
## en mémoire est rechargée depuis le disque à la sortie (dev_end) → aucune pollution possible
## (or, succès, forge, stats) même si le profil d'équipement a modifié la forge en mémoire.
var dev_run := false
## BAC À SABLE DISQUE des scripts outils headless (`--script tools/...`, build debug uniquement ;
## un binaire release ignore `--script`). Bloque TOUTE écriture de sauvegarde (méta, run, réglages,
## classement, secret, amis, Discord). Contrairement à dev_run, il n'est JAMAIS levé par dev_end() :
## un test qui instancie Main (dont _ready -> _show_menu -> dev_end) ne peut plus écrire dans les
## vraies sauvegardes. Un test qui DOIT écrire (aller-retour disque) le lève explicitement.
var sandbox: bool = OS.is_debug_build() and OS.get_cmdline_args().has("--script")
var _dev_saved: Dictionary = {}

func dev_tools_enabled() -> bool:
	return OS.is_debug_build()

## Active l'isolation. Garantit d'abord qu'une méta existe sur disque (sinon dev_end ne
## pourrait rien recharger et la pollution en mémoire survivrait).
func dev_begin() -> bool:
	if not dev_tools_enabled():
		return false
	if not dev_run and not FileAccess.file_exists(META_PATH):
		save_meta()
	if not dev_run:
		# État de run RÉEL (en mémoire) : loop_count n'est jamais remis à zéro entre deux runs,
		# il doit donc être restauré tel quel à la sortie (sinon la vraie partie suivante
		# démarrerait au monde/cycle du test).
		_dev_saved = {
			"loop": loop_count, "diff": difficulty, "class": selected_class, "seed": run_seed,
			"omen": run_omen.duplicate(), "omen_given": omen_relic_given,
		}
	run_omen = {}
	omen_relic_given = true
	dev_run = true
	daily_mode = false
	nightmare_mode = false
	clear_loadout()
	return true

## Quitte l'isolation : recharge la méta RÉELLE (annule forge max / succès / or du test).
func dev_end() -> void:
	if not dev_run:
		return
	dev_run = false
	clear_loadout()
	nightmare_mode = false
	if not _dev_saved.is_empty():
		loop_count = int(_dev_saved["loop"])
		difficulty = _dev_saved["diff"]
		selected_class = _dev_saved["class"]
		run_seed = int(_dev_saved["seed"])
		run_omen = _dev_saved["omen"]
		omen_relic_given = bool(_dev_saved["omen_given"])
		_dev_saved = {}
	load_meta()

## Profils d'équipement de test : 0 = nu, 1 = moyen (mi-forge), 2 = max (forge au plafond).
## Ne touche que la forge EN MÉMOIRE (dev_run doit être actif ; restaurée par dev_end).
func dev_apply_forge(profile: int) -> void:
	if not dev_run:
		return
	# Plafond de la boucle TESTÉE (upgrade_cap() suivrait la progression réelle si elle est plus avancée).
	var mx := UPGRADE_STEP * (1 + mini(ngplus_tier(), UPGRADE_TIER_CAP))
	for k in meta_upgrades:
		meta_upgrades[k] = 0 if profile <= 0 else (mx if profile >= 2 else int(mx / 2))
	if profile >= 2:
		unlocks["crit"] = true

## Reliques données au départ selon le profil (représentatif d'une run avancée).
func dev_profile_relics(profile: int) -> Array:
	match profile:
		1: return ["damage", "health"]
		2: return ["damage", "damage", "health", "crit", "multishot", "armor"]
	return []

## Fin de run (mort ou victoire) : cumule l'or récolté dans la méta et sauvegarde.
func add_run_result(run_gold: int, loop: int) -> void:
	meta_gold += run_gold
	max_loop = maxi(max_loop, loop)
	meta_add("gold_total", maxi(0, run_gold))   # or cumulé (succès collection) + check
	save_meta()

# ------------------------------------------------------------------ textures procédurales
# Générées une fois puis mises en cache (le C++ faisait un sol procédural par tuile).
var _tex_cache: Dictionary = {}

## Images propres à UN monde (boss animé image par image, sol, murs, herses) : jusqu'à 60 Mo chacun.
## Gardées à vie, une descente complète retenait plus de 200 Mo de textures. On ne garde donc que le
## monde `keep` (-1 : aucun, au menu). Ce qui est encore à l'écran reste tenu par son nœud.
func release_world_art(keep: int) -> void:
	for k in _boss_frames_cache.keys():
		if int(str(k).get_slice(":", 1) if ":" in str(k) else str(k)) != keep:
			_boss_frames_cache.erase(k)
	var boss_img := boss_tex_name(keep) if keep >= 0 else ""
	for k: String in _tex_cache.keys():
		var w := -2                                   # -2 : image commune à tous les mondes
		if k.begins_with("bframe:"):
			w = keep if boss_img != "" and boss_img in k else -3
		elif k == "abyss_boss":
			w = 6
		elif k.begins_with("gatebars_") or k.begins_with("thresh_"):
			w = int(k.get_slice("_", 2))
		elif (k.begins_with("floor") or k.begins_with("wall")) and "_" in k:
			w = int(k.get_slice("_", 0).trim_prefix("floor").trim_prefix("wall"))
		if w != -2 and w != keep:
			_tex_cache.erase(k)
	for p: String in _ct_cache.keys():
		if "/Boss_" in p and (boss_img == "" or not boss_img in p):
			_ct_cache.erase(p)

func _biome_color(biome: int) -> Color:
	var cols := [
		Color(0.59, 0.59, 0.63),  # Caves
		Color(0.45, 0.55, 0.68),  # Glacier : glace, givre et Roi Liche (textures « ice »)
		Color(0.59, 0.35, 0.31),  # Enfer
		Color(0.35, 0.35, 0.51),  # Abîme
		Color(0.59, 0.47, 0.27),  # Noyau
		Color(0.39, 0.35, 0.47),  # Néant
		Color(0.32, 0.14, 0.2),   # Abysse (7e monde)
	]
	return cols[clampi(biome, 0, cols.size() - 1)]

## Noms de dossiers des matériaux de biome (cf. assets/environments/biomes/).
const BIOME_MAT_NAMES := ["cavern", "ice", "hell", "stone", "aether", "creator", "abyss"]

## Charge un matériau tuilable (diffus + normal) si présent, sinon null.
func _biome_material(biome: int, kind: String) -> Texture2D:
	var name: String = BIOME_MAT_NAMES[clampi(biome, 0, BIOME_MAT_NAMES.size() - 1)]
	var dp := "res://assets/environments/biomes/%s/%s.png" % [name, kind]
	if not ResourceLoader.exists(dp):
		return null
	var diff := load(dp) as Texture2D
	if diff == null:
		return null
	if not dynamic_lights:
		return diff
	var np := "res://assets/environments/biomes/%s/%s_n.png" % [name, kind]
	if not ResourceLoader.exists(np):
		return diff
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diff
	ct.normal_texture = load(np) as Texture2D
	return ct

func floor_tile(biome: int) -> Texture2D:
	var key := "floor%d_%d" % [biome, 1 if dynamic_lights else 0]
	if _tex_cache.has(key):
		return _tex_cache[key]
	# Matériau tuilable dessiné (pierre/glace/…) + vraie normal map en priorité.
	var mat := _biome_material(biome, "floor")
	if mat != null:
		_tex_cache[key] = mat
		return mat
	var base := _biome_color(biome)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var n := randf() * 0.08 - 0.04
			var c := Color(clampf(base.r + n, 0, 1), clampf(base.g + n, 0, 1), clampf(base.b + n, 0, 1))
			if x == 0 or y == 0:                 # joint (une seule bordure -> tuilage propre)
				c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t

func wall_tile(biome: int = 3) -> Texture2D:
	var key := "wall%d_%d" % [biome, 1 if dynamic_lights else 0]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var mat := _biome_material(biome, "wall")
	if mat != null:
		_tex_cache[key] = mat
		return mat
	if _tex_cache.has("wall"):
		return _tex_cache["wall"]
	var base := Color(0.16, 0.14, 0.18)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c := base
			var row := int(y / 16)
			var xo := (x + (16 if row % 2 == 0 else 0)) % 32
			if y % 16 == 0 or xo == 0:           # mortier entre briques
				c = c.darkened(0.5)
			else:
				var n := randf() * 0.05 - 0.025
				c = Color(clampf(c.r + n, 0, 1), clampf(c.g + n, 0, 1), clampf(c.b + n, 0, 1))
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_tex_cache["wall"] = t
	return t

## HERSE (porte verrouillée) : vrais barreaux de fer ombrés + rails + rivets, teintés par biome.
## `vertical` = barreaux verticaux (portes nord/sud) ; sinon horizontaux (est/ouest).
## Remplace le rectangle rouge plat par une grille de donjon crédible.
func gate_bars_texture(vertical: bool, biome: int) -> Texture2D:
	var key := "gatebars_%d_%d" % [1 if vertical else 0, biome]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w := 160 if vertical else 40
	var h := 40 if vertical else 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)   # transparent par défaut
	var g := biome_grade(biome)
	var iron := Color(0.34, 0.34, 0.39)
	var hi := Color(0.62, 0.64, 0.70)
	var sh := Color(0.14, 0.14, 0.17)
	# Teinte biome légère (métal reste métal).
	iron = Color(clampf(iron.r * g.x, 0, 1), clampf(iron.g * g.y, 0, 1), clampf(iron.b * g.z, 0, 1))
	var span := w if vertical else h            # longueur sur laquelle répartir les barreaux
	var thick := h if vertical else w           # épaisseur transversale (le passage)
	var bar_w := 8
	var step := 28
	var start := int((span % step) * 0.5) + 6
	# Barreaux dans le sens du passage.
	var b := start
	while b < span - 4:
		for d in range(-bar_w / 2, bar_w / 2 + 1):
			var p := b + d
			if p < 0 or p >= span:
				continue
			# Ombrage cylindrique : clair au centre du barreau, sombre sur les bords.
			var t := 1.0 - absf(float(d)) / (bar_w * 0.5)
			var col := sh.lerp(hi, clampf(t, 0.0, 1.0)).lerp(iron, 0.35)
			for a in range(2, thick - 2):
				if vertical:
					img.set_pixel(p, a, col)
				else:
					img.set_pixel(a, p, col)
		b += step
	# Rails transversaux (haut/bas du passage) reliant les barreaux.
	for rail in [3, thick - 4]:
		for s in range(0, span):
			var col2 := iron if (s % 6 != 0) else sh    # rivets réguliers
			if vertical:
				img.set_pixel(s, rail, col2)
				img.set_pixel(s, rail + 1, col2.darkened(0.2))
			else:
				img.set_pixel(rail, s, col2)
				img.set_pixel(rail + 1, s, col2.darkened(0.2))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

## SEUIL d'une porte franchissable : halo doux (vert = passable, nuancé par biome) qui s'estompe
## vers l'intérieur de la salle, au lieu d'un bloc vert plat. `vertical` = seuil nord/sud.
func threshold_glow_texture(vertical: bool, biome: int) -> Texture2D:
	var key := "thresh_%d_%d" % [1 if vertical else 0, biome]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w := 160 if vertical else 70
	var h := 70 if vertical else 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var g := biome_grade(biome)
	var glow := Color(0.35, 0.95, 0.5)          # vert « passable »
	glow = Color(clampf(glow.r * g.x, 0, 1), clampf(glow.g * g.y, 0, 1), clampf(glow.b * g.z, 0, 1))
	var span := w if vertical else h
	for y in h:
		for x in w:
			# Distance au bord-mur (0 = seuil, 1 = intérieur) -> fondu.
			var along := (float(y) / h) if vertical else (float(x) / w)
			# Le mur est au bord extérieur ; on éclaire près du seuil et on s'estompe vers l'intérieur.
			var fade := 1.0 - along           # plus clair côté mur, fondu vers la salle
			var cross := (float(x) / w) if vertical else (float(y) / h)
			var edge := 1.0 - absf(cross - 0.5) * 2.0       # atténue les côtés de l'ouverture
			var a := clampf(pow(fade, 1.6) * pow(edge, 0.6) * 0.55, 0.0, 1.0)
			if a > 0.004:
				img.set_pixel(x, y, Color(glow.r, glow.g, glow.b, a))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func light_texture() -> Texture2D:
	if _tex_cache.has("light"):
		return _tex_cache["light"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a                     # dégradé plus doux vers les bords
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["light"] = t
	return t

func vignette(max_alpha: float = 0.5) -> Texture2D:
	if _tex_cache.has("vignette"):
		return _tex_cache["vignette"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	var maxd := c * 1.42
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / maxd
			var a := clampf((d - 0.45) * 2.0, 0.0, 1.0) * max_alpha
			img.set_pixel(x, y, Color(0, 0, 0, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["vignette"] = t
	return t

## Texte de combat flottant (port de SFML Room::spawnText) : monte et s'estompe.
const NEXT_TEXT_MS := 1100
func spawn_floating_text(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 22) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if next_active:
		# Chiffres de dégâts : déjà affichés par chaque acteur 3D (NextActor._damage_popup).
		if text.begins_with("+") or not text.trim_suffix(" !").is_valid_int():
			var now := Time.get_ticks_msec()
			next_texts = next_texts.filter(func(q): return now - int(q.t) < NEXT_TEXT_MS)
			if next_texts.size() < 24:
				next_texts.append({"pos": (parent as Node2D).to_global(pos) if parent is Node2D else pos,
					"t": now, "text": text, "color": color, "size": size})
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos + Vector2(randf_range(-8, 8), -10)
	lbl.z_index = 60
	lbl.add_theme_font_size_override("font_size", int(size * Secret.dmg_text_scale()))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	parent.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 44, 0.75)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.75)
	tw.tween_callback(lbl.queue_free)

# --- Icônes de butin générées proprement (remplacent les PNG flous coin/crate) ---
func coin_texture() -> Texture2D:
	if _tex_cache.has("coin"):
		return _tex_cache["coin"]
	# Pièce DESSINÉE (couronne gravée) au lieu du disque procédural.
	var t := load("res://assets/textures/coin.png") as Texture2D
	_tex_cache["coin"] = t
	return t

# --- Photo de profil (avatar) --------------------------------------------------------------
## Jeu d'avatars CHOISISSABLES, tous tirés d'art DÉJÀ présent (aucune fabrication) :
##   0 = L'Ombre (image fournie, livrée avec le jeu)   1..6 = les 6 classes (frame idle dessinée).
## Le choix est un simple ENTIER -> transmissible sur le réseau sans envoyer d'image (lobby coop).
const AVATAR_COUNT := 7

## Image d'ombre fournie (avatar par défaut / id 0). Livrée -> identique chez tous, sans réseau.
func avatar_shadow_texture() -> Texture2D:
	if _tex_cache.has("avatar_default"):
		return _tex_cache["avatar_default"]
	var t := load("res://assets/ui/avatar_default.png") as Texture2D
	if t == null:
		t = coin_texture()          # repli si l'asset manque (jamais nul -> pas de case vide)
	_tex_cache["avatar_default"] = t
	return t

## Texture d'un avatar de preset. id 0 = ombre ; 1..6 = frame idle HD de la classe (id-1),
## via le même pack dessiné que le joueur/lobby (source unique). Replis en cascade -> jamais nul.
func avatar_preset_texture(id: int) -> Texture2D:
	id = clampi(id, 0, AVATAR_COUNT - 1)
	if id == 0:
		return avatar_shadow_texture()
	var key := "avatar_preset:%d" % id
	if _tex_cache.has(key):
		return _tex_cache[key]
	var cls := id - 1
	var t: Texture2D = null
	var set_name := class_char_set(cls)
	if set_name != "" and has_char_set(set_name):
		var sf := build_char_frames(set_name)
		if sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") > 0:
			var src := sf.get_frame_texture("idle", 0)
			# La frame dessinée place un petit personnage au centre d'une grande cellule : on
			# recadre sur sa boîte englobante pour qu'il REMPLISSE la vignette (sinon minuscule).
			if src != null:
				var im := src.get_image()
				if im != null:
					if im.is_compressed(): im.decompress()
					im.convert(Image.FORMAT_RGBA8)
					t = ImageTexture.create_from_image(_avatar_crop_content(im))
	if t == null:
		t = load(class_texture_path(cls)) as Texture2D   # repli : strip de base
	if t == null:
		t = avatar_shadow_texture()
	_tex_cache[key] = t
	return t

## Recadre une image sur la boîte englobante de ses pixels opaques (+ petite marge), pour qu'un
## sprite centré dans une grande cellule transparente remplisse le cadre de l'avatar.
func _avatar_crop_content(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var minx := w; var miny := h; var maxx := -1; var maxy := -1
	for y in h:
		for x in w:
			if img.get_pixelv(Vector2i(x, y)).a > 0.2:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx < minx or maxy < miny:
		return img                                   # image vide -> telle quelle
	var pad := 3
	minx = maxi(0, minx - pad); miny = maxi(0, miny - pad)
	maxx = mini(w - 1, maxx + pad); maxy = mini(h - 1, maxy + pad)
	var cw := maxx - minx + 1; var ch := maxy - miny + 1
	var out := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(minx, miny, cw, ch), Vector2i.ZERO)
	return out

## Vrai si l'avatar est un personnage (classe) -> l'afficher ENTIER (centré, marges) plutôt que
## recadré plein cadre (l'ombre, elle, remplit le carré -> recadrage COVERED plus flatteur).
func avatar_is_character(id: int) -> bool:
	return clampi(id, 0, AVATAR_COUNT - 1) != 0

## Avatar du joueur LOCAL (choix persistant dans Social). avatar_id >= 0 force un prets précis
## (ex. l'avatar d'un pair en lobby). Conserve une signature sans argument pour les appels existants.
func avatar_texture(avatar_id: int = -1) -> Texture2D:
	var id: int = avatar_id if avatar_id >= 0 else int(Social.avatar)
	return avatar_preset_texture(id)

## Construit un avatar ENCADRÉ (PanelContainer bordé or + image cadrée carré, recadrée sans
## déformation). `tex` nul -> avatar du joueur local. `cover` : recadre plein cadre (ombre) ou
## montre l'image entière centrée (personnages). Taille en pixels logiques.
func build_avatar(size: int, tex: Texture2D = null, cover: bool = true) -> Control:
	var a: Texture2D = tex if tex != null else avatar_texture()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(size, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.11, 1.0)
	sb.border_color = Color(0.83, 0.68, 0.33)       # or (identité visuelle du jeu)
	sb.set_border_width_all(maxi(2, int(size * 0.06)))
	sb.set_corner_radius_all(int(size * 0.16))
	sb.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new()
	tr.texture = a
	tr.custom_minimum_size = Vector2(size - 6, size - 6)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.clip_contents = true                          # ne déborde jamais du cadre
	panel.add_child(tr)
	return panel

func crate_texture() -> Texture2D:
	if _tex_cache.has("crate"):
		return _tex_cache["crate"]
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var wood := Color(0.55, 0.36, 0.18)
	for y in n:
		var shade := 0.045 * sin(y * 0.6)             # grain horizontal
		for x in n:
			img.set_pixel(x, y, Color(clampf(wood.r + shade, 0, 1), clampf(wood.g + shade, 0, 1), clampf(wood.b + shade, 0, 1)))
	var dark := Color(0.30, 0.19, 0.08)
	img.fill_rect(Rect2i(0, 0, n, 3), dark)           # cadre
	img.fill_rect(Rect2i(0, n - 3, n, 3), dark)
	img.fill_rect(Rect2i(0, 0, 3, n), dark)
	img.fill_rect(Rect2i(n - 3, 0, 3, n), dark)
	img.fill_rect(Rect2i(0, int(n / 3), n, 2), dark)  # planches
	img.fill_rect(Rect2i(0, int(2 * n / 3), n, 2), dark)
	var metal := Color(0.72, 0.72, 0.78)
	for cxy in [Vector2i(3, 3), Vector2i(n - 8, 3), Vector2i(3, n - 8), Vector2i(n - 8, n - 8)]:
		img.fill_rect(Rect2i(cxy.x, cxy.y, 5, 5), metal)   # coins métal
	var t := ImageTexture.create_from_image(img)
	_tex_cache["crate"] = t
	return t

# --- Textures de boss : 1 & 2 sont des spritesheets 8×4 sur FOND NOIR (sans alpha) ;
#     3-6 sont des portraits uniques transparents. On extrait une frame propre pour 1 & 2. ---
const BOSS_TEX_NAMES := [
	"Boss_1_Le_Roi_Gobelin.png", "Boss_2_Le_Roi_Liche.png", "Boss_3_La_Reine_Demoniaque.png",
	"Boss_4_Le_Roi_Golem.png", "Boss_5_Aetherax.png", "Boss_6_Le_Createur.png",
]
func boss_tex_name(world_idx: int) -> String:
	return BOSS_TEX_NAMES[world_idx] if (world_idx >= 0 and world_idx < 6) else BOSS_TEX_NAMES[5]

func boss_texture(world_idx: int) -> Texture2D:
	if world_idx >= 6:
		return abyss_boss_texture()            # 7e monde : forme d'ombre dérivée (voir fonction)
	var path := "res://assets/textures/" + boss_tex_name(world_idx)
	if world_idx == 0 or world_idx == 1:
		return _boss_frame(path, 8, 4, 8)     # frame 8 = rangée 1, col 0 (pose debout)
	return load(path)                          # portraits uniques : tels quels

## Boss du 7e monde (L'Ombre Primordiale / L'Abysse). Les boss 1-6 ont chacun leur portrait ;
## le 7e n'en avait pas et réutilisait tel quel celui du Créateur. Le récit en fait l'OMBRE du
## Créateur : on en dérive donc une vraie forme d'ombre — silhouette sombre + liseré violet
## lumineux + veines internes faibles — à partir de l'asset existant. Distinct, cohérent, non
## placeholder. (Généré une fois, mis en cache.)
func abyss_boss_texture() -> Texture2D:
	if _tex_cache.has("abyss_boss"):
		return _tex_cache["abyss_boss"]
	var src := load("res://assets/textures/Boss_6_Le_Createur.png") as Texture2D
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	# Réduit pour un traitement rapide (le boss est affiché ~230 px de toute façon).
	var maxd: int = maxi(img.get_width(), img.get_height())
	if maxd > 512:
		var sc := 512.0 / maxd
		img.resize(int(img.get_width() * sc), int(img.get_height() * sc), Image.INTERPOLATE_BILINEAR)
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rim := Color(0.80, 0.58, 1.0)          # liseré violet lumineux (bord de l'ombre)
	for y in h:
		for x in w:
			var c := img.get_pixelv(Vector2i(x, y))
			if c.a < 0.35:
				continue                        # hors silhouette -> transparent
			# Détection de bord : un voisin (à 2 px) est hors silhouette -> pixel de liseré.
			var is_rim := false
			for o: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var nx: int = x + o.x
				var ny: int = y + o.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixelv(Vector2i(nx, ny)).a < 0.35:
					is_rim = true
					break
			if is_rim:
				out.set_pixelv(Vector2i(x, y), Color(rim.r, rim.g, rim.b, c.a))
				continue
			# Intérieur : quasi-noir violacé, légèrement modulé par la luminance source
			# (garde une structure interne faible) + dégradé vertical (plus noir en bas).
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var k := 0.05 + lum * 0.14                    # 0.05..0.19
			var vgrad := 1.0 - float(y) / h * 0.4         # un peu plus clair en haut
			var col := Color(k * 0.85 * vgrad, k * 0.45 * vgrad, k * 1.25 * vgrad, c.a)
			out.set_pixelv(Vector2i(x, y), col)
	var t := ImageTexture.create_from_image(out)
	_tex_cache["abyss_boss"] = t
	return t

func _boss_frame(path: String, hf: int, vf: int, idx: int) -> Texture2D:
	var key := "bframe:%s:%d" % [path, idx]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var src := load(path) as Texture2D
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var frame := _boss_cell_img(img, hf, vf, idx)
	var t := ImageTexture.create_from_image(frame)
	_tex_cache[key] = t
	return t

## Extrait UNE cellule nettoyée (inset + fond noir/gris retiré) d'une planche de boss.
## Partagé par _boss_frame (frame unique) et boss_anim_frames (animations complètes), pour
## que le carrier (hitbox) et l'AnimatedSprite2D aient EXACTEMENT la même taille de frame.
func _boss_cell_img(img: Image, hf: int, vf: int, idx: int, inset: int = 4) -> Image:
	var cw := int(img.get_width() / hf)
	var ch := int(img.get_height() / vf)
	var fw := cw - 2 * inset
	var fh := ch - 2 * inset
	var frame := Image.create(fw, fh, false, Image.FORMAT_RGBA8)
	frame.blit_rect(img, Rect2i((idx % hf) * cw + inset, int(idx / hf) * ch + inset, fw, fh), Vector2i.ZERO)
	_flood_clear_black(frame)                   # fond noir/gris depuis les bords
	_clear_bg_rows(frame)                        # + lignes de séparation / sol bakés
	_despeckle(frame)                            # retire les fragments isolés (traits de séparation)
	return frame

## Retire les petits îlots opaques isolés (fragments de lignes de séparation / poussière de
## découpe) en ne gardant que les composantes connexes assez grandes. Le personnage est un gros
## bloc connexe : il n'est jamais touché. No-op sur une cellule déjà propre (une seule composante).
func _despeckle(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return
	var label := PackedInt32Array()
	label.resize(w * h)
	label.fill(-1)                               # -1 = non visité ; -2 = transparent (ignoré)
	var sizes: Array[int] = []
	var comp := 0
	for sy in h:
		for sx in w:
			var si := sy * w + sx
			if label[si] != -1:
				continue
			if img.get_pixel(sx, sy).a < 0.5:
				label[si] = -2
				continue
			# BFS sur la composante opaque (4-connexe).
			var count := 0
			var stack: Array[int] = [si]
			label[si] = comp
			while not stack.is_empty():
				var idx: int = stack.pop_back()
				count += 1
				var cx := idx % w
				var cy := int(idx / w)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + d.x
					var ny: int = cy + d.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					var ni := ny * w + nx
					if label[ni] != -1:
						continue
					if img.get_pixel(nx, ny).a < 0.5:
						label[ni] = -2
						continue
					label[ni] = comp
					stack.append(ni)
			sizes.append(count)
			comp += 1
	if comp <= 1:
		return                                   # une seule forme : rien à nettoyer
	var biggest := 0
	for s in sizes:
		biggest = maxi(biggest, s)
	# Seuil : tout composant < 6 % de la plus grande forme est un fragment -> effacé.
	var min_keep := maxi(16, int(biggest * 0.06))
	for y in h:
		for x in w:
			var l := label[y * w + x]
			if l >= 0 and sizes[l] < min_keep:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

# Planches 8×4 des boss 0/1 : chaque rangée est une vraie animation dessinée.
#   row0 = assis sur le trône (dormant)   row1 = idle debout
#   row2 = attaque                         row3 = marche
# (Les boss 2-6 sont des portraits uniques : pas d'animation à extraire.)
const BOSS_ANIM_MAP := {
	0: {  # Le Roi Gobelin
		"dormant": [0, 1, 2, 3],
		"idle":    [8, 9, 10, 11, 12, 13, 14, 15],
		"attack":  [16, 17, 18, 19, 20, 21, 22, 23],
		"walk":    [24, 25, 26, 27],
	},
	1: {  # Le Roi Liche
		"dormant": [0, 1, 2, 3, 4, 5],
		"idle":    [8, 9, 10, 11, 12, 13, 14, 15],
		"attack":  [16, 17, 18, 19, 20, 21, 22, 23],
		"walk":    [24, 25, 26, 27, 28, 29, 30, 31],
	},
}
const BOSS_ANIM_FPS := {"dormant": 6.0, "idle": 8.0, "attack": 12.0, "walk": 10.0}
var _boss_frames_cache: Dictionary = {}

# Boss 2-6 (portraits uniques) : animations CUITES par rig VFX (tools/bake_boss_anim.gd) qui
# PRÉSERVE le portrait dessiné et y ajoute une animation d'identité image par image (flamme,
# halo tournant, orbe, poussière, void) + respiration/flottement. Strips horizontaux dans
# assets/textures/boss_anim/boss<world>_<anim>.png. BOSS_BAKED_H = hauteur du perso dans la frame
# cuite (sert à l'échelle d'affichage, indépendante du padding).
const BOSS_BAKED_WORLDS := [2, 3, 4, 5, 6]
const BOSS_BAKED_FRAMES := {"idle": 8, "attack": 8, "hurt": 4}
const BOSS_BAKED_FPS := {"idle": 9.0, "attack": 14.0, "hurt": 13.0}
const BOSS_BAKED_H := 400.0

## SpriteFrames cuits d'un boss 2-6 (idle/attack/hurt). Découpe chaque strip en frames. Cache.
func boss_baked_frames(world_idx: int) -> SpriteFrames:
	if not (world_idx in BOSS_BAKED_WORLDS):
		return null
	var key := "bbaked:%d" % world_idx
	if _boss_frames_cache.has(key):
		return _boss_frames_cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim_name: String in BOSS_BAKED_FRAMES.keys():
		var path := "res://assets/textures/boss_anim/boss%d_%s.png" % [world_idx, anim_name]
		if not ResourceLoader.exists(path):
			return null
		var strip := (load(path) as Texture2D).get_image()
		if strip.is_compressed():
			strip.decompress()
		strip.convert(Image.FORMAT_RGBA8)
		var nf: int = int(BOSS_BAKED_FRAMES[anim_name])
		var fw := int(strip.get_width() / nf)
		var fh := strip.get_height()
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, BOSS_BAKED_FPS[anim_name])
		sf.set_animation_loop(anim_name, anim_name == "idle")   # attack/hurt jouent une fois
		for i in nf:
			var cell := Image.create(fw, fh, false, Image.FORMAT_RGBA8)
			cell.blit_rect(strip, Rect2i(i * fw, 0, fw, fh), Vector2i.ZERO)
			sf.add_frame(anim_name, ImageTexture.create_from_image(cell))
	_boss_frames_cache[key] = sf
	return sf

## Construit les SpriteFrames animés (dormant/idle/attack/marche) d'un boss à planche (0/1).
## Même pipeline de nettoyage que le carrier -> recouvrement pixel-perfect. Mis en cache.
func boss_anim_frames(world_idx: int) -> SpriteFrames:
	if not BOSS_ANIM_MAP.has(world_idx):
		return null
	if _boss_frames_cache.has(world_idx):
		return _boss_frames_cache[world_idx]
	var path := "res://assets/textures/" + boss_tex_name(world_idx)
	var src := load(path) as Texture2D
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var cfg: Dictionary = BOSS_ANIM_MAP[world_idx]
	for anim_name: String in cfg.keys():
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, BOSS_ANIM_FPS.get(anim_name, 8.0))
		sf.set_animation_loop(anim_name, anim_name != "attack")   # l'attaque joue une fois
		for idx: int in cfg[anim_name]:
			var cell := _boss_cell_img(img, 8, 4, idx)
			sf.add_frame(anim_name, ImageTexture.create_from_image(cell))
	_boss_frames_cache[world_idx] = sf
	return sf

## Dans les 30% du haut et du bas, retire les rangées MAJORITAIREMENT « fond »
## (lignes de séparation de cellule, sol baké) sans toucher aux rangées du personnage.
func _clear_bg_rows(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		if y > h * 0.3 and y < h * 0.7:
			continue
		var opaque := 0
		var bg := 0
		for x in w:
			var c := img.get_pixelv(Vector2i(x, y))
			if c.a < 0.5:
				continue
			opaque += 1
			if _is_bg_pixel(c, 0.12):          # seuil large : sol/lignes gris (chaud/froid)
				bg += 1
		if opaque > 0 and float(bg) / opaque > 0.5:
			for x in w:
				var c := img.get_pixelv(Vector2i(x, y))
				if c.a >= 0.5 and _is_bg_pixel(c, 0.12):
					img.set_pixelv(Vector2i(x, y), Color(0, 0, 0, 0))

## Vrai si la couleur est un pixel de FOND. `chroma_max` : strict (flood, ne pas manger le
## métal du perso) ou large (nettoyage de rangées haut/bas où il n'y a que du sol).
func _is_bg_pixel(c: Color, chroma_max := 0.06) -> bool:
	if c.r < 0.16 and c.g < 0.16 and c.b < 0.16:
		return true                            # noir
	var hi := maxf(c.r, maxf(c.g, c.b))
	var lo := minf(c.r, minf(c.g, c.b))
	return (hi - lo) < chroma_max and hi > 0.42 and hi < 0.85   # gris désaturé (damier/sol)

## Retire le fond (noir + gris) depuis les bords, sans toucher aux parties colorées
## du personnage (le remplissage s'arrête dès qu'il rencontre une couleur saturée).
func _flood_clear_black(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var stack: Array[Vector2i] = []
	for x in w:
		stack.append(Vector2i(x, 0)); stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y)); stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var c := img.get_pixelv(p)
		if c.a < 0.5:
			continue                          # transparent (déjà traité) -> stop
		if _is_bg_pixel(c):
			img.set_pixelv(p, Color(0, 0, 0, 0))
			stack.append(Vector2i(p.x + 1, p.y)); stack.append(Vector2i(p.x - 1, p.y))
			stack.append(Vector2i(p.x, p.y + 1)); stack.append(Vector2i(p.x, p.y - 1))

## Vignette ROUGE (feedback PV bas) : bords rouges, centre clair.
func red_vignette() -> Texture2D:
	if _tex_cache.has("redvig"):
		return _tex_cache["redvig"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	var maxd := c * 1.42
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / maxd
			var a := clampf((d - 0.58) * 2.8, 0.0, 1.0)     # bords seulement, centre bien clair
			img.set_pixel(x, y, Color(0.9, 0.06, 0.06, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["redvig"] = t
	return t

## Flèche de tir (Rôdeur), pointe vers +x (rotation 0 = sens du tir).
## Hampe bois + pointe acier + empennage — dessinée en dur (pas d'asset importé).
func arrow_texture() -> Texture2D:
	if _tex_cache.has("arrow"):
		return _tex_cache["arrow"]
	var w := 34
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var wood := Color(0.63, 0.43, 0.23)
	var wood_d := Color(0.46, 0.30, 0.15)
	var steel := Color(0.80, 0.82, 0.88)
	var steel_d := Color(0.55, 0.57, 0.64)
	var feather := Color(0.90, 0.90, 0.96)
	var feather_r := Color(0.85, 0.28, 0.28)
	var cy := 7
	# Hampe (2 px d'épaisseur, ombrée en dessous).
	for x in range(6, 26):
		img.set_pixel(x, cy - 1, wood)
		img.set_pixel(x, cy, wood_d)
	# Pointe (triangle acier) de x=25 (base) à x=32 (pointe).
	for x in range(25, 33):
		var half := int(round((32 - x) / 7.0 * 3.0))
		for yy in range(cy - 1 - half, cy + half):
			if yy >= 0 and yy < h:
				img.set_pixel(x, yy, steel if yy <= cy - 1 else steel_d)
	# Empennage (2 plumes en V ouvert vers la queue).
	for i in range(0, 6):
		var col: Color = feather if i % 2 == 0 else feather_r
		img.set_pixel(3 + i, cy - 1 - int(i * 0.6), col)   # plume haute
		img.set_pixel(3 + i, cy + int(i * 0.6), col)       # plume basse
	var t := ImageTexture.create_from_image(img)
	_tex_cache["arrow"] = t
	return t

## Orbe arcanique du JOUEUR (mage et tirs d'énergie) : cœur lumineux + étoile à 4 branches
## + halo doux. Blanc (teinté par modulate), pensé pour un blend additif. Remplace le vieux
## spritesheet SFML (« cercle coloré ») par une forme nette et magique. Orienté par rotation.
func magic_mote_texture() -> Texture2D:
	if _tex_cache.has("magic_mote"):
		return _tex_cache["magic_mote"]
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := x - c
			var dy := y - c
			var r := sqrt(dx * dx + dy * dy)
			var a := 0.0
			# Halo radial (dégradé doux).
			a = maxf(a, pow(clampf(1.0 - r / 22.0, 0.0, 1.0), 2.2) * 0.75)
			# Cœur plein et brillant.
			if r <= 4.5:
				a = maxf(a, 1.0)
			elif r <= 7.0:
				a = maxf(a, 1.0 - (r - 4.5) / 2.5 * 0.35)
			# Étoile à 4 branches (croix fine), longues.
			if (absf(dx) < 1.4 or absf(dy) < 1.4) and r < 21.0:
				a = maxf(a, (1.0 - r / 21.0) * 0.9)
			# Branches diagonales (plus courtes) -> éclat à 8 pointes.
			if absf(absf(dx) - absf(dy)) < 1.4 and r < 12.0:
				a = maxf(a, (1.0 - r / 12.0) * 0.55)
			if a > 0.003:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["magic_mote"] = t
	return t

## Projectile de l'ENNEMI : mote d'énergie corrompue à pointes irrégulières (3 lobes / 6 pointes),
## nettement différent de l'orbe propre du joueur. Blanc (teinté rouge/vert par modulate), additif.
func enemy_bolt_texture() -> Texture2D:
	if _tex_cache.has("enemy_bolt"):
		return _tex_cache["enemy_bolt"]
	var n := 44
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := x - c
			var dy := y - c
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			# Rayon de la silhouette : lobes aigus (cos(3·angle) -> 6 pointes) + irrégularité.
			var spike := pow(absf(cos(ang * 3.0)), 3.0)
			var edge := 5.0 + 11.0 * spike
			var a := 0.0
			if r <= edge:
				a = clampf(1.0 - r / (edge + 1.0), 0.0, 1.0)
				a = pow(a, 0.8)
			# Cœur dense.
			if r <= 4.0:
				a = maxf(a, 1.0)
			if a > 0.003:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["enemy_bolt"] = t
	return t

## Croissant de slash (animation d'attaque de mêlée), ouvert vers +x (rotation 0).
func slash_texture() -> Texture2D:
	if _tex_cache.has("slash"):
		return _tex_cache["slash"]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var r := v.length()
			var ang := v.angle()                  # -PI..PI, 0 = +x
			if r >= 18.0 and r <= 30.0 and absf(ang) < 0.85:
				var ra := 1.0 - absf(r - 24.0) / 6.0
				var aa := 1.0 - absf(ang) / 0.85
				var a := clampf(minf(ra, aa), 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache["slash"] = t
	return t

## Bouclier dessiné (OG, HUD, inventaire) : écu à bord métallique, couleur et emblème par modèle.
func shield_texture(id: int) -> Texture2D:
	var ck := "shield%d" % id
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var d: Dictionary = ARSENAL.SHIELDS.get(id, ARSENAL.SHIELDS[1])
	var col: Color = d.col
	var rim := Color(0.78, 0.76, 0.72) if int(d.rar) < 2 else (Color(0.95, 0.78, 0.35) if int(d.rar) < 4 else Color(0.35, 0.02, 0.06))
	var n := 34
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x - 16.5) / 13.0
			var v := (y - 16.5) / 15.5
			var wide := 0.96 if v < 0.0 else 0.96 * sqrt(maxf(0.0, 1.0 - v * v))     # écu : droit en haut, pointu en bas
			if int(d.rar) == 2:
				wide = sqrt(maxf(0.0, 1.0 - v * v))                                  # épique : rondache
			if absf(v) > 1.0 or absf(u) > wide:
				continue
			var edge := minf(wide - absf(u), 1.0 - absf(v))
			var c := col
			if edge < 0.16:
				c = rim
			elif absf(u) < 0.1 or absf(v + 0.1) < 0.09:
				c = rim.darkened(0.2)                                                 # croix centrale
			if u * u + (v + 0.1) * (v + 0.1) < 0.07:
				c = rim.lightened(0.3)                                                # umbo
			c = c.lightened(clampf(-u * 0.22 - v * 0.2, 0.0, 0.3)).darkened(clampf(u * 0.2 + v * 0.25, 0.0, 0.35))
			c.a = 1.0
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_tex_cache[ck] = t
	return t

func key_texture() -> Texture2D:
	if _tex_cache.has("key"):
		return _tex_cache["key"]
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)   # transparent par défaut
	var blue := Color(0.6, 0.78, 1.0)
	var bc := Vector2(9, 16)
	for y in n:
		for x in n:
			var d := Vector2(x - bc.x, y - bc.y).length()
			if d < 7.0 and d > 3.5:                   # anneau (panneton)
				img.set_pixel(x, y, blue)
	img.fill_rect(Rect2i(9, 14, 18, 4), blue)         # tige
	img.fill_rect(Rect2i(22, 18, 3, 5), blue)         # dents
	img.fill_rect(Rect2i(18, 18, 3, 4), blue)
	var t := ImageTexture.create_from_image(img)
	_tex_cache["key"] = t
	return t

## Recrée les actions d'entrée par code (plus robuste que la sérialisation
## project.godot). Clavier FR ZQSD + flèches + WASD, souris pour attaque/tir.
func _setup_input_map() -> void:
	_add_key("move_up",    [KEY_Z, KEY_W, KEY_UP])
	_add_key("move_down",  [KEY_S, KEY_DOWN])
	_add_key("move_left",  [KEY_Q, KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	# La direction des COUPS et du bouclier vient de la souris (Player._update_aim) : aucune touche.
	_add_key("attack",     [KEY_J])
	_add_key("shoot",      [KEY_K])
	_add_key("block",      [KEY_SHIFT, KEY_L])
	_add_key("dash",       [KEY_SPACE])
	_add_key("interact",   [KEY_E])
	_add_key("bomb",       [KEY_F])
	_add_key("inventory",  [KEY_TAB])
	_add_key("map",        [KEY_M])
	_add_key("active_item",[KEY_R])
	_add_key("pause",      [KEY_ESCAPE])
	_add_key("weapon_next", [KEY_C])
	_add_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP)
	for i in 5:                      # 1..5 : arme directe (position physique : marche en AZERTY)
		var wa := "weapon_%d" % (i + 1)
		_add_key(wa, [])
		var we := InputEventKey.new()
		we.physical_keycode = (KEY_1 + i) as Key
		InputMap.action_add_event(wa, we)
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_mouse("shoot",  MOUSE_BUTTON_RIGHT)
	_setup_joypad()

## Support manette : stick gauche + croix pour bouger, boutons pour les actions.
## (Le stick droit sert à viser, lu directement dans Player.)
func _setup_joypad() -> void:
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0);  _add_joy_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0);  _add_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0);    _add_joy_button("move_up", JOY_BUTTON_DPAD_UP)
	_add_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0);   _add_joy_button("move_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_button("dash", JOY_BUTTON_A)
	_add_joy_button("interact", JOY_BUTTON_X)
	_add_joy_button("active_item", JOY_BUTTON_Y)
	_add_joy_button("attack", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy_button("shoot", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_axis("block", JOY_AXIS_TRIGGER_LEFT, 1.0);  _add_joy_button("block", JOY_BUTTON_LEFT_STICK)
	_add_joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_button("pause", JOY_BUTTON_START)
	_add_joy_button("inventory", JOY_BUTTON_BACK)
	_add_joy_button("bomb", JOY_BUTTON_B)
	_add_joy_button("weapon_next", JOY_BUTTON_RIGHT_STICK)
	_setup_ui_nav()

## Garantit la navigation des MENUS à la manette (valider / annuler / directions).
## Sans ça, on dépend des défauts de Godot pour les actions ui_* : le gameplay
## (actions custom lues directement) marche, mais « Sélectionner » dans les menus
## peut ne pas répondre à la manette (cas PS4 rapporté). On (ré)ajoute explicitement,
## sans doublonner, boutons face + croix + stick gauche aux actions ui_*.
func _setup_ui_nav() -> void:
	_add_ui_button("ui_accept", JOY_BUTTON_A)          # valider (Croix / A)
	_add_ui_button("ui_cancel", JOY_BUTTON_B)          # annuler / retour (Rond / B)
	_add_ui_button("ui_up", JOY_BUTTON_DPAD_UP);    _add_ui_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_ui_button("ui_down", JOY_BUTTON_DPAD_DOWN); _add_ui_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_ui_button("ui_left", JOY_BUTTON_DPAD_LEFT); _add_ui_axis("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_ui_button("ui_right", JOY_BUTTON_DPAD_RIGHT); _add_ui_axis("ui_right", JOY_AXIS_LEFT_X, 1.0)

## Ajoute un bouton manette à une action ui_* SI l'action existe déjà (défaut Godot)
## et si ce bouton n'y est pas déjà (évite les doublons de navigation).
func _add_ui_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return
	var e := InputEventJoypadButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)

func _add_ui_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and signf(ev.axis_value) == signf(value):
			return
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	InputMap.action_add_event(action, e)

func _add_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

func _add_joy_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)

func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.keycode = k
		InputMap.action_add_event(action, ev)

func _add_mouse(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

func difficulty_mult() -> float:
	match difficulty:
		Difficulty.EASY: return 0.75
		Difficulty.HARD: return 1.4
		_: return 1.0

## Intro de boss (lore final). Évolue selon la boucle NG+ (cf. mémoire lore-final).
func get_boss_intro(world_idx: int, loop: int) -> String:
	var en := language == Language.EN
	var first_fr := [
		"Le Roi Gobelin — « Encore un fou venu chercher fortune… Les Profondeurs adorent les fous. Descends, petit. Tu les nourriras comme les autres. »",
		"Le Roi Liche — « La mort ? Un concept que j'ai dépassé voilà des siècles. Toi aussi tu la dépasseras… pas par choix. Ici, rien ne finit. »",
		"La Reine Démoniaque — « Tu te crois différent des âmes qui pourrissent ici ? Tu portes déjà notre marque. Je la sens battre dans ta poitrine. »",
		"Le Roi Golem — « Je fus façonné pour garder ce seuil. Comme toi, je n'ai pas demandé à exister ici. Mais Lui décide. Fais demi-tour… non. Tu ne le peux déjà plus. »",
		"Aetherax l'Infini — « Cinq seuils franchis. Tu te crois proche de la fin. Il n'y a pas de fin, mortel. Il n'y a que Lui, et la boucle. »",
		"Le Créateur — « Te voilà. Au bout. Tu attends une raison, une fin héroïque. La malédiction s'est déjà abattue sur toi, tu ne t'en rends pas encore compte c'est tout. Tu vas me vaincre. Et tu recommenceras. Et tu me vaincras encore. Voilà ma création : un puits sans fond où l'on croit monter en descendant. »",
		"L'Ombre Primordiale — « Tu as bouclé la boucle une fois de trop. Ce qui vit sous le Créateur n'a pas de nom. Ici finit tout — ou rien ne finit jamais. »",
	]
	var first_en := [
		"The Goblin King — \"Another fool come seeking fortune… The Depths adore fools. Descend, little one. You'll feed them like all the rest.\"",
		"The Lich King — \"Death? A notion I outgrew centuries ago. You will outgrow it too… not by choice. Here, nothing ever ends.\"",
		"The Demon Queen — \"You think yourself different from the souls rotting here? You already bear our mark. I feel it beating in your chest.\"",
		"The Golem King — \"I was shaped to guard this threshold. Like you, I never asked to exist here. But He decides. Turn back… no. You already cannot.\"",
		"Aetherax the Endless — \"Five thresholds crossed. You believe the end is near. There is no end, mortal. There is only Him, and the loop.\"",
		"The Creator — \"Here you are. At the end. You await a reason, a heroic finale. The curse has already fallen upon you — you simply haven't realized it yet. You will defeat me. And you will begin again. And you will defeat me once more. Behold my creation: a bottomless pit where one believes they climb by descending.\"",
		"The Primordial Shadow — \"You have closed the loop one time too many. What dwells beneath the Creator has no name. Here all things end — or nothing ever ends.\"",
	]
	var first := first_en if en else first_fr
	var idx: int = clampi(world_idx, 0, first.size() - 1)
	if loop == 0:
		return first[idx]
	if idx == 5:
		if loop == 1:
			return "The Creator — \"You see? I told you so. You understood nothing, and here you are again.\"" if en \
				else "Le Créateur — « Tu vois ? Je te l'avais dit. Tu n'as rien compris, et te revoilà. »"
		return "The Creator — \"There was never a curse upon you. You are the curse. And I am your reflection.\"" if en \
			else "Le Créateur — « Il n'y a jamais eu de malédiction sur toi. Tu es la malédiction. Et moi, ton reflet. »"
	if loop == 1:
		return "The Guardian — \"…You? Back already? And yet I watched you fall.\"" if en \
			else "Le Gardien — « …Toi ? Déjà revenu ? Je t'ai pourtant vu tomber. »"
	return "The Guardian — \"How many more times, wanderer? The Creator smiles at each of your returns.\"" if en \
		else "Le Gardien — « Combien de fois encore, errant ? Le Créateur sourit à chacun de tes retours. »"
