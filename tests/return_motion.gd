extends "res://tests/return_play.gd"
## Measure real input and CharacterBody3D displacement on the level starting island.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(9)
	check(is_equal_approx(game.RUN_SPEED,4.2), "garden running speed")
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
			Vector2(1,1), Vector2(1,-1), Vector2(-1,1), Vector2(-1,-1)]:
		await _measure(dir)
	await _shape()
	await _wall()
	await _leap(2)
	await _leap(30)
	await _air_turn()
	await _finish()


func _place() -> void:
	game.player.position = game.SPAWN
	game.player.velocity = Vector3.ZERO
	await frames(6)


func _press(dir: Vector2) -> void:
	for name in ["garden_right","garden_left","garden_down","garden_up"]:
		Input.action_release(name)
	if dir.x != 0:
		Input.action_press("garden_right" if dir.x > 0 else "garden_left")
	if dir.y != 0:
		Input.action_press("garden_down" if dir.y > 0 else "garden_up")


func _measure(dir: Vector2) -> void:
	await _place()
	var body: CharacterBody3D = game.player
	var start := body.position
	var axis := Vector3(dir.x,0,dir.y).normalized()
	var first := 0.0
	var full := 0
	_press(dir)
	for tick in range(1,11):
		await frames(1)
		if tick == 1:
			first = body.velocity.dot(axis)
		if full == 0 and body.velocity.dot(axis) >= game.RUN_SPEED-0.001:
			full = tick
	var screen: Vector2 = game.eye.unproject_position(body.position) - game.eye.unproject_position(start)
	check(screen.x*dir.x >= 0 and screen.y*dir.y >= 0 and body.velocity.is_equal_approx(axis*game.RUN_SPEED),
		"screen direction and speed " + str(dir))
	var stop := 0
	var release := body.position
	_press(Vector2.ZERO)
	for tick in range(1,9):
		await frames(1)
		if stop == 0 and body.velocity.is_zero_approx():
			stop = tick
	var slide := release.distance_to(body.position)
	await _place()
	_press(dir)
	await frames(10)
	var turn := body.position
	_press(-dir)
	var drift := 0.0
	var reverse := 0
	for tick in range(1,12):
		await frames(1)
		drift = maxf(drift, (body.position-turn).dot(axis))
		if reverse == 0 and body.velocity.dot(axis) < 0:
			reverse = tick
	print("MOTION ",dir," first=%.4f full=%d stop=%d slide=%.5f reverse=%d drift=%.5f" % [
		first, full, stop, slide, reverse, drift])
	check(first > 0.99 and first < 1.01 and full == 6 and stop == 3 and slide < 0.055
			and reverse == 3 and drift < 0.043, "response at 60 Hz " + str(dir))
	check(body.velocity.is_equal_approx(-axis*game.RUN_SPEED) and body.is_on_floor(), "grounded reversal " + str(dir))
	_press(Vector2.ZERO)


func _shape() -> void:
	await _place()
	var hero = game.slime
	var body: CharacterBody3D = game.player
	var start := body.position
	_press(Vector2.RIGHT)
	await frames(1)
	_press(Vector2.ZERO)
	await frames(6)
	var tap := body.position.x-start.x
	print("TAP ",tap)
	check(tap > 0.015 and tap < 0.020 and body.velocity.is_zero_approx(), "one tick fine positioning")
	_press(Vector2.RIGHT)
	await frames(15)
	check(hero.foot_offset().x < -0.05 and hero._lean.x > 0.08, "contact patch trails crown")
	var moving: Vector3 = hero._gel.get_shader_parameter("slosh")
	check(moving.length() > 0.06 and moving.length() <= 0.381, "moving gel trails inside its shell")
	_press(Vector2.LEFT)
	await frames(3)
	check(body.velocity.x < 0.0 and hero._lean.x > 0.05, "crown keeps momentum across reversal")
	var pose: Transform3D = hero._body.transform
	var leaf: Transform3D = hero._spring.transform
	var tip: Transform3D = hero._blade.transform
	var liquid: Vector3 = hero._gel.get_shader_parameter("slosh")
	var eyes: Vector4 = hero._gel.get_shader_parameter("expression")
	var time: float = hero._gel.get_shader_parameter("pulse")
	var tail: Vector3 = hero.foot_offset()
	var pos := body.position
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(9)
	check(paused and body.position == pos and hero._body.transform == pose
			and hero._spring.transform == leaf and hero.foot_offset() == tail, "pause freezes motion")
	check(hero._blade.transform == tip and hero._gel.get_shader_parameter("expression") == eyes
			and hero._gel.get_shader_parameter("pulse") == time
			and hero._gel.get_shader_parameter("slosh") == liquid, "pause freezes leaf, eyes and gel")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(11)
	check(hero._lean.x < -0.05 and hero.foot_offset().x > 0.04, "soft shape follows new direction")
	check(hero._flow.x > 0.06, "liquid swings across on reversal")
	_press(Vector2.ZERO)
	await frames(35)
	print("RESIDUAL ", hero._flow)
	check(hero._flow.length() < 0.06, "liquid settles after stopping")
	check(absf(hero._lean.x) < 0.035 and hero.foot_offset().length() < 0.005
			and hero._body.position.y == 0.0, "settles without hopping")
	check(body.basis == Basis.IDENTITY and is_equal_approx(hero._body.basis.determinant(),1.0),
			"stable collider and volume-preserving body transform")


