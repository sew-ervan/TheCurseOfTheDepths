extends SceneTree
## Régressions de la passe « Régler tous les bugs » (2026-12) :
##  (1) reliques de départ (perk + forge) redonnées à CHAQUE monde en plus du stuff conservé ;
##  (2) re-don du stuff conservé recomptait le succès « relics_collected » ;
##  (3) reprise de run : reliques/bombes perdues (non sauvegardées) + données durcies ;
##  (4) coop : invocation rattachée à la salle voisine (home_room non transmis au spawner) ;
##  (5) coop : télégraphe garde/désespoir invisible chez les clients (rejoué via RPC).
## Toutes les écritures disque sont bloquées pendant le test (GameData.dev_run) puis la méta
## réelle est rechargée : le test ne touche pas les sauvegardes.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST passe bugs (reliques, reprise, coop) ===")
	var before := _digest("user://meta.cfg")
	gd.dev_run = true                       # aucune écriture disque (save_meta/save_run inertes)
	gd.run_omen = {}
	gd.omen_relic_given = true
	gd.nightmare_mode = false
	gd.loop_count = 0
	gd.unlocks["relic"] = true              # perk « relique de départ »
	gd.forge_extra_relics = 2               # recette : +2 reliques de départ
	var world_scene = load("res://scenes/World.tscn")

	# --- Monde 1 : début de descente -> 1 + 2 reliques de départ ---
	gd.clear_loadout()
	var w1 = world_scene.instantiate()
	get_root().add_child(w1)
	await process_frame
	var n1: int = w1._player.relics.size()
	_check("monde 1 : 3 reliques de départ (%d)" % n1, n1 == 3)
	w1._player.grant_relic("damage")        # une relique ramassée pendant le monde
	w1.capture_loadout()
	var carried: Array = gd.carried_loadout["relics"].duplicate()
	w1.queue_free()
	await process_frame

	# --- Monde 2 : le stuff conservé SEUL (pas de nouvelles reliques de départ) ---
	gd.loop_count = 1
	var col0: int = int(gd.meta_stats.get("relics_collected", 0))
	var w2 = world_scene.instantiate()
	get_root().add_child(w2)
	await process_frame
	var r2: Array = w2._player.relics
	_check("monde 2 : reliques = stuff conservé (%d == %d)" % [r2.size(), carried.size()], r2.size() == carried.size())
	_check("monde 2 : contenu identique", _same(r2, carried))
	_check("re-don du stuff : succès « collection » non recompté",
		int(gd.meta_stats.get("relics_collected", 0)) == col0)
	w2.queue_free()
	await process_frame

	# --- Reprise de run : sauvegarde -> stuff restauré, durci ---
	_check("sauvegarde ancienne (sans reliques) : aucun stuff forcé", gd.loadout_from_run({"player_gold": 5}).is_empty())
	_check("type corrompu : ignoré", gd.loadout_from_run({"player_relics": "damage"}).is_empty())
	var lo: Dictionary = gd.loadout_from_run({"player_relics": ["damage", "multishot", "HACK", 42],
		"player_bombs": 99999, "player_item": 77, "player_weapon": -3})
	_check("reliques inconnues filtrées", lo["relics"] == ["damage", "multishot"])
	_check("bombes bornées (99)", int(lo["bombs"]) == 99)
	_check("objet borné (0..4)", int(lo["item"]) == 4)
	_check("arme bornée (>= 0)", int(lo["weapon"]) == 0)
	gd.carried_loadout = gd.loadout_from_run({"player_relics": ["damage", "multishot"], "player_bombs": 5})
	var w3 = world_scene.instantiate()
	get_root().add_child(w3)
	await process_frame
	_check("reprise : reliques restaurées sans reliques de départ en plus",
		_same(w3._player.relics, ["damage", "multishot"]))
	_check("reprise : bombes restaurées (>= 5)", w3._player.bombs >= 5)
	w3.queue_free()
	await process_frame

	# --- Coop : home_room transmis au spawner (salle propriétaire de l'invocateur) ---
	var cw = load("res://scripts/CoopWorld.gd").new()
	var e1 = cw._make_enemy({"t": 0, "id": 1, "x": -30.0, "y": 300.0, "h": 2})
	_check("CoopWorld : invocation garde la salle 2 (x hors salle)", e1.home_room == 2)
	var e2 = cw._make_enemy({"t": 0, "id": 2, "x": 100.0, "y": 300.0})
	_check("CoopWorld : sans « h », inchangé (déduit au _ready)", e2.home_room == -9999)
	var e3 = cw._make_enemy({"t": 0, "id": 3, "x": 0.0, "y": 0.0, "h": 99999})
	_check("CoopWorld : home_room borné", e3.home_room == 15)
	var sw = load("res://scripts/SharedWorld.gd").new()
	var e4 = sw._make_enemy({"t": 0, "id": 4, "x": -30.0, "y": 300.0, "h": 0})
	_check("SharedWorld : home_room transmis", e4.home_room == 0)
	for n in [e1, e2, e3, e4, cw, sw]:
		n.free()

	# --- Coop : télégraphe de garde rejoué chez le client ---
	var b = load("res://scenes/enemies/Boss.tscn").instantiate()
	b.world_idx = 6
	get_root().add_child(b)
	await process_frame
	b._net_guard_fx(true)
	_check("client : garde ON -> halo visible", b._guard_aura != null and b._guard_aura.visible and b._guarding)
	b._net_guard_fx(false)
	_check("client : garde OFF -> halo caché", not b._guard_aura.visible and not b._guarding)
	b._net_guard_fx(true)
	b._net_desperation_fx()
	_check("client : désespoir -> garde coupée + teinte", b._desperate and not b._guarding \
		and not b._guard_aura.visible and b._base_tint == Color(1.0, 0.25, 0.2))
	b.free()

	# --- Méta réelle rechargée, fichier intact ---
	gd.dev_run = false
	gd.load_meta()
	_check("meta.cfg inchangé par le test", _digest("user://meta.cfg") == before)
	print("FAILS: %d" % _fails)
	quit(1 if _fails > 0 else 0)

func _same(a: Array, b: Array) -> bool:
	var x := a.duplicate(); var y := b.duplicate()
	x.sort(); y.sort()
	return x == y

func _digest(path: String) -> String:
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else "<absent>"

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  OK   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
