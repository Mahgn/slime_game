extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_heart_ground.gd
## A vertical ray still hit the old floor while the live cylinder fell through it.
## Run the game's actual walk controller and test the boundary independently.

const COURT := 5.7
const RAYS := 72
var game
var body: CharacterBody3D
var failed := 0
var routes := 0
var samples := 0
var max_height := 0.0
var max_drift := 0.0


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	game = load("res://scenes/return/heart.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	# Isolate floor contacts from attacks, respawn and automatic reunion.
	game.set_physics_process(false)
	game.heart.bulb.collision_layer = 0
	body = game.player
	for frame in 4:
		await physics_frame
	# Recorded W run. Tick 23 used to lose support at (-0.148293, 1.790474).
	await _cross(Vector2(-0.148293, 3.268636), Vector2(-0.148293, -8.5))
	for x: float in [-0.95, 0.0, 0.95]:
		await _cross(Vector2(x, 5.6), Vector2(x, -8.5))
	# Diameters through the shared centre and chords across adjacent faces.
	for i in 18:
		var travel := Vector2.from_angle(PI * i / 18.0)
		for offset: float in [-3.6, 0.0, 3.6]:
			var middle := travel.orthogonal() * offset
			var span := travel * sqrt(COURT * COURT - offset * offset)
			await _cross(middle - span, middle + span)
	print("COURT routes=%d grounded_ticks=%d max_abs_y=%.5f max_drift=%.5f" % [
		routes, samples, max_height, max_drift])
	_boundary()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	for frame in 12:
		await physics_frame
	OS.delay_msec(240)
	for frame in 12:
		await physics_frame
	print("FAILED CHECKS ", failed)
	quit(1 if failed else 0)


func _cross(start: Vector2, finish: Vector2) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	body.position = Vector3(start.x, 0.04, start.y)
	body.velocity = Vector3.ZERO
	for frame in 6:
		await physics_frame
		game._walk(dt)
	var direction := start.direction_to(finish)
	var horizontal := "garden_left" if direction.x < 0 else "garden_right"
	var vertical := "garden_up" if direction.y < 0 else "garden_down"
	if direction.x != 0:
		Input.action_press(horizontal, absf(direction.x))
	if direction.y != 0:
		Input.action_press(vertical, absf(direction.y))
	var reached := false
	var budget := ceili(start.distance_to(finish) / (game.RUN_SPEED * dt)) + 15
	for tick in budget:
		await physics_frame
		game._walk(dt)
		var p := body.position
		max_height = maxf(max_height, absf(p.y))
		if not body.is_on_floor() or body.get_floor_normal().y < 0.98 or absf(p.y) > 0.025:
			break
		samples += 1
		# Measure lateral drift separately from crossing the finish line.
		var remaining := finish - Vector2(p.x, p.z)
		var drift := absf(remaining.cross(direction))
		max_drift = maxf(max_drift, drift)
		if drift > 0.015:
			break
		if remaining.dot(direction) <= 0.0:
			reached = true
			break
	Input.action_release(horizontal)
	Input.action_release(vertical)
	routes += 1
	if not reached:
		failed += 1
		print("FAIL crossing ", start, " -> ", finish, " at ", body.position,
			" floor=", body.is_on_floor(), " normal=", body.get_floor_normal())


func _boundary() -> void:
	# The rim is a faceted ellipse, longer on the side behind the arch.
	var axes := PackedFloat32Array()
	var max_error := 0.0
	for i in RAYS:
		var d := Vector2.from_angle(TAU * i / RAYS)
		var depth := 9.18 if d.y < 0 else 7.72
		var expected := 1.0 / (d / Vector2(7.55, depth)).length()
		var low := COURT
		var high := 10.0
		for step in 13:
			var r := (low + high) * 0.5
			var p := Vector3(d.x * r, 0, d.y * r)
			var hit: Dictionary = game._ray(p + Vector3.UP * 0.10, p + Vector3.DOWN * 0.10, 1)
			if not hit.is_empty() and absf(hit.position.y) < 0.02:
				low = r
			else:
				high = r
		max_error = maxf(max_error, absf(low - expected))
		if absf(low - expected) > 0.10:
			failed += 1
			print("FAIL rim direction=", d, " radius=", low, " expected=", expected)
		if i % (RAYS / 4) == 0:
			axes.append(low)
	print("RIM rays=%d x=[%.3f, %.3f] z=[%.3f, %.3f] max_error=%.4f" % [
		RAYS, -axes[2], axes[0], -axes[3], axes[1], max_error])
