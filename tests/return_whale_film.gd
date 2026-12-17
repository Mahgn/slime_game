extends "res://tests/return_hunt.gd"

# Run with --write-movie opening.avi --fixed-fps 60 --script
# res://tests/return_whale_film.gd -- --mode=native --out=<capture directory>.
# Keep the live mix and the actual camera. Frame marks let the encoder trim
# only startup and teardown even when the length of the dive changes.
func _mark(label: String) -> void:
	print("FILM ", label, " ", Engine.get_process_frames())

func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	if not game.get("chase"):
		quit(2)
		return
	_mark("start")
	await move_to("right", -34.8)
	await jump("right", 56)
	Input.action_press("garden_right")
	var shadow := await _until(Hunt.Phase.SHADOW, 180)
	Input.action_release("garden_right")
	if not shadow:
		await _finish()
		return
	_mark("shadow")
	for phase in [Hunt.Phase.SNATCH, Hunt.Phase.FALL, Hunt.Phase.TURN]:
		if not await _until(phase, 720):
			await _finish()
			return
		_mark(Hunt.Phase.keys()[phase].to_lower())
	await frames(138)
	check(game.chase.resting and not game.battled,"quiet bank waits for first move")
	check(game.falls == 0 and game.player.is_on_floor() and game.slime.scale.x < 0.7,
		"survivor landed on the lower island")
	_mark("end")
	await _finish()
