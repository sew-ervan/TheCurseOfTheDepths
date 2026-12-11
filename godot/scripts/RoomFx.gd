extends RefCounted
## EFFETS DE SALLE — bonus et malus RÉELS, source unique (solo, coop, OG et NEXT).
## Un événement de salle (GameData.ROOM_EVENTS, tiré par la graine : identique sur tous les postes)
## active un effet à l'entrée d'une salle non nettoyée. Les systèmes de jeu LISENT l'effet en cours :
##   mul("dmg")    dégâts du joueur         mul("cd")      recharges (attaque, tir, objet)
##   mul("speed")  vitesse du joueur        mul("taken")   dégâts subis
##   mul("heal")   soins reçus              mul("gold")    or gagné
##   add("regen")  PV par seconde           add("hazard")  danger périodique (s entre deux zones)
##   mul("e_hp") / mul("e_dmg") / mul("e_speed")   ennemis (appliqué à leur apparition)
## Rien n'est écrit dans les statistiques du joueur : retirer l'effet = arrêter de le lire. Il prend
## fin quand la salle est nettoyée, quittée, ou à l'expiration de sa durée (`dur` > 0).

const TABLE := {
	# --- bénéfiques
	"fury":   {"good": true, "dur": 0.0, "fr": "Fureur", "en": "Fury", "dfr": "Dégâts +25 %", "den": "Damage +25%", "dmg": 1.25},
	"spring": {"good": true, "dur": 0.0, "fr": "Source vive", "en": "Living spring", "dfr": "Régénération : 2 PV par seconde", "den": "Regenerate 2 HP per second", "regen": 2.0},
	"focus":  {"good": true, "dur": 0.0, "fr": "Clarté", "en": "Clarity", "dfr": "Recharges 30 % plus rapides", "den": "Cooldowns 30% faster", "cd": 0.7},
	"ward":   {"good": true, "dur": 0.0, "fr": "Sanctuaire", "en": "Sanctuary", "dfr": "Dégâts subis −25 %", "den": "Damage taken −25%", "taken": 0.75},
	"gale":   {"good": true, "dur": 0.0, "fr": "Vent porteur", "en": "Tailwind", "dfr": "Vitesse +20 %", "den": "Speed +20%", "speed": 1.2},
	"gilded": {"good": true, "dur": 0.0, "fr": "Salle dorée", "en": "Gilded room", "dfr": "Or gagné ×2, caisses en plus", "den": "Gold earned ×2, extra crates", "gold": 2.0},
	"blessing": {"good": true, "dur": 30.0, "fr": "Bénédiction", "en": "Blessing", "dfr": "Dégâts +15 %, dégâts subis −15 % — et une relique", "den": "Damage +15%, damage taken −15% — and a relic", "dmg": 1.15, "taken": 0.85},
	"lore":   {"good": true, "dur": 25.0, "fr": "Murmure ancien", "en": "Ancient whisper", "dfr": "Un savoir oublié : recharges 20 % plus rapides", "den": "Forgotten knowledge: cooldowns 20% faster", "cd": 0.8},
	"cache":  {"good": true, "dur": 0.0, "fr": "Cache secrète", "en": "Hidden cache", "dfr": "Un mur fissuré cache un coffre — or gagné +30 %", "den": "A cracked wall hides a chest — gold earned +30%", "gold": 1.3},
	"merchant": {"good": true, "dur": 0.0, "fr": "Marchand errant", "en": "Wandering merchant", "dfr": "Un marchand s'abrite ici — dégâts subis −10 %", "den": "A merchant shelters here — damage taken −10%", "taken": 0.9},
	# --- néfastes (le danger est toujours payé en or)
	"weak":   {"good": false, "dur": 0.0, "fr": "Affaiblissement", "en": "Weakness", "dfr": "Dégâts −20 %, or +40 %", "den": "Damage −20%, gold +40%", "dmg": 0.8, "gold": 1.4},
	"stone":  {"good": false, "dur": 0.0, "fr": "Chair de pierre", "en": "Stoneflesh", "dfr": "Ennemis +40 % de PV, or +40 %", "den": "Foes +40% HP, gold +40%", "e_hp": 1.4, "gold": 1.4},
	"frenzy": {"good": false, "dur": 0.0, "fr": "Frénésie", "en": "Frenzy", "dfr": "Ennemis 30 % plus rapides, or +40 %", "den": "Foes 30% faster, gold +40%", "e_speed": 1.3, "gold": 1.4},
	"wither": {"good": false, "dur": 0.0, "fr": "Flétrissure", "en": "Withering", "dfr": "Soins −60 %", "den": "Healing −60%", "heal": 0.4},
	"leaden": {"good": false, "dur": 0.0, "fr": "Air de plomb", "en": "Leaden air", "dfr": "Recharges +35 %, or +40 %", "den": "Cooldowns +35%, gold +40%", "cd": 1.35, "gold": 1.4},
	"embers": {"good": false, "dur": 0.0, "fr": "Braises", "en": "Embers", "dfr": "Le sol s'embrase sous tes pas — or +50 %", "den": "The ground ignites beneath you — gold +50%", "hazard": 4.0, "gold": 1.5},
	"dark":   {"good": false, "dur": 0.0, "fr": "Ténèbres", "en": "Darkness", "dfr": "Vision réduite, ennemis +15 % de dégâts, or +40 %", "den": "Reduced sight, foes +15% damage, gold +40%", "e_dmg": 1.15, "gold": 1.4, "dark": 1.0},
	"glass":  {"good": false, "dur": 0.0, "fr": "Fil du rasoir", "en": "Razor's edge", "dfr": "Ennemis +40 % de dégâts — toi +20 %, or en plus", "den": "Foes +40% damage — you +20%, extra gold", "e_dmg": 1.4, "dmg": 1.2, "gold": 1.5},
	"volatile": {"good": false, "dur": 0.0, "fr": "Air instable", "en": "Volatile air", "dfr": "Les ennemis explosent en mourant, or +40 %", "den": "Foes explode on death, gold +40%", "gold": 1.4},
	"ambush": {"good": false, "dur": 12.0, "fr": "Embuscade", "en": "Ambush", "dfr": "Pris au dépourvu : dégâts subis +20 %", "den": "Caught off guard: damage taken +20%", "taken": 1.2},
	"horde":  {"good": false, "dur": 0.0, "fr": "Déferlante", "en": "Onslaught", "dfr": "Quatre ennemis de plus, or +40 %", "den": "Four more foes, gold +40%", "gold": 1.4},
	"elite_pack": {"good": false, "dur": 0.0, "fr": "Meute d'élite", "en": "Elite pack", "dfr": "Une élite mène la meute, or +60 %", "den": "An elite leads the pack, gold +60%", "gold": 1.6},
	"bargain": {"good": false, "dur": 0.0, "fr": "Pacte tentant", "en": "Tempting pact", "dfr": "L'autel se nourrit de toi : soins −30 %, dégâts +15 %", "den": "The altar feeds on you: healing −30%, damage +15%", "heal": 0.7, "dmg": 1.15},
}

