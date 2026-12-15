extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_fx.gd
var game
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _ticks(2)
	if game.get("player") == null:
		quit(2)
		return
	var bug = game.bugs[0]
	bug.delay = 30.0
	game.player.position = bug.body.position + Vector3(-1.9, 0.04, 0)
	await _ticks(14)
	game.mouse_active = false
	game.facing = Vector3.RIGHT
	var hp: int = bug.life
	# Only the fixed tick crossing 110 ms may register damage.
	var before := ceili(0.11 * Engine.physics_ticks_per_second) - 1
	Input.action_press("garden_whip")
	await _ticks(before)
	Input.action_release("garden_whip")
	_check(is_instance_valid(game.fx.lash) and bug.life == hp, "windup has no damage")
	await _ticks(1)
	_check(bug.life == hp - 1 and game.impact <= 0, "whip hits at 110 ms")
	await _ticks(25)
	_check(bug.life == hp - 1 and game.fx.lash == null, "one hit per swing, lash expires")
	game.facing = Vector3.LEFT
	Input.action_press("garden_whip")
	await _ticks(2)
	Input.action_release("garden_whip")
	_check(is_instance_valid(game.fx.lash), "miss still starts a swing")
	await _ticks(30)
	_check(bug.life == hp - 1, "swing facing away misses")

	game._damage(bug, bug.life)
	Input.action_press("garden_absorb")
	await _ticks(10)
	var stream = game.fx.stream
	var sip: float = game.sip
	var stream_age: float = stream.age if is_instance_valid(stream) else -1.0
	_check(is_instance_valid(stream) and sip > 0 and sip < 1, "absorption started")
	paused = true
	await _ticks(12)
	_check(game.sip == sip and is_instance_valid(stream) and game.fx.stream == stream
			and stream.age == stream_age, "absorption paused")
	paused = false
	Input.action_release("garden_absorb")
	await _ticks(3)
	_check(game.sip == 0 and not game.acid and game.fx.stream == null
			and not is_instance_valid(stream), "interrupt removes absorption stream")
	await _flight()
	await _respawn()
	await _last_hit()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await _ticks(12)
	OS.delay_msec(210)
	await _ticks(8)
	print("RETURN_FX FAILED CHECKS ", failed)
	quit(failed)

func _materials(body: StaticBody3D) -> Array:
	var mesh := body.find_child("Amber Thicket", true, false) as MeshInstance3D
	var layers := []
	for i in mesh.mesh.get_surface_count():
		layers.append(mesh.get_active_material(i))
	return layers

func _progress(layers: Array) -> float:
	var value := -1.0
	for layer in layers:
		if not layer is ShaderMaterial:
			return -1.0
		var p = layer.get_shader_parameter("progress")
		if p == null or (value >= 0 and value != p):
			return -1.0
		value = p
	return value

func _flight() -> void:
	var gate = game.gates[0]
	var other = game.gates[1]
	var untouched := _materials(other)
	game._fire(game.player, Vector3.LEFT)
	var bolt = game.bolts[0].node
	await _ticks(5)
	var pos: Vector3 = bolt.position
	var age: float = bolt.age
	paused = true
	await _ticks(10)
	_check(age > 0 and is_instance_valid(bolt) and bolt.position == pos and bolt.age == age, "flight paused")
	paused = false
	await _ticks(14)
	_check(game.bolts.is_empty() and not is_instance_valid(bolt), "impact removes projectile")
	_check(game.gates.size() == 1 and is_instance_valid(gate) and gate.collision_layer == 0, "gate opens on impact")
	if not is_instance_valid(gate):
		return
	var layers := _materials(gate)
	var progress := _progress(layers)
	_check(progress > 0 and progress < 1, "gate partially dissolved")
	paused = true
	await _ticks(30)
	_check(is_instance_valid(gate) and _progress(layers) == progress, "all surfaces paused together")
	paused = false
	await _ticks(5)
	_check(is_instance_valid(gate) and _progress(layers) > progress, "dissolve resumes")
	await _ticks(24)
	_check(not is_instance_valid(gate), "dissolved gate freed")
	_check(other in game.gates and other.collision_layer != 0 and _materials(other) == untouched,
			"neighbour retains collision and materials")

func _respawn() -> void:
	Input.action_press("garden_whip")
	await _ticks(1)
	Input.action_release("garden_whip")
	Input.action_press("garden_absorb")
	await _ticks(2)
	Input.action_release("garden_absorb")
	game._fire(game.player, Vector3.LEFT)
	var previous: Array = game.fx.get_children()
	_check(is_instance_valid(game.fx.lash) and is_instance_valid(game.fx.stream)
			and not game.bolts.is_empty(), "combat effects active before return")
	game._return(false)
	await _ticks(3)
	_check(game.fx.lash == null and game.fx.stream == null and game.bolts.is_empty()
			and previous.all(func(node): return not is_instance_valid(node)), "return clears prior effects")

func _last_hit() -> void:
	game.acid = true
	var last = game.bugs[1]
	game._damage(last, last.life)
	await _ticks(12)
	var size: Vector3 = last.model.scale
	_check(last.body.collision_layer == 0 and last.eaten and last.body.visible
			and size.x < 1 and size.x > 0, "last beetle collapses after losing collision")
	paused = true
	await _ticks(15)
	_check(last.model.scale == size and last.body.visible, "last collapse paused")
	paused = false
	await _ticks(16)
	_check(not last.body.visible and not last.shade.visible, "last beetle and shadow gone")
