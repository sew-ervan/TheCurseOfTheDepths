extends Node2D
## Cible factice pour tools/check_bombs.gd (compte les coups reçus).
func take_damage(_amount: int, _kb: Vector2 = Vector2.ZERO) -> void:
	set_meta("hits", int(get_meta("hits", 0)) + 1)