var id := ""
var left := 0.0            # secondes restantes (effets temporaires)
var started_ms := 0        # horodatage (bannière d'entrée du HUD)
var _regen := 0.0
var _hazard_t := 0.0

## Effet d'une salle : celui de son événement ; une salle MAUDITE flétrit les soins.
static func of_room(room: Dictionary) -> String:
	if bool(room.get("cleared", false)):
		return ""
	var ev := str(room.get("event", ""))
	if TABLE.has(ev):
		return ev
	return "wither" if int(room.get("type", 0)) == 6 else ""      # 6 = RoomType.CURSED

func begin(new_id: String) -> void:
	end()
	if not TABLE.has(new_id):
		return
	id = new_id
	left = float(TABLE[id].dur)
	started_ms = Time.get_ticks_msec()
	_hazard_t = 3.0

func end() -> void:
	id = ""
	left = 0.0
	_regen = 0.0

func active() -> bool:
	return id != ""

func mul(key: String) -> float:
	return float(TABLE[id].get(key, 1.0)) if id != "" else 1.0

func add(key: String) -> float:
	return float(TABLE[id].get(key, 0.0)) if id != "" else 0.0

func good() -> bool:
	return id != "" and bool(TABLE[id].good)

func color() -> Color:
	return Color(0.45, 1.0, 0.6) if good() else Color(1.0, 0.4, 0.45)

func title(en: bool) -> String:
	return str(TABLE[id]["en" if en else "fr"]) if id != "" else ""

func desc(en: bool) -> String:
	return str(TABLE[id]["den" if en else "dfr"]) if id != "" else ""

## Écoulement du temps : durée, régénération du joueur LOCAL. Renvoie true s'il faut poser une zone
## de danger maintenant (appelant : la salle en solo, l'hôte en coop).
func tick(delta: float, local_player: Node) -> bool:
	if id == "":
		return false
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			end()
			return false
	var rg := add("regen")
	if rg > 0.0 and local_player != null and is_instance_valid(local_player) and int(local_player.health) > 0 \
			and local_player.health < local_player.max_health and not local_player.is_downed:
		_regen += rg * delta
		if _regen >= 1.0:
			var n := int(_regen)
			_regen -= n
			local_player.heal(n)
	var hz := add("hazard")
	if hz > 0.0:
		_hazard_t -= delta
		if _hazard_t <= 0.0:
			_hazard_t = hz
			return true
	return false
