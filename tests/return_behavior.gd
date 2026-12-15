extends "res://tests/return_play.gd"
## Staged encounters on the real islands. Time, movement and shots run in physics.
const Bug = preload("res://scripts/return/beetle_enemy.gd")


func _place(p: Vector3) -> void:
	game.player.position = p
	game.player.velocity = Vector3.ZERO
	game.knock = Vector3.ZERO


func _wait_wind(b: Bug, target: float) -> void:
	for i in 180:
		if b.wind >= target:
			return
		await frames(1)
	check(false, "charge reached %.2f" % target)


func _lifted(b: Bug) -> int:
	var count := 0
	for shin in b.model._shins:
		if (shin.transform * Vector3.UP).y > 0.04:
			count += 1
	return count


func _supported(b: Bug) -> bool:
	for side in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var foot: Vector3 = b.body.position + side * 0.63
		if game._ray(foot + Vector3.UP * 0.1, foot - Vector3.UP * 0.1, 1).is_empty():
			return false
	return true


func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(6)
	var first: Bug = game.bugs[0]
	var second: Bug = game.bugs[1]
	check(not first.engaged and not second.engaged, "spawn safe")
	_place(Vector3(5, 0.02, 4.3))
	await _wait_wind(first, Bug.LOCK)
	check(first.dir.is_equal_approx(Vector3.LEFT) and not second.engaged, "direct opening aim, terrace idle")
	for i in 90:
		if not is_instance_valid(game.bridge_roots):
			break
		await frames(1)
	check(not is_instance_valid(game.bridge_roots) and first.body.position == first.post,
			"first shot opens roots before advance")
	await frames(49)
	var point := first.body.position
	check(point.x < first.post.x - 0.7 and point.z > first.post.z + 0.5 and _supported(first),
			"bridge beetle physically advances diagonally on solid ground")
	check(first.shade.position.is_equal_approx(point + Vector3.UP * 0.021) and
			first.glint.position.is_equal_approx(point + Vector3.UP * 0.42), "shadow and glint track collider")
	_place(point + Vector3.LEFT * 1.8)
	await _wait_wind(first, Bug.LOCK)
	check(first.body.position == point and first.dir.dot(Vector3.LEFT) > 0.999, "stays planted and aims at rest")
	await frames(36)
	check(game.health == game.HEARTS - 1 and first.body.position == point, "stationary hero hit, recovery window")
	await frames(38)
	check(first.body.position.x > point.x + 0.6, "backs away at close range")
	game._damage(first, 3)
	var remains := first.body.position
	await frames(15)
	check(first.body.position == remains and not first.engaged and first.body.collision_layer == 0
			and first.glint.visible, "defeat leaves absorbable remains at last position")
	_place(game.SPAWN)
	await frames(90)
	_place(Vector3(10.47, 1.37, -6.25))
	await frames(12)
	point = second.body.position
	var shin := second.model._shins[0].transform
	paused = true
	await frames(8)
	check(second.body.position == point and second.model._shins[0].transform == shin and point != second.post,
			"pause freezes a moving beetle and its legs")
	paused = false
	var ground := true
	var tripod := false
	var stable := true
	for i in 90:
		if second.wind > 0.0:
			break
		await frames(1)
		ground = ground and _supported(second)
		var count := _lifted(second)
		tripod = tripod or count == 3
		stable = stable and count <= 3
	print("Terrace flank ",second.body.position-second.post," supported=",ground)
	check(ground and second.body.position.x < second.post.x - 1.5, "terrace beetle sidesteps with floor support")
	check(tripod and stable, "alternating tripod retains at least three grounded feet")
	await _wait_wind(second, 0.4)
	point = second.body.position
	Input.action_press("garden_right")
	await _wait_wind(second, Bug.LOCK)
	Input.action_release("garden_right")
	var locked := second.dir
	var direct: Vector3 = (game.player.position - point).slide(Vector3.UP).normalized()
	check(locked.x > direct.x + 0.1 and locked.angle_to(direct) <= atan(0.35) + 0.001, "bounded lateral lead")
	Input.action_press("garden_left")
	await frames(8)
	check(second.body.position == point and _lifted(second) == 0 and second.model._focus > 0.99
			and second.model._body.basis.z.dot(locked) > 0.999, "braced pose faces fixed firing line")
	check(second.dir == locked and second.wind > 0, "no tracking after lock")
	await frames(11)
	Input.action_release("garden_left")
	check(game.bolts.size() == 1 and game.bolts[0].velocity.normalized().dot(locked) > 0.9999,
			"shot follows locked vector after reversal")
	await frames(16)
	check(point == second.body.position, "terrace beetle pauses after spit")
	await frames(25)
	check(game.health == game.HEARTS - 1 and game.falls == 0, "reversing at lock evades shot")
	check(second.body.position.x > point.x + 0.42, "switches flank after shot")
	game._damage(second, 1)
	point = second.body.position
	await frames(15)
	check(second.body.position == point and second.life == 2, "whip hit interrupts sidestep")
	await _wait_wind(second, 0.45)
	check(is_instance_valid(second.inhale), "warning plays during charge")
	_place(Vector3(14.55, 1.37, -9.65))
	await frames(2)
	check(second.in_range(game.player.position) and not second.engaged and second.wind == 0.0
			and second.inhale == null, "tower breaks line of sight and cancels warning")
	_place(game.SPAWN)
	await frames(90)
	check(second.post.is_equal_approx(second.body.position) and game.bolts.is_empty(), "returns home without firing")
	_place(Vector3(10.47, 1.37, -6.25))
	await frames(17)
	point = second.body.position
	game._return(false)
	await frames(55)
	check(second.body.position == point and point != second.post and second.wind == 0.0 and game.bolts.is_empty()
			and game.invulnerable > 0 and second.delay > 0, "checkpoint clears movement and gives breathing room")
	await _wait_wind(second, 0.2)
	_place(point + Vector3.UP * 1.2)
	await frames(61)
	check(second.wind == 0.0 and second.inhale == null and game.bolts.is_empty(),
			"no stationary projectiles when jumping onto a beetle")
	for bug: Bug in [first, second]:
		var safe := true
		for x in [-1, 1]:
			for z in [-1, 1]:
				var corner := bug._bound(bug.post + Vector3(x, 0, z) * 20.0)
				for i in 12:
					var edge := corner + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12) * 0.63
					var hit: Dictionary = game._ray(edge + Vector3.UP, edge - Vector3.UP * 0.15, 1)
					safe = safe and not hit.is_empty() and absf(hit.position.y - bug.post.y) < 0.01
		check(safe, "entire patrol rectangle supported for role %d" % bug.role)
	await _finish()
