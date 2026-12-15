extends "res://tests/return_route.gd"
## Staged puzzle state, physical travel along the family's shortcut.
## Tests a late discovery without waking the side bud or crossing its bridge.

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(24)
	await _reach_grove()
	if not failed:
		game.grove.tuned.fill(true)
		await _place(game.grove.position+Vector3(0,0.04,-5))
		await _shortcut()
	await _finish()


func _shortcut() -> void:
	var sun = game.route.sun
	var origin: Vector3 = sun.position
	await _place(origin+sun.ENTRY)
	sun.dials[0].turn(game,0)
	var pair = sun.dials[1]
	pair.turn(game,0)
	pair.turn(game,0)
	await frames(24)
	check(pair.power==[true,true] and not pair.complete and not sun.ferry.ready_to_board,
			"two mirrors pointing at each other cannot power the flower")
	pair.turn(game,1)
	var last = sun.dials[2]
	check(last.power==[true,false,false,false],"the central mirror initially sends light north")
	last.turn(game,0)
	check(last.directions==[1,3,2,1] and last.power==[true,true,true,false],
			"turn only the splitter to direct light into both sides")
	# Activate the eastern flower first, unlike the main playthrough.
	for i in [3,3,2,2]:
		last.turn(game,i)
	await frames(60)
	check(last.lit==[false,true] and not sun.complete and not sun.links[3].ready_to_cross,
			"one eastern flower cannot unlock the shortcut")
	last.turn(game,0)
	check(last.lit==[false,false] and last.directions==[2,3,0,3],
			"a bud closes when the splitter diverts the light")
	last.turn(game,0)
	check(last.lit==[false,true],"restoring the beam reopens the eastern flower")
	last.turn(game,1)
	var solution: Array = last.directions.duplicate()
	last.turn(game,0)
	check(last.complete and solution==last.directions and not last.can_reset(),
			"both flowers lock, preventing accidental turns or resets")
	await wait_bridge(sun.links[3])
	await wait_bridge(sun.links[4])
	if not check(sun.complete and sun.links[3].ready_to_cross and sun.links[4].ready_to_cross
			and not sun.links[2].ready_to_cross,"reverse solution opens both inner bridges without the side path"):
		return
	await _place(origin+Vector3(0,0.04,-4))
	for z in [-11,-19,-24]:
		await move_to("up",origin.z+z)
	check(not sun.rescued, "passing beneath the tree on the family road leaves the moth in place")
	await leap("left","late_perch")
	if not check(sun.rescued and sun.bank==5 and not sun.spent and sun.moth.visible,
			"late discovery from the family road by jumping onto the west bank"):
		return
	await move_to("right",origin.x+0.69)
	check(game.player.is_on_floor() and absf(game.player.position.y-origin.y)<0.05,
			"ordinary movement drops back onto the lower path")
	for z in [-31,-38,-45]:
		await move_to("up",origin.z+z)
	check(sun.bank==4 and sun.together and game.falls==0 and game.player.is_on_floor(),
			"both bridges support the hero all the way to the family")
	game.take_hit(Vector3.RIGHT)
	check(sun.spent and not sun.moth.visible and game.health==game.HEARTS and game.invulnerable>0,
			"moth blocks the first hit and gives recovery time")
	await frames(72)
	game.take_hit(Vector3.RIGHT)
	check(game.health==game.HEARTS-1,"second hit costs one heart")
	game._return(true)
	await frames(50)
	check(sun.complete and sun.spent and not sun.moth.visible and game.health==game.HEARTS,
			"retry keeps the shortcut but cannot restore a spent shield")
