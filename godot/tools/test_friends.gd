extends SceneTree
## Vérifie que FriendsClient (Godot) dialogue réellement avec le service Go.
var _fc: Node
var _frame := 0
var _url := "http://127.0.0.1:8099"
var _registered := false
var _refreshed := false
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _url = a[0]
	_fc = get_root().get_node_or_null("FriendsClient")
func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 3:
		print("[friends] FriendsClient=%s ; url=%s" % [_fc, _url])
		_fc.set_server(_url)
		_fc.register("Carol")
	if _frame > 3 and _fc.my_code != "" and not _refreshed:
		print("[friends] inscrit: code=%s token=%s" % [_fc.my_code, "ok" if _fc.token != "" else "vide"])
		_fc.set_activity("En jeu (test)")
		_fc.refresh()
		_refreshed = true
	if _refreshed and not _fc.last_state.is_empty():
		var me = _fc.last_state.get("me", {})
		print("[friends] état serveur: me=%s amis=%d" % [me, (_fc.last_state.get("friends", []) as Array).size()])
		print("[VERDICT] client<->serveur OK = %s" % (String(me.get("code", "")) == _fc.my_code))
		quit(); return true
	if _frame > 240:
		print("[friends] TIMEOUT (serveur injoignable ?)")
		quit(); return true
	return false
