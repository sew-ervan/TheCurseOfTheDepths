extends RefCounted
## Historique de navigation des menus (unique pour tout le jeu, porté par Main).
## Une page = un Callable de Main qui RECONSTRUIT l'écran. Retour revient à la page réellement
## visitée avant ; sans page précédente, c'est `fallback` qui décide selon le contexte (menu
## principal, reprise de la partie, sortie du lobby).
var stack: Array[Callable] = []
var cur: Callable = Callable()
var fallback: Callable = Callable()

## Repart d'une racine (menu principal, pause) : rien derrière elle.
func reset(root: Callable = Callable()) -> void:
	stack.clear()
	cur = root

## Ouvre une page. Une page déjà visitée plus haut est RETROUVÉE (l'historique est coupé là) :
## aucun doublon, aucune boucle A -> B -> A -> B.
func goto(page: Callable) -> void:
	if page != cur:
		var i := stack.find(page)
		if i >= 0:
			stack.resize(i)
		elif cur.is_valid():
			stack.append(cur)
		cur = page
	page.call()

func back() -> void:
	if stack.is_empty():
		fallback.call()
		return
	cur = stack.pop_back()
	cur.call()

func previous() -> Callable:
	return stack.back() if not stack.is_empty() else Callable()
