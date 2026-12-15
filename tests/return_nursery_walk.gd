extends "return_garden_input.gd"

func play(trial, garden) -> void:
	t = trial
	game = t.game
	zone = garden
	start = zone.position
	var before: int = game.skills.found
	var began: float = game.time

	if not await _go(0,0): return
	await t.snap("nursery_core")
	await _sip()
	if not t.check(game.skills.core and not zone.relic.visible,"core unlocks second action"): return

	if not await _go(-21.8,0): return
	if not await _defeat(zone.sprout): return
	if not await _go(-25,0): return
	await _sip()
	if not t.check(game.skills.known==1 and game.skills.active==1,"absorbed stone spikes from sprout"): return
	if not await _go(-26,-1.8): return
	await _spikes(zone.FIRST)
	if not t.check(zone._first.rooted,"one wave roots first bud"): return
	if not await _go(-27.5,-25): return
	if not t.check(game.player.is_on_floor(),"walked straight to the pair"): return
	await t.snap("nursery_pair")
	await _spikes(zone._pair[1].position)
	if not t.check(zone._pair[1].rooted,"paired buds caught together"): return

	if not await _go(-33.5,-25): return
	await _acid(zone.WEST_BUD)
	await t.frames(33)
	if not t.check(zone.west_leaf.opened,"acid opened western lily"): return
	await t.leap("left","nursery_west")
	if not await _go(-38.1,-25): return
	await t.leap("left","")
	if not await _go(-48,-25): return
	if not t.check(game.skills.found==before+1,"found seed beyond western lily"): return
	if not await _go(-41.5,-25): return
	await t.leap("right","")
	if not await _go(-36.9,-25): return
	await t.leap("right","")

	if not await _go(-7,-25): return
	var combos: int = game.skills.combos
	await _acid(Vector3(-0.9,0,-25))
	if not await _go(-5.4,-25): return
	await _spikes(Vector3(-0.9,0,-25),"nursery_combo")
	if not t.check(zone.court[0].life==0 and game.skills.combos>combos,"acid amplifies spikes"): return
	if not await _go(-2,-25): return
	await _acid(zone.court[1].body.position-start)
	Input.action_press("garden_jump")
	for i in 60:
		if game.shot_cd<=0: break
		await t.frames(1)
	await t.shoot(zone.court[1].body.position)
	Input.action_release("garden_jump")
	await t.frames(59)
	if not await _defeat(zone.court[1]): return
	if not await _go(27,-25): return
	if not await _go(27,-26.8): return
	await _acid(zone.AMBER)
	if not t.check(not zone._amber.husk and not zone.pool_leaf.visible,"acid strips husk without raising leaf"): return
	await _spikes(zone.AMBER)
	if not await _go(27,-33.5): return
	if not t.check(zone.pool_leaf.visible and zone.pool_leaf.opened,"spikes raise the crossing"): return
	await t.leap("up","nursery_pool")
	if not await _go(27,-38.9): return
	await t.leap("up","")

	if not await _go(27,-45.5): return
	await _acid(Vector3(27,0,-50))
	if not await _go(27,-45.9): return
	if not await _go(28.4,-47.9): return
	await _spikes(Vector3(27,0,-51.25),"",true)
	if not t.check(zone.ridge[0].life==0 and zone.ridge[1].life==1,"spike line pierces both sprouts once"): return
	if not await _go(28.4,-49.4): return
	if not await _defeat(zone.ridge[1]): return
	if not await _go(30.8,-48.65): return
	var far_bud := Vector3(34,0,-51.85)
	await _acid(far_bud)
	await _spikes(far_bud)
	if not t.check(zone._hidden[1].rooted,"diagonal wave opened hidden passage"): return
	if not await _go(31,-51): return
	if not await _go(53,-51): return
	await t.snap("nursery_maple")
	if not t.check(game.skills.found==before+2,"found the maple seed"): return

	if not await _go(4,-51): return
	if not await _go(2,-49): return
	await _acid(zone.HEART)
	await _spikes(zone.HEART)
	if not t.check(zone._cross[0].rooted and not zone.complete,"first seam stays lit"): return
	if not await _go(-2,-49): return
	await _spikes(zone.HEART,"nursery_lattice")
	if not t.check(zone.complete,"second seam lights the exit"): return
	if not await _go(0,-51): return
	if not await _go(0,-80): return
	await t.frames(35)
	print("nursery elapsed=",game.time-began," hp=",game.health)
