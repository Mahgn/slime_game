extends "return_garden_input.gd"

func hollow(charged := false) -> bool:
	var lift = zone.lift
	if not await _go(-52,-46.8): return false
	await t.snap("willow_lip")
	if charged:
		Input.action_press("garden_jump")
		await t.frames(33)
		Input.action_press("garden_down")
		await t.frames(8)
		Input.action_release("garden_jump")
		await t.frames(55)
		Input.action_release("garden_down")
		await t.frames(25)
	else:
		Input.action_press("garden_down")
		await t.frames(40)
		await t.snap("willow_drop")
		await t.frames(24)
		Input.action_release("garden_down")
		await t.frames(10)
	if not t.check(game.player.is_on_floor() and absf(game.player.position.y-start.y-lift.LOW.y)<0.04,
			"landed below the willow at %s"%[game.player.position-start]): return false
	await t.snap("willow_hollow")
	if not await _go(-54.7,-40.2,lift.LOW.y): return false
	await t.frames(40)
	await t.snap("willow_rose")
	if not t.check(game.slime.is_ancestor_of(zone.rose),"rose sits on the sprout"): return false
	if not await _go(-50.25,-41,lift.LOW.y): return false
	Input.action_press("garden_right")
	for i in 58:
		if lift.rising: break
		await t.frames(1)
	await t.frames(66)
	Input.action_release("garden_right")
	await t.snap("willow_ascent")
	if charged:
		var before: Vector3 = lift.deck.position
		t.key(KEY_ESCAPE,true)
		await t.process_frame
		await t.process_frame
		t.key(KEY_ESCAPE,false)
		await t.frames(14)
		t.check(t.paused and before.is_equal_approx(lift.deck.position),"pause holds the lift")
		t.key(KEY_ESCAPE,true)
		await t.process_frame
		await t.process_frame
		t.key(KEY_ESCAPE,false)
	if not t.check(game.player.is_on_floor() and lift.rising and game.player.position.y>start.y-3.3,
			"riding the rising lily at %s"%[game.player.position-start]): return false
	await t.frames(102)
	await t.snap("willow_berth")
	if not await _go(-51,-47.6): return false
	return await _go(-52,-52)

func play(trial,garden) -> void:
	t = trial
	game = t.game
	zone = garden
	start = zone.position
	var before: int = game.skills.found
	var began: float = game.time
	if not await _go(0,-26): return
	await t.snap("crown_fork")
	var reverse := "--west-first" in OS.get_cmdline_user_args()
	for j in 2:
		var west := (j==0)==reverse
		var side := -1 if west else 1
		var n := 0 if west else 2
		if not await _equip(1 if game.hunt and not west else 2): return
		if not await _go(side*20,-26): return
		await t.snap("crown_west" if west else "crown_east")
		if game.hunt:
			if west:
				if not await _go(-24,-28): return
				await _guard()
				await t.frames(49)
				if not t.check(zone.plate_spent,"landed a combat strike on the west patrol"): return
			else:
				if not await _go(21.45,-26): return
				await _spikes(zone.TRAP_PAIR[1],"crown_crossfire")
				if not t.check(zone.trap_buds[0].rooted,"activated the east ambush on foot"): return
				if not await _go(24,-26): return
		else:
			await _guard()
			if not await _go(side*21.85,-26): return
		if not await _finish(zone.patrol[n]): return
		if not await _go(side*24.6,-28 if game.hunt else -26): return
		# Entering this wing second can leave a single heart. Renew the
		# shell before trading shots with the surviving guard.
		if game.skills.active==2 and game.health==1 and game.skills.cooldowns[2]<=0:
			await _guard()
		if not await _finish(zone.patrol[n+1]): return
		if not t.check(game.falls==0,"survived both patrols without a respawn"): return
		if reverse and not west:
			# Walk through the former roots to the foot of the broken tower.
			if not await _go(21.85,-26): return
			if not await _go(21.85,-29.4): return
			if not await _go(24.6,-29.4): return
		if not await _go(side*26,-26): return
		if not await _go(side*26,-46): return
		if west:
			if not await _catch(0,"crown_flash"): return
			if not await _catch(1): return
			if not await _go(-28,-52): return
			if not await _channel(2): return
		else:
			if not await _go(22.65,-49.6): return
			if not await _channel(0): return
			if not await _go(28.35,-54.4): return
			if not await _channel(1): return
			if not await _catch(2): return
		if not t.check(zone.circuit[n/2],"conducted a wing"): return
		await t.wait_bridge(zone.hidden[n/2])
		if not await _go(34*side,-52): return
		if not await _go(37.8*side,-52+1.6*side): return
		if not await _go(42.4*side,-52+2.35*side): return
		await t.snap("crown_west_bend" if west else "crown_east_bend")
		if not await _go(46*side,-52): return
		if not await _go(52*side,-52): return
		await t.snap("crown_willow" if west else "crown_spring")
		if not t.check(game.skills.found==before+j+1,"found seed on upper isle"): return
		if west:
			if not t.check(zone.rose.get_parent()==zone,"lower flower is still hidden"): return
			if reverse or "--flower" in OS.get_cmdline_user_args():
				if not await hollow(): return
				if not t.check(game.skills.found==before+j+1,"no extra seed below"): return
		if not await _go(46*side,-52): return
		if not await _go(42.4*side,-52+2.35*side): return
		if not await _go(37.8*side,-52+1.6*side): return
		if not await _go(34*side,-52): return
		if not await _go(0,-52): return
		if j==0:
			if not t.check(not zone.complete and not zone.exit.ready_to_cross,"second wing still matters"): return
			if not await _go(0,-26): return
	if not await _catch(3,"crown_eye"): return
	if not await _channel(3): return
	if not t.check(zone.complete,"storm discharged into the two buds"): return
	await t.wait_bridge(zone.exit)
	if not await _go(0,-80): return
	await t.frames(35)
	print("crown elapsed=",game.time-began," hp=",game.health)

