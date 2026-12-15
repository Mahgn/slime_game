extends "res://tests/return_encounters.gd"
## Observe real patrols and then enter both guardians' ranges at the same time.
const Bug = preload("res://scripts/return/beetle_enemy.gd")

func _grounded(bug: Bug) -> bool:
	for side in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var foot: Vector3 = bug.body.position + side * 0.63
		if game._ray(foot + Vector3.UP*0.12, foot - Vector3.UP*0.12, 1).is_empty():
			return false
	return true

func _observe(walker: Bug, watcher: Bug) -> void:
	var farthest := 0.0
	var last := walker.body.position
	var heading := watcher.dir
	var turns := 0.0
	var pauses := 0
	var planted := true
	var quiet := true
	var safe := true
	var paused_once := false
	for tick in 420:
		await physics_frame
		var position := walker.body.position
		farthest = maxf(farthest, position.distance_to(walker.post))
		turns = maxf(turns, heading.angle_to(watcher.dir))
		planted = planted and watcher.body.position == watcher.post
		quiet = quiet and not walker.engaged and not watcher.engaged and game.bolts.is_empty()
		if tick%5 == 0:
			safe = safe and _grounded(walker) and walker.shade.position.is_equal_approx(position + Vector3.UP*0.021)
		if position == last and farthest > 0.25 and walker.model.browse > 0.5:
			pauses += 1
		elif not paused_once and position.distance_to(last) > 0.005:
			var facing := watcher.dir
			paused = true
			await frames(9)
			check(position == walker.body.position and watcher.dir == facing, "pause freezes scouting and patrol")
			paused = false
			paused_once = true
		last = position
	print("PATROL kind=", walker.kind, " range=", farthest, " angle=", turns, " resting frames=", pauses)
	check(paused_once and farthest>0.6 and pauses>12 and safe, "patrol walks, stops and inspects supported ground")
	check(planted and turns>0.65 and quiet, "stationary watcher looks around without attacking")

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(10)
	await _observe(game.bugs[1],game.bugs[0])
	check(is_instance_valid(game.bridge_roots),"the opening stays intact during patrol")
	game.acid = true
	game.battled = true
	game.skills.core = true
	_stage_zone(2)
	await _stand(Vector3(7,0,-26),25)
	var shell: Bug = zone.patrol[2]
	var bloom: Bug = zone.patrol[3]
	await _observe(shell,bloom)
	await _stand(Vector3(23,0,-28),1)
	var first := -1
	var second := -1
	var line := Vector3.ZERO
	var lead := 0.0
	var held := true
	Input.action_press("garden_right")
	for tick in 78:
		await physics_frame
		if shell.wind>0 and first<0:
			first = tick
		if bloom.wind>0:
			if second<0:
				second = tick
				line = bloom.dir
				var direct: Vector3 = (game.player.position-bloom.post).slide(Vector3.UP)
				lead = direct.cross(line).length()
				Input.action_release("garden_right")
				Input.action_press("garden_left")
			held = held and line == bloom.dir
	Input.action_release("garden_right")
	Input.action_release("garden_left")
	print("WARNINGS shell=",first," bloom=",second," lead=",lead)
	check(first>=0 and second-first>=29,"paired warnings are staggered")
	check(second>=0 and lead>0.15 and lead<0.75,"the bloom anticipates a moving target at the start of its warning")
	check(held and game.falls==0,"the bloom holds its line when the slime reverses")
	await _finish()
