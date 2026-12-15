extends "res://tests/return_play.gd"
## Full charge from rest, with no directional input before release.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(9)
	check(Engine.physics_ticks_per_second == 60, "gap checks at 60 Hz")
	# Front edges of the bridges and islands in scripts/return/islands.gd.
	for setback: float in [0.45, 0.90]:
		await _cross("up", Vector3.FORWARD, Vector3(10.60,0,-3.35),
			Vector3(10.60,1.36,-4.70), setback)
		await _cross("left", Vector3.LEFT, Vector3(5.28,1.36,-6.68),
			Vector3(4.00,2.90,-6.68), setback)
	await _finish()


func _cross(direction: String, axis: Vector3, edge: Vector3, target: Vector3, setback: float) -> void:
	var body: CharacterBody3D = game.player
	var label := "%s from %.2f m" % [direction, setback]
	var action := "garden_" + direction
	var start := edge - axis * setback
	var falls: int = game.falls
	body.position = start + Vector3.UP * 0.04
	body.velocity = Vector3.ZERO
	await frames(6)
	Input.action_press("garden_jump")
	await frames(34)
	check(body.is_on_floor() and body.position.distance_to(start) < 0.01
			and body.velocity.is_zero_approx() and is_equal_approx(game.charge,1.0),
			"stationary full charge " + label)
	Input.action_release("garden_jump")
	Input.action_press(action)
	var takeoff := 0
	var landing := 0
	var peak := body.position.y
	for tick in range(1,76):
		await frames(1)
		peak = maxf(peak,body.position.y)
		if takeoff == 0 and not body.is_on_floor() and body.velocity.y > 0.0:
			takeoff = tick
		elif takeoff > 0 and body.is_on_floor():
			landing = tick
			break
	Input.action_release(action)
	var travel := (body.position-start).dot(axis)
	var depth := (body.position-target).dot(axis)
	# The player's cylinder has a 0.39 m radius. Measure beyond its trailing edge.
	var clearance := depth - 0.39
	print("GAP ",label," takeoff=",takeoff," landing=",landing," pos=",body.position,
		" travel=%.4f rise=%.4f depth=%.4f clearance=%.4f" % [travel,peak-start.y,depth,clearance])
	check(takeoff in [1,2] and peak > target.y, "takeoff and apex " + label)
	check(landing > takeoff and game.falls == falls and absf(body.position.y-target.y) < 0.01
			and (body.position-target).slide(Vector3.UP).slide(axis).length() < 0.01
			and clearance >= 0.10, "first landing fully supported " + label)
