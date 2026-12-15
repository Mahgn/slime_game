extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_flight.gd

const Fireflies = preload("res://scripts/return/fireflies.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	var guide: Fireflies
	for node in game.world.get_children():
		if node is Fireflies:
			guide = node
			break
	if not guide:
		print("FAIL no fireflies in the first garden")
		quit(1)
		return
	var mat := guide.material_override as ShaderMaterial
	var stone: ShaderMaterial = game.world.stone
	var home := guide.global_position
	var root_pos := home - Vector3.UP * Fireflies.HEIGHT
	game.player.global_position = root_pos - Vector3.RIGHT * 0.8
	for i in 30:
		await process_frame
	var away: Vector3 = mat.get_shader_parameter("flight")
	var left: Vector3 = mat.get_shader_parameter("left_flight")
	var right: Vector3 = mat.get_shader_parameter("right_flight")
	_check(away.x > 1.15 and away.y > 0.4,"guide flies up and away from the player")
	_check(left.distance_to(right) > 1.2 and left.distance_to(away) > 0.65
		and right.distance_to(away) > 0.65,"three separate flight paths")
	var expected := Vector4(home.x,home.z,away.x,away.z)
	_check(stone.get_shader_parameter("flights").has(expected),"moving reflection follows the guide")
	paused = true
	game.player.global_position = root_pos + Vector3.RIGHT * 5.0
	for i in 10:
		await process_frame
	_check(mat.get_shader_parameter("flight") == away and mat.get_shader_parameter("left_flight") == left
		and mat.get_shader_parameter("right_flight") == right,"pause freezes scattering")
	guide.hide()
	paused = false
	for i in 10:
		await process_frame
	_check(mat.get_shader_parameter("flight") == away,"hidden guide stays still")
	guide.show()
	for i in 18:
		await process_frame
	var drift: Vector3 = mat.get_shader_parameter("flight")
	_check(drift.length() < away.length() and drift.length() > 0.35,"gradual return after leaving")
	for i in 234:
		await process_frame
	_check(mat.get_shader_parameter("flight") == Vector3.ZERO
		and mat.get_shader_parameter("left_flight") == Vector3.ZERO
		and mat.get_shader_parameter("right_flight") == Vector3.ZERO,"whole group returns to its roost")
	_check(not stone.get_meta(&"flight_paths",{}).has(guide.get_instance_id()),"reflection settles")
	game.player.global_position = root_pos + Vector3.RIGHT * 0.8
	for i in 75:
		await process_frame
	var opposite: Vector3 = mat.get_shader_parameter("flight")
	_check(opposite.x < -1.15,"new approach from the other side, no return onto stationary player")
	var last := opposite
	var longest := 0.0
	for i in 54:
		game.player.global_position.x -= game.RUN_SPEED / 60.0
		await process_frame
		var next: Vector3 = mat.get_shader_parameter("flight")
		longest = maxf(longest,next.distance_to(last))
		last = next
	_check(longest < 0.19,"no sudden reversal as the player runs under a guide")
	_check(guide.global_position == home,"roost remains fixed")
	print("away=",away," returning=",drift," opposite=",opposite," max_step=",longest)
	game._stop_effects()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	for i in 5:
		await process_frame
	# The fixed-step test can finish before the audio mixer releases its streams.
	OS.delay_msec(210)
	for i in 8:
		await process_frame
	print("FAILED CHECKS ",failures)
	quit(0 if failures == 0 else 1)
