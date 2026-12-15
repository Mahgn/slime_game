extends RefCounted
## Uses the same inputs and skill timings as uninterrupted play from the title.

var t
var zone
var skills


func _go(x: float,z: float) -> void:
	var at: Vector3 = zone.position + Vector3(x,0,z)
	var p: Vector3 = t.game.player.position
	for axis in [0,2]:
		var gap: float = at[axis]-p[axis]
		if absf(gap)<0.14:
			continue
		var action := "right" if gap>0 else "left"
		if axis==2:
			action = "down" if gap>0 else "up"
		while absf(gap)>10:
			var step: float = p[axis]+signf(gap)*9.6
			await t.move_to(action,step)
			p = t.game.player.position
			if absf(p[axis]-step)>0.14:
				return
			gap = at[axis]-p[axis]
		await t.move_to(action,at[axis])
		p = t.game.player.position


func _tap(action: String) -> void:
	Input.action_press("garden_"+action)
	await t.frames(2)
	Input.action_release("garden_"+action)
	await t.frames(2)


func _select(kind: int) -> void:
	if skills.active!=kind:
		await _tap("swap")
		t.check(skills.active==kind,"swapped to "+str(kind))


func _spikes(at: Vector3) -> void:
	await _select(1)
	await t.frames(ceili(skills.cooldowns[1]*60)+2)
	t.aim(zone.position+at)
	await _tap("skill")
	await t.frames(25)


func _pearl(i: int) -> void:
	await _select(2)
	var before: int = skills.spent
	var spring = zone.shells[i]
	await _go(spring.position.x,spring.position.z)
	for frame in 190:
		if skills.cooldowns[2]<=0 and spring.charge>0.24:
			await _tap("skill")
			if i==1:
				await t.snap("tide_catch")
			break
		await t.frames(1)
	for frame in 75:
		if skills.spent>before:
			break
		await t.frames(1)
	t.check(skills.spent==before+1 and skills.guard==0,"one swell caught "+str(i))
	if i:
		t.check(zone.held==i,"carrying pearl "+str(i))


func _free_lotus(carrying: bool) -> void:
	await _go(-24.6,-51)
	var expected := 2 if carrying else -1
	t.check(zone.tangled() and zone.held==expected,"eastern flower bound, pearl state intact")
	Input.action_press("garden_right")
	await t.frames(33)
	Input.action_release("garden_right")
	await t.frames(8)
	var blocked: Vector3 = t.game.player.position-zone.position
	t.check(blocked.x < -22.68 and zone.held==expected and not zone.opened.has(zone.Gate.EAST),
		"thorns physically stop the approach and cannot spend a pearl")
	await _go(-25.8,-51)
	var target: Vector3 = zone.flowers[1].global_position
	t.aim(target)
	await t.snap("tide_thorns")
	await t.shoot(target)
	await t.frames(17)
	await t.snap("tide_sap")
	await t.frames(31)
	t.check(not zone.tangled() and zone.held==expected and not zone.opened.has(zone.Gate.EAST),
		"acid frees the lotus but only a pearl can grow the crossing")
	await t.snap("tide_freed")


func _shoot(i: int) -> void:
	await t.frames(ceili(t.game.shot_cd*60)+2)
	await t.shoot(zone.guards[i].body.position)


