extends "res://tests/return_beetle_film.gd"

# Keep the opening and fight identical to the beetle film. Only change the
# player's decisions after the last blow. The edit starts at "engage".
func _feed(ch: Hunt) -> void:
	_mark("remains")
	await frames(81)
	await move_to("right", -14.87)
	_mark("near")
	await frames(83)
	Input.action_press("garden_absorb")
	await frames(19)
	check(game.absorbing == ch.hunter and game.sip > 0 and not game.acid,
			"holding E draws the beetle into the slime")
	_mark("sip")
	for tick in 35:
		if game.acid:
			break
		await physics_frame
	Input.action_release("garden_absorb")
	if not check(ch.hunter.eaten and game.acid, "spit learned from the beetle"):
		return
	_mark("learned")
	await frames(96)
	if not check(ch.phase == Hunt.Phase.PROWL and game.slime.scale.x >= 0.99
			and ch.roots in game.gates, "growth leaves the next thicket intact"):
		return
	_mark("approach")
	await move_to("up", 4.36)
	await move_to("right", -12.4)
	var target := ch.roots.position
	await _track(target + Vector3.BACK * 0.49, 13)
	_mark("lash")
	Input.action_press("garden_whip")
	await frames(4)
	Input.action_release("garden_whip")
	var origin: Vector3 = game.player.position + game.OFFSET
	var struck: Dictionary = game._ray(origin, origin + game.swipe * game.REACH, 1)
	await frames(28)
	if not check(struck.get("collider") == ch.roots and ch.roots in game.gates
			and game.whip_cd == 0, "lash contacts the thicket without opening it"):
		return
	await _track(target, 12)
	_mark("aim")
	await frames(78)
	_mark("shot")
	Input.action_press("garden_acid")
	await frames(4)
	Input.action_release("garden_acid")
	check(game.bolts.size() == 1 and game.bolts[0].shooter == game.player,
			"the player actually fires a projectile")
	for tick in 40:
		if game.gates.size() == 2:
			break
		await physics_frame
	if not check(game.gates.size() == 2 and ch.roots not in game.gates,
			"spit opens the same thicket"):
		return
	_mark("roots")
	await frames(60)
	_mark("walk")
	await move_to("right", -8.97)
	await frames(36)
	check(game.player.position.x > target.x and game.player.is_on_floor()
			and game.falls == 0 and game.health == game.HEARTS,
			"walk through the opening and stop before the gap")
	_mark("end")

func _track(point: Vector3, ticks: int) -> void:
	var start: Vector2 = game.cursor
	for tick in ticks:
		var mouse := InputEventMouseMotion.new()
		var target: Vector2 = game.eye.unproject_position(point + game.OFFSET)
		mouse.position = start.lerp(target, smoothstep(0.0, ticks, tick + 1))
		root.push_input(mouse, true)
		await physics_frame
