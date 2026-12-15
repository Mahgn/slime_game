extends "res://tests/return_encounters.gd"
## Stage each trial on the crown. Attacks, timing and dodges use the ordinary
## physics loop. Neither enemy is disabled or moved during a trial.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.battled = true
	game.acid = true
	game.skills.core = true
	game.skills.known = 2
	game.skills.equip(2)
	_stage_zone(2)
	await _stand(zone.ENTRY,120)
	await _fan("garden_up")
	await _fan("garden_down")
	await _fan("garden_left")
	await _cutoff(true)
	await _cutoff(false)
	check(game.falls==0,"all trials remain on the crown")
	await _finish()


func _await_wind(bug) -> bool:
	for i in 145:
		if bug.wind>0:
			return true
		await frames(1)
	return check(false,"warning starts")


func _fan(move: String) -> void:
	game._clear()
	game.health = game.HEARTS
	var bloom = zone.patrol[0]
	await _stand(Vector3(-22,0,-25.5),12)
	if not await _await_wind(bloom):
		return
	check(bloom.fork_dir.is_zero_approx(),"first attack uses a single line")
	await frames(9)
	Input.action_press("garden_down")
	await frames(24)
	Input.action_release("garden_down")
	await frames(12)
	check(game.health==4 and bloom.dodge_side!=0,"the first dodge works and is remembered")
	if not await _await_wind(bloom):
		return
	var warnings := 0
	for mark in game.skills.fx.get_children():
		if mark.get_meta(&"caster",Vector3.INF)==bloom.body.position:
			warnings += 1
	var side: Vector3 = bloom.fork_dir
	var centre: Vector3 = bloom.dir
	check(warnings==2 and side.z>centre.z,"both lanes show before impact")
	await frames(10)
	var guarded := move=="garden_left"
	var spent: int = game.skills.spent
	if guarded:
		Input.action_press("garden_skill")
	Input.action_press(move)
	await frames(10)
	if guarded:
		Input.action_release("garden_skill")
	if move=="garden_up":
		await snap("counter_fork")
	var frozen: float = bloom.wind
	paused = true
	await frames(10)
	paused = false
	check(bloom.wind==frozen and bloom.dir==centre and bloom.fork_dir==side,"pause and movement leave both directions locked")
	await frames(14)
	Input.action_release(move)
	await frames(3)
	if guarded:
		var at: Vector3 = bloom.body.position
		var p: Vector3 = game.player.position
		check(bloom.wind>0 and game.skills.reaches(at,centre,p,bloom.span) and game.skills.reaches(at,side,p,bloom.span),
			"slime steps into the overlap before impact")
	await frames(9)
	print("COUNTER fork move=",move," hp=",game.health," p=",game.player.position-zone.position)
	if guarded:
		check(game.health==4 and game.skills.spent==spent+1,"one shell blocks the overlap")
	elif move=="garden_down":
		check(game.health==3,"repeat is punished once")
	else:
		check(game.health==4,"opposite sidestep escapes both lanes")
	check(bloom.fork_dir.is_zero_approx() and bloom.dodge_side==0 and bloom.delay>1.3,"full recovery and no consecutive forks")


func _cutoff(turn_back: bool) -> void:
	game._clear()
	game.health = game.HEARTS
	var shell = zone.patrol[2]
	await _stand(Vector3(30.3,0,-26.55),44)
	Input.action_press("garden_up")
	Input.action_press("garden_left")
	var ready := await _await_wind(shell)
	var gap: Vector3 = game.player.position-shell.body.position
	var dir: Vector3 = shell.dir
	print("COUNTER cutoff dist=",gap.length()," run=",shell.runup," offset=",dir.cross(gap).length())
	check(gap.length()<4.2 and shell.runup>0 and dir.cross(gap).length()>0.5,"shell cuts off the route towards its partner instead of stomping")
	await frames(9)
	if not turn_back:
		await frames(28)
	Input.action_release("garden_up")
	Input.action_release("garden_left")
	if not ready:
		return
	if not turn_back:
		await frames(27)
		check(game.health==3 and zone.patrol[3].wind>0,"running into the intercept costs a heart before thorns erupt")
		return
	Input.action_press("garden_down")
	await frames(12)
	await snap("counter_cutoff")
	await frames(22)
	Input.action_release("garden_down")
	check(shell.rush>0 and dir==shell.dir,"turning back does not redirect the rush")
	await frames(31)
	check(game.health==4 and shell.delay>0.5 and shell.rush==0,"turning back avoids the charge and leaves the shell exposed")
