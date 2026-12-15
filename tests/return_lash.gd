extends "res://tests/return_play.gd"
## Real input and the real camera. Each snap includes the next physics step.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(32)
	if not is_instance_valid(game.get("player")):
		quit(2)
		return
	var bug = game.bugs[0]
	bug.delay = 45.0
	var shots := {"east":Vector3.RIGHT, "north":Vector3.FORWARD, "south":Vector3.BACK,
			"west":Vector3.LEFT, "diagonal":Vector3(1,0,1).normalized()}
	for label: String in shots:
		game.mouse_active = false
		game.facing = shots[label]
		game.acid = label == "diagonal"
		Input.action_press("garden_whip")
		await frames(3)
		Input.action_release("garden_whip")
		if label == "east":
			await snap(label+"_windup")
		await frames(3)
		await snap(label+"_stretch")
		check(is_instance_valid(game.fx.lash) and game.impact<=0,"whip at full length "+label)
		var tip: Vector3 = game.fx._gel.get_shader_parameter("tip")
		var end: Vector3 = game.fx.lash.position + tip
		check(end.distance_to(game.fx._goal)<0.001 and game.fx.lash.position.distance_to(game.player.position)<0.39,
				"anchored from lower flank to actual strike "+label)
		check(game.fx._gel.get_shader_parameter("acid")==game.acid,"matches slime "+label)
		await frames(6)
		await snap(label+"_return")
		var pulled: Vector3 = game.fx._gel.get_shader_parameter("tip")
		check(pulled.length()<tip.length()*0.8,"recoil "+label)
		await frames(22)
		check(game.fx.lash==null,"whip withdrawn "+label)
	game.acid = false
	game.player.position = bug.body.position + Vector3(-2.51, 0.04, 0)
	await frames(35)
	game.facing = game.player.position.direction_to(bug.body.position).slide(Vector3.UP).normalized()
	Input.action_press("garden_whip")
	await frames(6)
	Input.action_release("garden_whip")
	await snap("hit")
	check(bug.life==2,"damage on contact")
	var point: Vector3 = game.fx._goal
	check(game.fx._gel.get_shader_parameter("squash")>0.99,"tip flattens at contact")
	Input.action_press("garden_down")
	await frames(3)
	Input.action_release("garden_down")
	var hold: Vector3 = game.fx._gel.get_shader_parameter("tip")
	check((game.fx.lash.position+hold).distance_to(point)<0.001,"contact stays anchored while moving")
	await frames(3)
	await snap("peel")
	await frames(23)
	check(bug.life==2 and game.fx.lash==null,"single hit, full withdrawal")
	await _finish()