func _guard() -> void:
	Input.action_press("garden_skill")
	await t.frames(2)
	Input.action_release("garden_skill")

func _finish(guard) -> bool:
	if not game.hunt:
		return await _defeat(guard)
	# Exploit the short opening with the lash between shots. Keep Q for
	# another line of thorns or a block as the patrol recovers.
	for i in 90:
		if guard.life==0 or game.falls>0: break
		t.aim(guard.body.position)
		if game.player.position.distance_to(guard.body.position)<game.REACH:
			Input.action_press("garden_whip")
		else:
			Input.action_release("garden_whip")
		Input.action_press("garden_acid")
		if game.skills.cooldowns[game.skills.active]<=0:
			Input.action_press("garden_skill")
		await t.frames(4)
		Input.action_release("garden_skill")
	Input.action_release("garden_whip")
	Input.action_release("garden_acid")
	return t.check(guard.life==0,"defeated guard")

func _equip(kind: int) -> bool:
	if game.skills.active!=kind:
		Input.action_press("garden_swap")
		await t.frames(2)
		Input.action_release("garden_swap")
		await t.frames(3)
	return t.check(game.skills.active==kind,"equipped "+game.skills.NAMES[kind])

func _catch(index: int,label := "") -> bool:
	if not await _equip(2): return false
	var at: Vector3 = zone.CUPS[index]
	var diff: Vector3 = game.player.position-start-at
	if absf(diff.z)>2.2:
		if not await _go(at.x,at.z+2.1*signf(diff.z)): return false
	for i in 190:
		if game.skills.cooldowns[2]<=0: break
		await t.frames(1)
	if not await _go(at.x,at.z): return false
	for i in 60:
		if zone.focus==index and zone.timer>0.61: break
		await t.frames(1)
	await _guard()
	for i in 48:
		if zone.charged[index]: break
		await t.frames(1)
	if label: await t.snap(label)
	return t.check(zone.charged[index],"caught lightning "+str(index))

func _channel(index: int) -> bool:
	if not await _equip(1): return false
	var bud: Vector3 = zone.PAIRS[index][1]
	if index<3:
		await _acid(bud)
		await t.frames(12)
	await _spikes(bud,"crown_ground" if index==3 else "")
	return t.check(zone.rows[index*2].rooted,"grounded pair "+str(index))
