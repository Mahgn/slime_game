extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_combat_sound.gd
const CUES := [
	"thorn_warn", "rush_warn", "wave_warn", "storm_warn", "thunder", "flower_warn",
	"gust", "guard", "block", "deflect", "skid", "combo", "stone", "thorns",
	"siphon", "coil", "return", "change", "absorb", "unguard", "ripple", "foam",
]
var game
var failed := 0
var heard: Array = []
var last: AudioStreamPlayer


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)


func _record(node: Node) -> void:
	if node is AudioStreamPlayer:
		last = node
		heard.append(game.CONTACT_SOUNDS.find_key(node.stream))
		if node.bus != &"Effects":
			_check(false, "unexpected combat bus " + str(node.bus))


func _sounds(expected: Array, label: String) -> void:
	var started := is_instance_valid(last) and last.playing
	_check(heard == expected and (expected.is_empty() or started), label + " " + str(heard))
	heard.clear()


func _run() -> void:
	# The sanctuary uses the same combat code and a clear, solid court.
	# Load the shipped scene so this runs against the exported pack too.
	game = load("res://scenes/return/ascent.tscn").instantiate()
	game.sanctuary = true
	root.add_child(game)
	current_scene = game
	for i in 5:
		await physics_frame
	if game.get("heart") == null:
		quit(2)
		return
	game.child_entered_tree.connect(_record)
	_check(game.CONTACT_SOUNDS.has_all(CUES) and game.CONTACT_SOUNDS.values().all(
		func(sample): return sample.get_length() > 0
	), "combat sounds loaded")
	await _jump()
	game.skills.unlock()
	_sounds(["absorb"], "core acquired")
	game.skills.known = 2
	game.skills.active = 1
	Input.action_press("garden_swap")
	for i in 2:
		await physics_frame
	Input.action_release("garden_swap")
	_sounds(["change"], "switch to shell")
	Input.action_press("garden_skill")
	for i in 2:
		await physics_frame
	Input.action_release("garden_skill")
	_sounds(["guard"], "raise shell")

	# Step each attack explicitly while the sound and presentation still run.
	game.set_physics_process(false)
	_enemies()
	game.skills.guard = .01
	game.skills.advance(.02)
	_sounds(["unguard"], "shell expires without absorbing a blow")
	_crowd()
	_heart()
	await _siphon()
	game._return(false)
	_sounds(["return"], "return to checkpoint")
	game._stop_effects()
	game.music.silence()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	for i in 12:
		await physics_frame
	OS.delay_msec(210)
	await physics_frame
	print("RETURN_COMBAT_SOUND FAILED CHECKS ", failed)
	quit(1 if failed else 0)


func _movement_sound(key: String) -> bool:
	for voice in game.music.get_children():
		if voice is AudioStreamPlayer and voice.playing and voice.bus == &"Effects":
			if voice.stream.resource_path.get_file().get_basename() == key:
				return true
	return false


func _jump() -> void:
	Input.action_press("garden_jump")
	for i in 8:
		await physics_frame
	_sounds(["coil"], "one sound while charging a jump")
	var cue := last
	Input.action_release("garden_jump")
	for i in 4:
		await physics_frame
	_check(not game.player.is_on_floor() and _movement_sound("leap"), "takeoff")
	for i in 80:
		await physics_frame
		if game.player.is_on_floor():
			break
	_check(game.player.is_on_floor() and _movement_sound("land"), "landing")
	_check(not is_instance_valid(cue) or not cue.playing, "jump charge stopped")
	_sounds([], "no repeat on release")


func _warning(bug, key: String) -> void:
	bug.dir = Vector3.LEFT
	var gap: float = bug.body.position.distance_to(game.player.position)
	_check(game.skills._prepare(bug, gap), "attack available " + key)
	_sounds([key], "distinct warning")
	var cue = bug.inhale
	bug.disengage()
	_check(is_instance_valid(cue) and not cue.playing and cue.is_queued_for_deletion(),
		"disengage stops " + key)


func _enemies() -> void:
	game._bug(Vector3(1.8, 0, 4), game.Bug.Role.TERRACE, 2)
	game._bug(Vector3(0.3, 0, 4), game.Bug.Role.TERRACE, 1)
	var shell = game.bugs[0]
	game.player.position = Vector3(-3.2, 0, 4)
	_warning(game.bugs[1], "thorn_warn")
	_warning(shell, "rush_warn")
	game.player.position.x = -1.4
	_warning(shell, "wave_warn")
	shell.rush = 0.1
	game.skills._rush(shell, 0.02)
	_sounds(["skid"], "rush falls short")
	game.player.position = shell.body.position + Vector3.LEFT * 1.11
	shell.rush = 1.0
	game.skills._rush(shell, 0.02)
	_sounds(["block"], "blocked rush has no skid or bruise")
	_check(game.skills.spent == 1 and game.health == game.HEARTS, "shell protects once")


func _crowd() -> void:
	game.player.position = Vector3(-1.4, 0, 4)
	game.skills.origin = game.player.position
	game.skills.direction = Vector3.LEFT
	game.skills._erupt()
	_sounds(["stone"], "empty eruption")
	for bug in game.bugs:
		bug.sticky = 1.0
	game.skills.direction = Vector3.RIGHT
	game.skills._erupt()
	_sounds(["combo"], "one reaction for two marked enemies")
	_check(game.skills.combos == 2 and game.bugs[0].life == 2 and game.bugs[1].life == 0,
		"both acid marks consumed")
	game._bug(Vector3(0.3, 0, 4), game.Bug.Role.TERRACE, 1)
	game.swipe = Vector3.RIGHT
	game._strike(true)
	_sounds(["carapace"], "one ordinary impact for two targets")
	game._strike(true)
	_sounds(["split"], "finish takes precedence over ordinary impact")
	_check(game.bugs[0].life == 0 and game.bugs[2].life == 1, "both enemies hit twice")


func _heart() -> void:
	var heart = game.heart
	game.player.position = Vector3(0, 0, 2.4)
	game.swipe = Vector3.FORWARD
	game._strike(true)
	_sounds(["deflect"], "closed flower rejects whip")
	heart.wake(game)
	_sounds(["flower_warn"], "flower draws breath")
	heart.advance(game, heart.WIND + 0.01)
	_sounds(["gust"], "wave released")
	heart.retry(false)
	heart.life = 2
	heart.wake(game)
	_sounds(["storm_warn"], "lightning marked")
	game.player.position.x += 2.4
	heart.advance(game, heart.WARNING + 0.01)
	_sounds(["thunder"], "dodged lightning still strikes")
	_check(game.health == game.HEARTS and not heart.mark.visible, "escaped the mark")


func _siphon() -> void:
	game.sip = 0.1
	for i in 4:
		await process_frame
	_sounds(["siphon"], "one continuous absorption sound")
	var cue := last
	game.sip = 0
	for i in 8:
		await process_frame
	_check(not is_instance_valid(cue) or not cue.playing, "cancel stops absorption")
	_sounds([], "cancel does not play reward")
