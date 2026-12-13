extends CanvasLayer
## Mobile : bouton Retour toujours au même endroit (haut-gauche, zone sûre), même effet que le geste
## Retour d'Android. Son libellé dit ce qu'il fait : « Retour » (page précédente) ou « Reprendre »
## (pause -> partie). Carte, inventaire, boutique et forge, ouvertes PAR-DESSUS la partie, ont leur
## propre bouton « Fermer ». Il ne quitte jamais la partie : cela passe par la pause, avec confirmation.

var main: Node = null
var _btn: Button

func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_btn = UI.make_button("", 150, 52, 18)
	_btn.focus_mode = Control.FOCUS_NONE        # ne vole pas le focus de la page
	_btn.position = Vector2(12, 10)
	_btn.custom_minimum_size.y = GameData.touch_target_px()
	_btn.pressed.connect(func(): main.go_back())
	add_child(_btn)
	visible = false

## Ce que ferait Retour maintenant ; "" = rien (menu principal, écran de fin, partie).
func action_key() -> String:
	if main._touch and main._touch.editing:
		return ""                                # l'éditeur a son propre Annuler / Enregistrer
	if main._ui != null and is_instance_valid(main._ui):
		if not main._nav.stack.is_empty():
			return "back"
		return "resume" if main._state in [main.State.PLAYING, main.State.HUB] else ("back" if main._state == main.State.LOBBY else "")
	return ""

func _process(_d: float) -> void:
	var key := action_key() if GameData.mobile_ui_active() else ""
	visible = key != ""
	if visible:
		_btn.text = ("‹  " if key == "back" else "") + GameData.L(key)
