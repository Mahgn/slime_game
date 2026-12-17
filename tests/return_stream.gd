extends "res://tests/return_play.gd"
## Staging has no gameplay effects until the bridge opens.

func _floor_at(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*2,1)
	return not root.world_3d.direct_space_state.intersect_ray(ray).is_empty()

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	var r = game.route
	var guards: int = game.bugs.size()
	var gates: int = game.gates.size()
	var checkpoint: Vector3 = game.checkpoint
	await frames(3)
	check(not r._pending,"no work before entering the sun garden")
	r.unlocked = 1
	await frames(24)
	var bells = r._ahead
	check(bells and bells.visible and not bells.can_process() and bells.bells.size()==3 and not game.grove,"bells ready without early collisions")
	check(bells.guards.is_empty() and bells.lilies.is_empty() and game.bugs.size()==guards
			and bells._post.waiting.size()==2 and not bells._post.waiting[0].body.can_process()
			and bells._buds.get_child_count()==4 and not bells._buds.get_child(0).bud.can_process(),
			"bell branches have no active buds or guards during streaming")
	game.grove = r._open_props(game,r.Grove)
	check(game.grove==bells and bells.can_process(),"bells wake at the arch")
	check(not bells._buds.is_visible_in_tree() and not bells._post.is_visible_in_tree()
			and not bells._buds.can_process() and not bells._post.can_process(),
			"crossing the arch does not unlock the branches")
	r.unlocked = 2
	await frames(3)
	var sun = r._ahead
	check(sun and sun.visible==(r._props_deadline==0) and not sun.can_process() and not r.sun and game.bugs.size()==guards,"sun path staged without sentries")
	r.sun = r._open_props(game,r.SunPath)
	guards += 2
	check(r.sun==sun and r.sun.visible and r.sun.links.size()==5 and game.bugs.size()==guards,"early entry finishes all bridges and registers sentries once")
	r._stage_props(game,r.SunPath)
	var skipped = r._ahead
	for i in 120:
		r._stage_props(game,r.Heart)
		if not r._props_deadline:
			break
		await process_frame
	var flower = r._ahead
	check(not is_instance_valid(skipped) and game.bugs.size()==guards,"practice skip discards unfinished sun props without extra sentries")
	check(not r._props_deadline and flower.is_visible_in_tree() and not flower.can_process() and not flower.glow and not game.heart,"final flower stays dormant without world light")
	game.heart = r._open_props(game,r.Heart)
	check(game.heart==flower and flower.can_process() and flower.visible and flower.glow,"final arena wakes on activation")
	r.unlocked = 3
	await frames(6)
	var dormant = r._pending
	if not check(dormant and not r._prepared and not dormant.visible and not dormant.can_process(),"staged in slices, out of play"):
		await _finish()
		return
	paused = true
	var deadline: int = dormant.build_deadline
	for i in 12:
		await process_frame
	check(dormant.build_deadline==deadline,"pause stops assembly")
	paused = false
	for i in 900:
		if r._prepared:
			break
		await process_frame
	await frames(2)
	check(r._prepared and dormant.is_visible_in_tree() and not dormant.can_process() and r.zones.is_empty()
			and r.gardens.size()==4 and r.bridges.size()==4,"complete shore is visible before unlocking, no early bridge")
	check(game.bugs.size()==guards and game.gates.size()==gates and game.checkpoint==checkpoint,"progress unchanged")
	var landing: Vector3 = dormant.position+dormant.ENTRY
	check(not _floor_at(landing),"staged shore has no physical presence")
	var sleeper = dormant.sprout
	check(sleeper and not sleeper.body.is_visible_in_tree() and not sleeper.shade.is_visible_in_tree()
			and not sleeper.body.can_process() and not game.bugs.has(sleeper),"guard and shadow already built but dormant")
	var first = r.open_zone(game,0)
	await frames(2)
	check(first==dormant and first.can_process() and first.visible and _floor_at(landing),"opening enables physics on the existing shore")
	check(game.bugs.size()==guards+5 and r.zones.size()==1 and r.bridges.size()==5,"guards join only on activation")
	check(game.bugs.has(sleeper) and sleeper.body.is_visible_in_tree() and sleeper.body.can_process()
			and sleeper.body.global_position.is_equal_approx(sleeper.post),"same guard wakes at its original world position")
	r.unlocked = 4
	await frames(8)
	var second = r._pending
	check(second and not r._prepared,"next zone follows progression")
	r.open_zone(game,1)
	await frames(2)
	check(r.zones.back()==second and second.guards.size()==5 and game.gates.has(second.briars),"early arrival finishes the right garden once")
	r.unlocked = 5
	await frames(9)
	var third = r._pending
	check(third and not r._prepared,"restart during assembly")
	await _finish()
