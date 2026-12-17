extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_impact.gd
var game
var failed := 0
var heard: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)


func _record(node: Node) -> void:
	if node is AudioStreamPlayer:
		heard.append(node.stream.resource_path.get_file().get_basename())


func _sounds(expected: Array, label: String) -> void:
	_check(heard == expected, label + " " + str(heard))
	heard.clear()


func _run() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _ticks(2)
	if game.get("player") == null:
		quit(2)
		return
	# Let the garden's opening finish before listening for combat. Its petals
	# and thunder use the same audio players as hits and misses.
	await _ticks(260)
	_check(game.route.opening.struck, "the opening storm precedes the duel")
	game.child_entered_tree.connect(_record)
	_check(game.CONTACT_SOUNDS.values().all(func(sample):
		return sample.resource_path.begins_with("res://assets/return/contact/") and sample.get_length() > 0
	), "garden sounds loaded")
	var bug = game.bugs[0]
	bug.delay = 30.0
	game.player.position = bug.body.position + Vector3(-1.9, 0.04, 0)
	await _ticks(14)
	game.mouse_active = false
	game.facing = Vector3.LEFT
	Input.action_press("garden_whip")
	await _ticks(7)
	Input.action_release("garden_whip")
	_sounds(["lash"], "miss only swishes")
	_check(bug.life == 3 and game.slime._pull == Vector3.ZERO, "miss has no contact recoil")
	await _ticks(23)
	game.facing = Vector3.RIGHT
	Input.action_press("garden_whip")
	await _ticks(7)
	Input.action_release("garden_whip")
	_sounds(["lash", "carapace"], "normal strike")
	_check(bug.life == 2 and bug.model._face.position.z < 0.2
			and game.slime._pull.x > 0, "shell and crown react on contact tick")
	await _ticks(24)

	await _hero_hit(bug)
	await _finish(bug)
	await _acid()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await _ticks(12)
	OS.delay_msec(210)
	await _ticks(8)
	print("RETURN_IMPACT FAILED CHECKS ", failed)
	quit(failed)


func _hero_hit(bug) -> void:
	game.facing = Vector3.BACK
	game._fire(bug.body, Vector3.LEFT)
	for i in 25:
		await _ticks(1)
		if game.hurt > 0:
			break
	_sounds(["enemy_spit", "bruise"], "enemy hits hero once")
	var squeezed: Basis = game.slime._body.basis
	# Measure the horizontal section along the world axes of the shot.
	# Local X/Z turn with the face, so either can now point at the attacker.
	var across_x := Vector2(squeezed.x.x, squeezed.z.x).length()
	var across_z := Vector2(squeezed.x.z, squeezed.z.z).length()
	_check(game.health == 3 and squeezed.y.x < -0.15 and across_x < across_z
			and is_equal_approx(squeezed.determinant(), 1.0), "squeeze follows shot across aim with constant volume")
	var hp_time: float = game.invulnerable
	paused = true
	await _ticks(10)
	_check(game.slime._body.basis == squeezed and game.invulnerable == hp_time, "pause preserves impact")
	paused = false
	var pos: Vector3 = game.player.position
	Input.action_press("garden_up")
	await _ticks(2)
	Input.action_release("garden_up")
	_check(game.slime._body.basis == squeezed and game.player.position.z < pos.z
			and game.invulnerable < hp_time, "local hold keeps movement and timers live")
	await _ticks(8)
	_check(game.slime._body.basis.y.x > 0.04, "crown springs past center")
	game._fire(bug.body, (game.player.position - bug.body.position).normalized())
	await _ticks(22)
	_sounds(["enemy_spit", "impact_acid"], "invulnerable contact only splashes")
	_check(game.health == 3 and game.hurt == 0 and game.slime._last_hit == 0
			and absf(game.slime._body.basis.y.x) < 0.055, "settled after hit")
	game.invulnerable = 0
	game._fire(bug.body, Vector3.RIGHT)
	game.bolts.back().node.position = game.player.position + game.OFFSET + Vector3.LEFT
	await _ticks(6)
	_check(game.slime._body.basis.y.x > 0.15 and game.health == 2, "opposite hit reverses shear")
	_sounds(["enemy_spit", "bruise"], "fresh hit retriggers")
	game._return(false)
	await _ticks(1)
	_sounds(["return"], "checkpoint return")
	_check(game.hurt == 0 and game.slime._last_hit == 0 and game.slime._hold == 0
			and game.slime._incoming == Vector3.ZERO, "return clears reaction")


func _finish(bug) -> void:
	game.player.position = bug.body.position + Vector3(-1.9, 0.04, 0)
	game.facing = Vector3.RIGHT
	bug.delay = 0.0
	await _ticks(12)
	var warning = bug.inhale
	_sounds(["enemy_charge"], "audible windup")
	Input.action_press("garden_whip")
	await _ticks(35)
	Input.action_release("garden_whip")
	_sounds(["lash", "carapace", "lash", "split"], "repeated strikes with distinct finish")
	_check(bug.wind == 0 and not is_instance_valid(warning), "lethal hit silences interrupted windup")
	_check(bug.life == 0 and bug.body.collision_layer == 0 and bug.model._fall == 0,
			"lethal hit disables collider immediately and holds pose")
	var cd: float = game.whip_cd
	Input.action_press("garden_absorb")
	await _ticks(1)
	_check(game.sip > 0 and game.whip_cd < cd and bug.model._fall == 0,
			"absorption and cooldown during hold")
	Input.action_release("garden_absorb")
	await _ticks(7)
	_check(bug.model._fall > 0 and bug.model.hold == 0, "collapse released")
	_sounds(["siphon"], "interrupted absorption")


func _acid() -> void:
	game.acid = true
	game._fire(game.player, Vector3.LEFT)
	await _ticks(20)
	_sounds(["player_spit", "bramble"], "root tear")
	var bug = game.bugs[1]
	bug.delay = 30.0
	game.player.position = bug.body.position + Vector3(-1.85, 0.04, 0)
	await _ticks(6)
	game._fire(game.player, Vector3.RIGHT)
	await _ticks(9)
	_sounds(["player_spit", "etch"], "acid on shell without whip")
	_check(bug.life == 2, "one point from first spit")
	game._fire(game.player, game.player.position.direction_to(bug.body.position).slide(Vector3.UP).normalized())
	await _ticks(15)
	_sounds(["player_spit", "etch"], "second spit still hits the shell")
	_check(bug.life == 1 and bug.body.collision_layer != 0, "last point keeps collider active")
	game._fire(game.player, game.player.position.direction_to(bug.body.position).slide(Vector3.UP).normalized())
	await _ticks(18)
	_sounds(["player_spit", "rupture"], "acid finish without whip")
	_check(bug.life == 0 and bug.body.collision_layer == 0, "three spits defeat the beetle")
