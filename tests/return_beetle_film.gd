extends "res://tests/return_hunt.gd"

# Feed the same keyboard and mouse events to the chapter in both headless
# and movie mode. Cut only the walk to the shore and teardown in the encoder.
func _mark(label: String) -> void:
	print("FILM ", label, " ", Engine.get_process_frames())
	print("  player=", game.player.position, " hunter=", game.chase.hunter.body.position,
			" hp=", game.health, " gates=", game.gates.size(), " t=", game.time)

func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	var hints: bool = game.preferences.show_hints
	game.preferences.show_hints = false
	await frames(61)
	if check(game.get("chase") != null, "loaded the hunt"):
		if await _land(game.chase) and await _lure(game.chase):
			await _feed(game.chase)
	game.preferences.show_hints = hints
	await _finish()

func _land(ch: Hunt) -> bool:
	await move_to("right", -34.8)
	await jump("right", 56)
	Input.action_press("garden_right")
	var shadow := await _until(Hunt.Phase.SHADOW, 180)
	Input.action_release("garden_right")
	if not shadow or not await _until(Hunt.Phase.FALL, 720):
		return false
	await frames(188)
	_mark("start")
	if not await _until(Hunt.Phase.TURN, 300):
		return false
	await frames(90)
	return check(ch.resting and not game.battled and game.falls == 0,
			"safe until the first move")

func _lure(ch: Hunt) -> bool:
	await move_to("right", -15.42)
	_mark("engage")
	for tick in 220:
		if game.gates.size() == 3:
			break
		await physics_frame
	if not check(game.gates.size() == 3 and ch.hunter.life == 3, "beetle melts cover"):
		return false
	_mark("cover")
	await frames(14)
	await move_to("down", 7.18)
	for tick in 150:
		if ch._rush > 0:
			break
		await physics_frame
	if not check(ch._rush > 0 and ch.ripe[Hunt.BANK_FRUIT] > 0, "rush at ripe fruit"):
		return false
	_mark("rush")
	await move_to("left", -16.28)
	for tick in 45:
		if ch._stun > 0:
			break
		await physics_frame
	if not check(ch._stun > 0 and ch.ripe[Hunt.BANK_FRUIT] == 0 and ch.hunter.life == 2,
			"fruit struck by beetle before first lash"):
		return false
	_mark("honey")
	await frames(28)
	aim(ch.hunter.body.position + Vector3(0.61, 0, -0.34))
	await frames(9)
	Input.action_press("garden_whip")
	await frames(48)
	Input.action_release("garden_whip")
	return check(ch.hunter.life == 0 and not ch.hunter.eaten and not game.acid,
			"two hits leave edible remains")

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
	await frames(29)
	Input.action_release("garden_absorb")
	await frames(59)
	if not check(game.acid and ch.phase == Hunt.Phase.PROWL and game.slime.scale.x >= 0.99,
			"size and spit gained"):
		return
	_mark("learned")
	await move_to("up", 4.36)
	await frames(13)
	aim(ch.roots.position)
	await frames(12)
	Input.action_press("garden_acid")
	await frames(4)
	Input.action_release("garden_acid")
	await frames(55)
	check(game.gates.size() == 2 and game.falls == 0 and game.health == game.HEARTS,
			"spit opens next wall without taking damage")
	_mark("roots")
	await move_to("right", -10.84)
	await frames(15)
	_mark("end")
