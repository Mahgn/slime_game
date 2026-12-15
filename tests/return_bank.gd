extends "res://tests/return_encounters.gd"

func _test()->void:
	game=load("res://scenes/return/crossing.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await frames(61)
	aim(game.path.BUDS[0])
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")
	await frames(40)
	await move_to("right",-0.76)
	await frames(19)
	check(game.path.lilies[0].opened,"leaf opened, guard visible")
	var bug=game.bank_guard
	var result:=await _attack("bank",bug,236)
	print("bank ",result," pos=",bug.body.position," player=",game.player.position)
	check(game.health<game.HEARTS and result.move>0.65 and result.casts>0,"crossing guard moves and returns fire from the far shore")
	await frames(61)
	check(bug.life==2 and bug.alert>0 and absf(bug.body.position.z-bug.post.z)>0.8,
			"guard holds the open flank instead of walking back into a stationary volley")
	for i in 2:
		aim(bug.body.position)
		Input.action_press("garden_acid")
		await frames(3)
		Input.action_release("garden_acid")
		await frames(90)
		check(bug.life==1-i,"one point per re-aimed shot across the water")
	check(bug.life==0 and game.falls==0,"re-aimed shots can still finish the guard across the water")
	await _finish()
