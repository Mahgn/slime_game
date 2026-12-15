extends "res://tests/return_encounters.gd"
## Two stationary volleys where a charge stops at the shell's patrol limit.
## Targets keep their real spawns, movement, health and attack timers.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.acid = true
	game.battled = true
	game.skills.core = true

	_stage_zone(1)
	await _stand(zone.ENTRY, 85)
	var shell = zone.guards[0]
	var near := await _attack("inlet", shell, 210)
	var flank: float = absf(shell.body.position.x-shell.post.x)
	print("INLET sidestep=", flank)
	check(near.blocked and near.move>4.8 and flank>0.63 and shell.life>0,
			"after stopping short, shell circles clear of the line of fire")
	check(game.health==game.HEARTS-1 and game.falls==0,
			"the follow-up wave threatens a stationary attacker")

	_stage_zone(2)
	game.health = game.HEARTS
	await _stand(Vector3(7,0,-26),220)
	await _stand(Vector3(16,0,-26))
	shell = zone.patrol[2]
	var far := await _attack("outer_bridge", shell, 232)
	flank = absf(shell.body.position.z-shell.post.z)
	print("BRIDGE sidestep=", flank, " wind=", shell.wind, " runup=", shell.runup)
	check(far.blocked and far.move>3.5 and far.from_post>4.8 and shell.life>0 and flank>0.63,
			"when the wave cannot reach, shell steps back off the firing line")
	check(shell.wind>0 and shell.runup>0 and game.falls==0,
			"withdrawal leaves room to telegraph a new charge")
	await _finish()
