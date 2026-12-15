extends "res://tests/return_play.gd"
## Reproduce the two early perches from which a stationary player can fire.
## Stage the shooter, then use controls and real projectile collisions only.

func _stage(scene: String, point: Vector3) -> void:
	if game:
		game.queue_free()
		await frames(5)
	game = load("res://scenes/return/" + scene + ".tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.acid = true
	if scene=="ascent":
		game.battled = true
		game.moving = true
		for gate in game.gates.duplicate():
			game._dissolve(gate,gate.position)
		game._damage(game.bugs[0],game.bugs[0].life)
	game.player.position = point
	game.target = point
	await frames(65 if scene=="ascent" else 5)
	check(game.player.is_on_floor(), "grounded at " + str(game.player.position))


func _acid(point: Vector3, down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = down
	button.button_mask = MOUSE_BUTTON_MASK_RIGHT if down else 0
	button.position = game.eye.unproject_position(point + game.OFFSET)
	button.global_position = button.position
	if down:
		check(root.get_visible_rect().has_point(button.position), "aim inside viewport")
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	if down:
		aim(point)
		check(Input.is_action_pressed("garden_acid"), "right click uses acid")


func _from_bridge() -> void:
	await _stage("ascent", Vector3(11.6, 0.03, -2.94))
	var enemy = game.bugs[1]
	var post: Vector3 = enemy.post
	var moved := 0.0
	var replied := false
	await snap("terrace_below")
	for volley in 2:
		Input.action_press("garden_jump")
		await frames(32)
		Input.action_release("garden_jump")
		await frames(10)
		_acid(post, true)
		await frames(2)
		_acid(post, false)
		for i in 52:
			await physics_frame
			moved = maxf(moved, post.distance_to(enemy.body.position))
			for shot in game.bolts:
				if shot.shooter==enemy.body:
					replied = true
		print("BRIDGE volley=", volley + 1, " hp=", enemy.life, " move=", moved,
				" alert=", enemy.alert, " hero=", game.player.position)
		if volley==0:
			await snap("terrace_sidestepped")
			check(enemy.life==2, "jump shot hits the terrace for one damage")
			check(enemy.alert>0 and moved>0.6, "sidesteps before the next jump from cover")
	check(enemy.life==2 and game.health==game.HEARTS and game.falls==0,
			"repeated shots along the same line miss, the stone rim protects the lower bank")
	check(replied,"a second peek draws an actual shot even when the shooter ducks after lock")
	for tick in 255:
		await physics_frame
		if not enemy.engaged and enemy.alert<=0 and enemy.body.position.is_equal_approx(post):
			break
	check(not enemy.engaged and enemy.alert<=0 and enemy.body.position.is_equal_approx(post),
			"returns to post when the shooter stays out of sight")


func _barrage(enemy, label: String) -> void:
	var origin: Vector3 = enemy.body.position
	var distance: float = game.player.position.distance_to(origin)
	var moved := 0.0
	var answered := false
	var alerted := false
	_acid(origin, true)
	for i in 207:
		await physics_frame
		alerted = alerted or enemy.alert>0
		if not answered and enemy.cast>0:
			answered = true
			await snap(label.to_lower()+"_reply")
		moved = maxf(moved, origin.distance_to(enemy.body.position))
	_acid(origin, false)
	print(label, " range=", distance, " hp=", enemy.life, " alert=", alerted,
			" move=", moved, " fired=", answered, " hero_hp=", game.health)
	check(alerted and moved>0.65 and answered, label+" moves and fires under sustained attack")
	check(game.health<game.HEARTS and game.falls==0, label+" can hit the stationary shooter")
	if label=="LEAF":
		check(enemy.life==2,"the guard keeps clear of repeated shots on the original line")


func _test() -> void:
	await _from_bridge()
	await _stage("ascent", Vector3(6.52, 1.39, -6.68))
	await frames(24)
	await _barrage(game.bugs[1], "TERRACE")
	await _stage("crossing", Vector3(-0.74, 0.03, 4.3))
	await frames(60)
	_acid(game.path.BUDS[0], true)
	await frames(2)
	_acid(game.path.BUDS[0], false)
	await frames(90)
	check(game.path.lilies[0].opened, "acid opens first leaf")
	game.player.position = Vector3(1.95, 0.03, 4.3)
	await frames(60)
	check(game.player.is_on_floor() and not game.bank_guard.engaged, "first leaf outside passive range")
	await _barrage(game.bank_guard, "LEAF")
	await _finish()
