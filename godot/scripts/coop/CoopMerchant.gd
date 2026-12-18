extends Node2D
## Marchand des deux modes coop. Chaque poste le pose au même endroit (graine commune) et ouvre la boutique
## pour SON joueur, avec son or : rien ne passe par le réseau, l'inventaire appartient au propriétaire.
## La partie ne se fige pas (session réseau) : l'acheteur est immobile, et le panneau se referme dès
## qu'il est touché, mis à terre ou déplacé.
## Rendu : sprites ici en OG ; en NEXT, NextBridge lit `list` (Room._spawn_merchant pour le solo).

const SHOP := preload("res://scripts/ShopPanel.gd")
const REACH := 110.0                  # même portée qu'en solo (Room.interact)
const LEAVE := REACH + 60.0

var list: Array = []                  # [Vector2] points d'interaction
var without: Array = ["bombs"]        # une bombe ne peut pas être posée en coop
var _client: Node2D                   # joueur local en train d'acheter
var _hp := 0
var _close: Button

signal said(text: String)             # message pour le joueur LOCAL, à afficher par le monde

static func attach(world: Node) -> Node2D:
	var n: Node2D = load("res://scripts/coop/CoopMerchant.gd").new()
	n.name = "CoopMerchant"
	n.z_index = -2                     # étal et marchand (+1) sous les personnages
	world.add_child(n)
	return n

func clear() -> void:
	close()
	for c in get_children():
		if not c is CanvasLayer:          # un panneau qui se ferme se libère tout seul
			c.queue_free()
	list.clear()

func add(pos: Vector2) -> void:
	for d in [["merchant_stall", Vector2(0, 6), 2.0, 0], ["merchant", Vector2(0, -30), 1.9, 1]]:
		var spr := Sprite2D.new()
		spr.texture = load("res://assets/textures/%s.png" % d[0])
		spr.position = pos + d[1]
		spr.scale = Vector2(d[2], d[2])
		spr.z_index = d[3]
		add_child(spr)
	GameData.add_npc_blocker(self, pos + Vector2(0, 30), Vector2(200, 80))
	list.append(pos - Vector2(0, 10))

func is_open() -> bool:
	return _client != null

## Touche « interagir » du joueur local : vrai si un marchand était à portée.
func try_open(me: Node2D) -> bool:
	if is_open():
		return true
	for p in list:
		if me.global_position.distance_to(p) < REACH:
			_open(me)
			return true
	return false

func _open(me: Node2D) -> void:
	_client = me
	_hp = me.health
	me.ui_busy = true
	var panel: Dictionary = SHOP.open(self, me, func(t): said.emit(t), _closed, without)
	panel.layer.get_child(0).color.a = 0.6       # la partie continue derrière : elle doit rester visible
	_close = panel.close

func _closed() -> void:
	if is_instance_valid(_client):
		_client.ui_busy = false
	_client = null
	_close = null

## Ferme la boutique ; vrai si elle était ouverte.
func close() -> bool:
	if not is_open():
		return false
	if is_instance_valid(_close):
		_close.pressed.emit()
	else:
		_closed()
	return true

func _process(_delta: float) -> void:
	if not is_open():
		return
	if not is_instance_valid(_client) or _client.is_downed or _client.health < _hp \
			or not list.any(func(p): return _client.global_position.distance_to(p) < LEAVE):
		close()
		return
	_hp = _client.health
