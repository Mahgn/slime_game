extends Node3D
## A staged encounter lives and dies with its shore, including the glints and
## contact shadows. All enemy logic uses world coordinates, even here.
const Bug = preload("res://scripts/return/beetle_enemy.gd")
var waiting: Array[Bug] = []

func _init() -> void:
	top_level = true
	process_mode = PROCESS_MODE_DISABLED
	hide()

func station(game,at: Vector3,role: Bug.Role,kind := 0) -> Bug:
	var guard: Bug = game._make_bug(at,role,kind,self)
	guard.sentry = true
	waiting.append(guard)
	return guard

func activate(game) -> void:
	game.bugs.append_array(waiting)
	waiting.clear()
	process_mode = PROCESS_MODE_INHERIT
	show()
