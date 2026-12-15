extends "res://tests/return_play.gd"
## Rushing water belongs to the shell. Breaking contact must end its sound.
var heard := []


func _capture(node: Node) -> void:
	if node is AudioStreamPlayer:
		heard.append(game.CONTACT_SOUNDS.find_key(node.stream))


func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.set_physics_process(false)
	game.route.set_process(false)
	game.skills.known = 2
	var reef = game.route.open_zone(game, 1)
	var shell = reef.shells[0]
	var point: Vector3 = shell.position
	game.player.position = shell.global_position
	game.child_entered_tree.connect(_capture)

	reef.tick(.02, point)
	var surf = reef._surf
	reef.tick(.32, point)
	check(heard == ["ripple"] and is_instance_valid(surf) and surf.playing, "one swell starts")
	reef.tick(.02, point + Vector3.RIGHT * 4)
	check(not is_instance_valid(surf) or not surf.playing, "leaving stops the water")
	reef.tick(.02, point)
	surf = reef._surf
	reef.retry()
	check(not is_instance_valid(surf) or not surf.playing, "reset stops the water")
	heard.clear()
	reef.tick(.02, point)
	reef.tick(shell.RISE, point)
	check(heard == ["ripple", "foam"] and game.health == game.HEARTS, "harmless foam")
	heard.clear()
	game.skills.guard = 1.2
	reef.tick(.40, point)
	reef.tick(shell.RISE, point)
	check(heard == ["ripple", "block"] and reef._spent(0), "catch without an extra splash")
	reef.tick(.5, point)
	check(heard.size() == 2, "spent shell stays quiet")
	await _finish()
