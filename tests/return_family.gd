extends "res://tests/return_play.gd"
## Stage the two landings like return_route. The opening, flight, family
## movement and both northern buds still run on the normal game clock.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(3)
	var opening = game.route.opening
	if not check(opening!=null and opening.plants.size()==2 and game.family.size()==3,
			"two flowers and three relatives from the start"):
		await _finish()
		return
	await _garden(opening)
	if await _reunion(opening,true):
		await _north_pair(opening,false)

	var old_id: int = opening.get_instance_id()
	await _restart()
	var replay = game.route.opening
	if check(replay.get_instance_id()!=old_id and not replay.struck and not replay.restored
			and not replay.helped and not game.acid and game.path==null,"restart resets the family story"):
		# A quick reunion, before the scheduled strike, must also stay restored.
		if await _reunion(replay,false):
			await _north_pair(replay,true)

	await _restart()
	Input.action_press("garden_right")
	await frames(36)
	check(game.player.position.x>game.SPAWN.x+1.5 and game.route.opening.gift.visible,
			"free movement during the youngest's greeting")
	await frames(42)
	await snap("family_10_run")
	check(game.route.opening.struck and game.route.opening.gloom>0.0,"storm reaches a running player")
	Input.action_release("garden_right")
	await _finish()


func _restart() -> void:
	key(KEY_R,true)
	await frames(6)
	key(KEY_R,false)
	check(paused and current_scene==game,"restart waits for confirmation")
	key(KEY_DOWN,true)
	key(KEY_DOWN,false)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await frames(9)
	game = current_scene


func _garden(opening) -> void:
	var upper = opening.plants[0]
	var lower = opening.plants[1]
	check(not opening.struck and not opening.restored and upper.head.global_position.y>
			lower.head.global_position.y+1.0,"one flower above the waterfall and one below")
	await frames(33)
	await snap("family_01_garden")
	await frames(10)
	var light: Transform3D = opening.gift.global_transform
	var little: Transform3D = game.family[2].transform
	var clock: float = game.time
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(24)
	check(paused and clock==game.time and opening.gift.is_visible_in_tree()
			and opening.gift.global_transform==light and game.family[2].transform==little,
			"pause holds the little slime and the light in flight")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(14)
	check(not paused and light.origin.distance_to(opening.gift.global_position)>0.1,
			"light resumes its journey")
	await frames(24)
	await snap("family_02_light")
	await frames(42)
	await snap("family_03_storm")
	await frames(36)
	check(opening.struck and not opening.restored and game.route.unlocked==0,
			"storm hits before the hero leaves the garden")
	await frames(66)
	await snap("family_04_after_storm")

	Input.action_press("garden_down")
	for tick in 154:
		if game.falls>0: break
		await physics_frame
	Input.action_release("garden_down")
	await frames(5)
	check(game.falls==1 and game.player.position.distance_to(game.SPAWN)<0.15
			and game.route.opening==opening and opening.struck and not opening.restored,
			"fall returns to the same stricken garden")


func _place(at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game._camera(2.0)


func _reunion(opening, capture: bool) -> bool:
	var relatives: Array = game.family.duplicate()
	game.acid = true
	game.battled = true
	if capture:
		_place(Vector3(2.2,2.94,-6.68))
		await frames(12)
		check(game.player.is_on_floor() and not opening.restored and game.path==null,
				"reaching the upper terrace alone does not restore the garden")
		await snap("family_05_approach")
	_place(game.HOME+Vector3.UP*0.04)
	await frames(18)
	if capture: await snap("family_06_reunion")
	await frames(27)
	if not check(game.route.unlocked==1 and game.crossing and game.path!=null,
			"first bridge starts without waiting for the flowers"):
		return false
	var bank = game.path
	await frames(70)
	if capture: await snap("family_07_restored")
	check(opening.restored and game.family==relatives and game.path==bank and game.bugs.count(game.bank_guard)==1,
			"same relatives and exactly one guard after reunion")
	if capture:
		check(not game.route.hops.is_empty() and game.family[2].position.z> -3.0,"family greets at the flower")
		_place(Vector3(-2.0,2.94,-7.2))
	await frames(245)
	return check(opening.restored and game.route.unlocked==1 and game.route.hops.is_empty()
			and game.path==bank and not opening.helped,"reunion remains stable after the family crosses")


func _north_pair(opening, manual: bool) -> void:
	var path = game.path
	var near_pad = path.lilies[1]
	var far_pad = path.lilies[2]
	game._damage(game.bank_guard,game.bank_guard.life)
	path.lilies[0].bloom()
	_place(path.position+Vector3(10.15,0.04,0.76))
	await frames(48)
	check(path.cleared and not near_pad.opened and not far_pad.opened,"both northern buds wait for the hero")
	await shoot(near_pad.global_position)
	await frames(67)
	check(near_pad.opened and path.steps[2]<path.BANK and not far_pad.blooming and not far_pad.opened
			and not opening.helped,"near leaf alone cannot open the far bud before the youngest arrives")
	if manual:
		await shoot(far_pad.global_position)
		await frames(67)
		check(far_pad.opened and path.steps[2]<path.BANK,"hero can open the far bud first")
		await frames(160)
		check(path.steps[2]>=path.BANK and not opening.helped and not opening.gift.is_visible_in_tree(),
				"no redundant flight to an already open leaf")
	else:
		for tick in 210:
			if opening.gift.is_visible_in_tree(): break
			await physics_frame
		check(path.steps[2]>=path.BANK and opening.gift.is_visible_in_tree() and not far_pad.opened,
				"youngest sends the light from the bank")
		await frames(16)
		await snap("family_08_help")
		await frames(93)
		await snap("family_09_pair")
		check(opening.helped and far_pad.opened,"youngest completes the crossing after a single shot")
	var at: Vector3 = far_pad.global_position
	check(game._ray(at+Vector3.UP,at-Vector3.UP,1).get("collider")==far_pad.platform,
			"the far leaf supports the hero")
