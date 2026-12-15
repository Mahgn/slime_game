extends "res://tests/return_motion.gd"
## Check the rendered body's local +Z, independently of weapon aim and collider.

func _test() -> void:
	if mode == "facing":
		root.mode = Window.MODE_WINDOWED
		root.unresizable = true
		root.size = Vector2i(1280,720)
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	await _walk_facing(Vector2.UP, "north")
	await _walk_facing(Vector2.DOWN, "south")
	await _walk_facing(Vector2.LEFT, "west")
	await _walk_facing(Vector2.RIGHT, "east")
	await _walk_facing(Vector2(1,-1), "diagonal")
	await _jump_facing()
	await _attack_facing("garden_whip", Vector3.FORWARD, "whip")
	game.acid = true
	await _attack_facing("garden_acid", Vector3.LEFT, "spit")
	check(game.falls == 0 and game.player.basis == Basis.IDENTITY, "stable physics root")
	await _finish()


func _gaze() -> Vector3:
	return game.slime._body.basis.z.slide(Vector3.UP).normalized()


func _walk_facing(dir: Vector2, label: String) -> void:
	await _place()
	var heading := Vector3(dir.x,0,dir.y).normalized()
	# Leave the cursor behind the moving hero, as after a real mouse motion.
	aim(game.player.position - heading * 1.65)
	_press(dir)
	await frames(24)
	check(game.mouse_active and game.facing.dot(heading) < -0.8, label + " aim stays behind")
	check(game.player.velocity.dot(heading) > 4.0 and _gaze().dot(heading) > 0.97,
			label + " body looks along travel " + str(_gaze()))
	await snap(label)
	_press(Vector2.ZERO)
	await frames(32)
	check(game.player.velocity.is_zero_approx() and _gaze().dot(heading) > 0.97,
			label + " resting direction retained")


func _jump_facing() -> void:
	await _place()
	aim(game.player.position + Vector3.BACK * 1.65)
	Input.action_press("garden_jump")
	await frames(12)
	_press(Vector2.UP)
	await frames(6)
	Input.action_release("garden_jump")
	await frames(21)
	check(not game.player.is_on_floor() and game.player.velocity.z < -4.0
			and _gaze().dot(Vector3.FORWARD) > 0.97, "jump faces away from camera")
	await snap("jump")
	_press(Vector2.ZERO)
	await frames(45)
	check(game.player.is_on_floor() and _gaze().dot(Vector3.FORWARD) > 0.97, "landing holds gaze")


func _attack_facing(action: String, target: Vector3, label: String) -> void:
	await _place()
	_press(Vector2.RIGHT)
	await frames(24)
	aim(game.player.position + target * 2.4)
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	if action == "garden_whip":
		var pose: Basis = game.slime._body.basis
		key(KEY_ESCAPE,true)
		key(KEY_ESCAPE,false)
		await frames(9)
		check(paused and game.slime._body.basis == pose, "pause freezes turn during lash")
		key(KEY_ESCAPE,true)
		key(KEY_ESCAPE,false)
		_press(Vector2.RIGHT)
	await frames(6)
	var attack_dir := Vector3.ZERO
	if action == "garden_whip":
		attack_dir = game.swipe
	else:
		for bolt in game.bolts:
			if bolt.shooter == game.player:
				attack_dir = bolt.velocity.normalized()
	check(game.cast > 0 and attack_dir.dot(target) > 0.97, label + " aimed at cursor")
	check(game.player.velocity.x > 4.0 and _gaze().dot(attack_dir) > 0.87,
			label + " moving right while facing attack " + str(_gaze()))
	await snap(label)
	await frames(26)
	check(game.cast == 0 and game.player.velocity.x > 4.0 and _gaze().dot(Vector3.RIGHT) > 0.97,
			label + " turns back to travel")
	_press(Vector2.ZERO)