func _wall() -> void:
	await _place()
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	block.add_child(shape)
	block.position = game.SPAWN + Vector3(1.42,0.5,0)
	game.add_child(block)
	_press(Vector2.RIGHT)
	await frames(25)
	var start: Vector3 = game.player.position
	var phase: float = game.slime._crawl
	await frames(15)
	check(game.player.is_on_wall() and start.distance_to(game.player.position)<0.002
			and absf(game.slime._crawl-phase)<0.01 and game.slime.foot_offset().length()<0.005,
			"holding against a wall stops crawl")
	_press(Vector2.ZERO)
	block.queue_free()
	await frames(3)


func _air_turn() -> void:
	await _place()
	var body: CharacterBody3D = game.player
	_press(Vector2.RIGHT)
	Input.action_press("garden_jump")
	await frames(12)
	Input.action_release("garden_jump")
	await frames(2)
	check(not body.is_on_floor() and is_equal_approx(body.velocity.x,game.RUN_SPEED), "running takeoff")
	var start := body.position.x
	var drift := 0.0
	var reverse := 0
	_press(Vector2.LEFT)
	for tick in range(1,17):
		await frames(1)
		drift = maxf(drift, body.position.x - start)
		if reverse == 0 and body.velocity.x < 0:
			reverse = tick
	print("AIR reverse=%d drift=%.5f" % [reverse,drift])
	check(not body.is_on_floor() and reverse == 12 and absf(drift-0.34)<0.005, "controlled reversal in flight")
	_press(Vector2.ZERO)
	await frames(35)
	check(body.is_on_floor() and body.velocity.is_zero_approx(), "air correction settles on landing")


func _leap(hold: int) -> void:
	await _place()
	var body: CharacterBody3D = game.player
	var hero = game.slime
	var floor_y := body.position.y
	Input.action_press("garden_jump")
	await frames(hold)
	check(body.is_on_floor() and game.charge > 0, "holding stays grounded")
	var focus: Vector4 = hero._gel.get_shader_parameter("expression")
	check(focus.z > 0 and is_zero_approx(focus.w), "charging changes the expression")
	var fold: float = hero._fold
	Input.action_release("garden_jump")
	# action_release in physics_frame becomes just_released next tick.
	await frames(2)
	var takeoff := body.velocity.y
	check(takeoff > 6 and hero._body.basis.y.y > 1.12, "stretch on release")
	check(hero._flow.y < -0.02, "liquid lags behind takeoff")
	var lift: Vector4 = hero._gel.get_shader_parameter("expression")
	check(lift.w > 0.9 and not is_equal_approx(hero._fold, fold), "eyes and tip follow takeoff")
	var peak := body.position.y
	var min_shadow := 1.0
	for tick in range(75):
		await frames(1)
		peak = maxf(peak,body.position.y)
		min_shadow = minf(min_shadow,game.shade.scale.x)
		if body.is_on_floor():
			break
	var height := peak-floor_y
	var landing: float = hero._body.basis.y.y
	print("JUMP hold=",hold," takeoff=",takeoff," height=",height," landing=",landing)
	check(absf(height-(2.303 if hold >= 28 else 0.959)) < 0.025, "jump height preserved")
	check(body.is_on_floor() and min_shadow < 0.85 and landing < 0.81
			and game.shade.scale.x > 1.10, "landing spreads over its shadow")
	await frames(7)
	check(hero._body.basis.y.y > 1.025, "damped rebound")
	check(hero._flow.y < -0.08, "liquid pools on landing")
	await frames(25)
	check(body.is_on_floor() and absf(hero._body.basis.y.y-1.0)<0.04, "no double bounce")
