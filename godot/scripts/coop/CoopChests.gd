extends Node2D
## Coffres partagés des deux modes coop. L'hôte décide seul où ils sont et s'ils s'ouvrent ;
## une ouverture est annoncée à tous, et chaque poste tire alors le butin de SON joueur (on ne
## propose jamais une arme déjà possédée, et l'inventaire appartient au propriétaire).
## Rendu : sprites ici en OG ; en NEXT, NextBridge lit `list`.

const LOOT := preload("res://scripts/ChestLoot.gd")
const REACH := 90.0                   # même portée qu'en solo (Room.interact)
const HOST_REACH := REACH + 60.0      # + retard de position d'un invité en mouvement

var list: Array = []                  # [{pos, node, opened, rare}]
var _gen := 0                         # numéro de salle : une demande partie avant un changement de salle est ignorée

signal looted(text: String)           # butin du joueur LOCAL, à afficher par le monde

static func attach(world: Node) -> Node2D:
	var n: Node2D = load("res://scripts/coop/CoopChests.gd").new()
	n.name = "CoopChests"              # nom fixe : même chemin réseau sur tous les postes
	n.z_index = -1                     # sous les personnages
	world.add_child(n)
	return n

## Changement de salle (appelé sur TOUS les postes par net_setup_room).
func clear() -> void:
	_gen += 1
	for c in list:
		if is_instance_valid(c.node):
			c.node.queue_free()
	list.clear()

func add(pos: Vector2, rare: bool) -> void:
	var node: Sprite2D = LOOT.sprite(pos, rare)
	add_child(node)
	list.append({"pos": pos, "node": node, "opened": false, "rare": rare})

@rpc("authority", "reliable", "call_local")
func net_add(pos: Vector2, rare: bool) -> void:
	add(pos, rare)

## Touche « interagir » du joueur local : vrai si un coffre était à portée.
func try_open(me: Node2D) -> bool:
	if not multiplayer.has_multiplayer_peer():
		return false                        # session coupée, monde pas encore refermé
	for i in list.size():
		if not list[i].opened and me.global_position.distance_to(list[i].pos) < REACH:
			if multiplayer.is_server():
				request_open(_gen, i)
			else:
				rpc_id(1, "request_open", _gen, i)
			return true
	return false

## Hôte : n'ouvre que si l'émetteur est debout, À CÔTÉ d'un coffre encore fermé de la salle actuelle.
@rpc("any_peer", "reliable")
func request_open(gen: int, i: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not NetManager.net_budget(sender, "chest", 4.0, 6.0):
		return
	if gen != _gen or i < 0 or i >= list.size() or list[i].opened:
		return
	var id := sender if sender != 0 else multiplayer.get_unique_id()
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name) == str(id) and not p.is_downed and p.global_position.distance_to(list[i].pos) <= HOST_REACH:
			net_open.rpc(gen, i)
			return

@rpc("authority", "reliable", "call_local")
func net_open(gen: int, i: int) -> void:
	if gen != _gen or i < 0 or i >= list.size() or list[i].opened:
		return
	list[i].opened = true
	list[i].node.frame = 1
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_multiplayer_authority():
			looted.emit(LOOT.text(LOOT.give(p, list[i].rare)))
			return