func play(test,area) -> void:
	t = test
	zone = area
	skills = t.game.skills
	var seeds: int = skills.found
	var start: float = t.game.time
	var lagoon_first := "--lagoon-first" in OS.get_cmdline_user_args()
	await t.snap("tide_inlet")
	var first = zone.guards[0]
	# A continuous approach and an isolated landing start the charge on
	# different frames. Check for the acid mark before committing the spikes.
	await _go(0,4.0)
	var combos: int = skills.combos
	for attempt in 2:
		await _shoot(0)
		for tick in 25:
			if first.sticky>0:
				break
			await t.frames(1)
		if first.sticky>0:
			break
	if not t.check(first.sticky>0,"acid marked the charging carapace"):
		return
	await _spikes(first.body.position-zone.position)
	print("Tide entry hp=", first.life, " shell=",first.body.position-zone.position," player=",t.game.player.position-zone.position," sticky=",first.sticky," combos=",skills.combos," distance=",first.body.position.distance_to(t.game.player.position)," charge=",first.rush)
	if not t.check(first.life==1 and skills.combos==combos+1,"acid and spikes leave one heart"):
		return
	t.aim(first.body.position)
	await _tap("whip")
	await t.frames(17)
	if not t.check(first.life==0,"whip finishes the charging carapace"):
		return
	var remains: Vector3 = zone.guards[0].body.position-zone.position
	await _go(remains.x,remains.z+0.58)
	Input.action_press("garden_absorb")
	await t.frames(45)
	Input.action_release("garden_absorb")
	if not t.check(skills.known==2 and skills.active==2,"learned guard"):
		return
	if lagoon_first:
		var before: int = t.game.health
		await _go(0,-5)
		await t.frames(63)
		t.check(t.game.health==before and not zone.opened.has(zone.Gate.INLET),"missed pearl is harmless and does not unlock the bridge")
	await _pearl(0)
	await t.wait_bridge(zone.paths[zone.Gate.INLET])
	await _go(0,-27)
	await _pearl(1)
	await _go(3,-25)
	await _go(-2,-25)
	await t.snap("tide_pearl")
	await _go(-6,-25)
	await t.wait_bridge(zone.paths[zone.Gate.REEF])
	await _select(1)
	await _go(-19.9,-25)
	await _shoot(1)
	await _go(-22.2,-25)
	await _spikes(zone.guards[1].body.position-zone.position)
	# The spitter changes flanks. Close in after killing the bloom instead
	# of relying on three perfect shots from the bridge.
	var spitter = zone.guards[2]
	await _shoot(2)
	Input.action_press("garden_left")
	for tick in 130:
		if not spitter.life or spitter.body.position.distance_to(t.game.player.position)<2.35:
			break
		await t.frames(1)
	Input.action_release("garden_left")
	for lash in 3:
		if not spitter.life:
			break
		t.aim(spitter.body.position)
		await _tap("whip")
		await t.frames(25)
	if not t.check(zone.guards[1].life==0 and zone.guards[2].life==0,"cleared reef"):
		return
	if lagoon_first:
		await _go(-27,-24.4)
		await _spikes(zone.shoots[0].position)
		t.check(not zone.opened.has(zone.Gate.GROTTO) and not zone.shoots[0].rooted,"one bud alone cannot open the grotto")
	await _go(-27,-22)
	await _spikes(zone.shoots[1].position)
	await t.wait_bridge(zone.paths[zone.Gate.GROTTO])
	await _go(-27,1)
	if not t.check(skills.found==seeds+1,"found grotto seed"):
		return
	await t.snap("tide_grotto")
	await _go(-27,-51)
	if not lagoon_first:
		await _pearl(2)
		await _free_lotus(true)
		await _go(-21,-51)
	await _pearl(2)
	await _go(-27,-56.2)
	await t.wait_bridge(zone.paths[zone.Gate.LAGOON])
	await _go(-27,-77)
	if not t.check(skills.found==seeds+2,"found lagoon seed"):
		return
	await t.snap("tide_lagoon")
	if not lagoon_first:
		await t.wait_bridge(zone.paths[zone.Gate.SHORTCUT])
		await _go(-25,-77)
		Input.action_press("garden_right")
		Input.action_press("garden_down")
		for i in 520:
			if t.game.player.position.x-zone.position.x>=-4.1:
				break
			if i==210:
				await t.snap("tide_shortcut")
			await t.frames(1)
		Input.action_release("garden_right")
		Input.action_release("garden_down")
		await t.frames(6)
		if not t.check(zone.last_shore==4 and t.game.falls==0,"crossed hidden diagonal bridge"):
			return
		await _go(-4.1,-51)
	else:
		t.check(not zone.opened.has(zone.Gate.SHORTCUT),"a single flower keeps the shortcut closed")
		t.check(zone.hint(t.game.player.position-zone.position)[0]=="E","return offered near lagoon seed")
		await _tap("absorb")
		await t.frames(8)
		t.check(zone.last_shore==3 and t.game.player.position.distance_to(zone.position+Vector3(-27,0,-51))<0.24,"tide returns to the fork")
		t.check(not zone.opened.has(zone.Gate.EAST) and t.game.checkpoint==zone.position+zone.refuges[3],"return keeps the east flower puzzle and the safe checkpoint")
		await _free_lotus(false)
		await _pearl(2)
		await _go(-21,-51)
		await t.wait_bridge(zone.paths[zone.Gate.EAST])
	await _go(7,-51)
	await t.shoot(zone.position+zone.LEAF)
	await _go(8.7,-51)
	await t.frames(32)
	if not t.check(zone.leaf.opened,"acid unfolded the lily"):
		return
	await t.leap("right","tide_lily")
	await _go(14.75,-51)
	await t.leap("right","tide_bank")
	await _go(19.2,-51)
	if not t.check(t.game.falls==0 and zone.last_shore==5,"two jumps to the far bank"):
		return
	await _shoot(3)
	var blocks: int = skills.spent
	await _go(21.9,-51)
	await _tap("skill")
	await t.snap("tide_swell")
	await t.frames(42)
	t.check(skills.spent==blocks+1 and skills.guard==0,"carapace absorbed one combat hit")
	for i in [3,4]:
		if i==4:
			# Step inside the bloom’s guard after the rush has passed.
			await _go(24.85,-51)
		for shot in 6:
			if not zone.guards[i].life:
				break
			var foe = zone.guards[i]
			if foe.body.position.distance_to(t.game.player.position)<t.game.REACH:
				t.aim(foe.body.position)
				await _tap("whip")
				await t.frames(25)
			else:
				await _shoot(i)
				await t.frames(39)
	if not t.check(zone.guards[3].life==0 and zone.guards[4].life==0,"cleared cape"):
		return
	await t.wait_bridge(zone.paths[zone.Gate.CAPE])
	await _go(27,-76)
	if lagoon_first:
		await _go(24.5,-76)
		await _spikes(zone.shoots[3].position)
		t.check(not zone.complete,"the last two buds need a pearl")
	await _pearl(3)
	await _go(24.5,-76)
	await t.snap("tide_chain")
	await _spikes(zone.shoots[3].position)
	if not t.check(zone.complete and zone.held==-1,"charged both buds with one pearl"):
		return
	await t.wait_bridge(zone.paths[zone.Gate.FINISH])
	await _go(0,-80)
	await t.frames(35)
	print("Tide gardens: ",t.game.time-start," seconds")
