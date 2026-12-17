extends "res://tests/return_play.gd"
## Staged landings. Real windups, contacts, floor tests, player movement and skill input.
const Hunt = preload("res://scripts/return/hunt.gd")

func _test() -> void:
	game = load(preload("res://scripts/return/menu.gd").FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	game.chase.phase = Hunt.Phase.BEYOND
	game.chase.maw.hide()
	game.skills.learn(0)
	game.skills.core = true
	game.skills.learn(1)
	game.slime.scale = Vector3.ONE
	game.battled = true
	await _fruit(_open(0))
	var tide = _open(1)
	await _crossfire(tide)
	game.skills.learn(2)
	await _cape(tide)
	var crown = _open(2)
	await _west(crown)
	await _east(crown)
	check(game.falls==0,"all four setups stay on the walkable islands")
	await _finish()

func _open(index: int):
	var zone = game.route.open_zone(game,index)
	game.route.unlocked = 4+index
	game.route.landed = 4+index
	game.checkpoint = zone.position+zone.ENTRY
	return zone

func _stand(zone,at: Vector3,skill: int) -> void:
	game._clear(true)
	game.health = game.HEARTS
	game.invulnerable = 0.0
	game.skills.equip(skill)
	game.player.position = zone.position+at+Vector3.UP*0.04
	game.player.velocity = Vector3.ZERO
	game.target = game.player.position
	game.eye.position = game.target+game.eye.basis.z*26
	for bug in game.bugs:
		bug.delay = 4.0
	await frames(6)

func _skill() -> void:
	Input.action_press("garden_skill")
	await frames(2)
	Input.action_release("garden_skill")

func _fruit(zone) -> void:
	await _stand(zone,Vector3(2.57,0,-29.4),1)
	var bloom = zone.court[0]
	var spitter = zone.court[1]
	var pod: int = game.chase.ripe.size()-1
	bloom.delay = 0.0
	await frames(9)
	check(bloom.wind>0 and bloom.thorn_pod==pod and game.chase.ripe[pod]>0,"enemy thorns warn through the intact fruit")
	await snap("fruit_aim")
	await walk("right",24)
	await frames(9)
	check(game.chase.ripe[pod]==0 and game.health==game.HEARTS,"escape the marked line and let it break the fruit")
	check(spitter.life==spitter.max_life-1 and spitter.stagger>1 and bloom.life==bloom.max_life,"only the enemy beside the pod is caught")
	await snap("fruit_burst")

func _crossfire(zone) -> void:
	# Aim between the two enemies. Only the fruit is in the line of fire.
	await _stand(zone,Vector3(-28,0,-29),1)
	var pod: int = game.chase.ripe.size()-1
	aim(game.chase.pods[pod].position)
	await _skill()
	await frames(24)
	check(game.chase.ripe[pod]==0,"player thorns burst the tide fruit")
	for bug in [zone.guards[1],zone.guards[2]]:
		check(bug.life==bug.max_life-1 and bug.stagger>1,"fruit catches a guard outside the thorn lane")

func _cape(zone) -> void:
	var shell = zone.guards[3]
	var bloom = zone.guards[4]
	for z in [-49.5,-51.0]:
		await _stand(zone,Vector3(20.2,0,z),2)
		var before: int = game.skills.spent
		shell.delay = 0.0
		for i in 90:
			if shell.rush>0: break
			await physics_frame
		check(shell.rush>0,"incoming shell rush at "+str(z))
		await _skill()
		for i in 55:
			if game.skills.spent>before: break
			await physics_frame
		await frames(5)
		check(game.skills.spent==before+1 and game.health==game.HEARTS and shell.life==shell.max_life-1 and shell.stagger>1,"block repels the shell once")
		if z==-51.0:
			check(bloom.life==bloom.max_life-1 and bloom.stagger>1,"straight rebound reaches the partner")
			await snap("cape_rebound")
		else:
			check(bloom.life==bloom.max_life and bloom.stagger==0,"angled rebound misses the partner")

func _west(zone) -> void:
	await _stand(zone,zone.STORM_PLATE,2)
	var mark: float = zone.plate_timer
	paused = true
	await frames(10)
	check(mark>0 and zone.plate_timer==mark,"pause freezes lightning")
	paused = false
	await snap("west_charge")
	await walk("right",26)
	await frames(26)
	check(zone.plate_spent and game.health==game.HEARTS and zone.patrol[0].stagger>1 and zone.patrol[1].stagger>1,"escaping the fixed strike leaves both guards stunned")
	check(zone.patrol[0].life==zone.patrol[0].max_life-1,"unprotected strike deals one")
	game._clear()
	check(zone.plate_spent,"fall does not recharge a spent plate")
	game.health = 0
	await _stand(zone,zone.STORM_PLATE,2)
	check(not zone.plate_spent and zone.plate_timer>0,"defeat restores the encounter")
	var before: int = game.skills.spent
	await frames(25)
	await _skill()
	await frames(32)
	check(game.skills.spent==before+1 and zone.plate_spent and game.health==game.HEARTS,"conduct the strike with the shell")
	check(zone.patrol[0].life==zone.patrol[0].max_life-2 and zone.patrol[1].life==zone.patrol[1].max_life-2,"conducted lightning deals two to each guard")
	await snap("west_conduct")

func _east(zone) -> void:
	var spot := Vector3(21.45,0,-26)
	await _stand(zone,spot,1)
	var bloom = zone.patrol[3]
	var shell = zone.patrol[2]
	var line: Vector3 = (zone.TRAP_PAIR[1]-zone.TRAP_PAIR[0]).normalized()
	for pos in zone.TRAP_PAIR:
		zone.thorn_lane(pos-Vector3.RIGHT,Vector3.RIGHT,2.0,false)
	check(not zone.trap_buds[0].rooted,"two separate hits do not count as one line")
	bloom.delay = 0.0
	await frames(10)
	check(bloom.wind>0 and not zone.trap_buds[0].rooted,"enemy warning cannot trip the buds early")
	await snap("east_aim")
	await walk("left",22)
	await frames(10)
	check(zone.trap_buds[0].rooted and game.health==game.HEARTS and shell.stagger>1 and bloom.stagger>1,"bait enemy thorns through both buds, then dodge")
	zone.thorn_lane(spot,line,5.0,false)
	check(shell.life==shell.max_life-1 and bloom.life==bloom.max_life-1,"trap is spent after one eruption")
	game.health = 0
	await _stand(zone,spot,1)
	check(not zone.trap_buds[0].rooted,"retry resets both buds")
	aim(zone.position+spot+line*5.0)
	await frames(3)
	await _skill()
	await frames(23)
	check(zone.trap_buds[0].rooted and zone.trap_buds[1].rooted and shell.stagger>1 and bloom.stagger>1,"player thorns can spring the same trap")
	check(not zone.rows[0].rooted and not zone.charged[0] and not zone.circuit[0] and not zone.circuit[1],"combat traps do not solve the tower puzzles")
	await snap("east_spring")
