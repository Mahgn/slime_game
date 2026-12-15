extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_leaves.gd
const Litter = preload("res://scripts/return/leaf_litter.gd")
const Garden = preload("res://scripts/return/garden.gd")
const DT := 1.0 / 60.0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _contact(game, actor: Node3D, garden: Garden, leaf: Litter.Leaf, label: String) -> void:
	var start := leaf.pos
	var foot := garden.to_global(start)
	var kicks := leaf.kicks
	actor.global_position = foot + Vector3.UP
	await _frames(2)
	actor.global_position += Vector3.RIGHT * 0.06
	await _frames(1)
	actor.global_position = foot
	await _frames(3)
	_check(leaf.pos == start and leaf.kicks == kicks, label + " jump and idle")
	actor.global_position += Vector3.RIGHT * 0.048
	await _frames(1)
	_check(leaf.state == Litter.KICK and leaf.kicks == kicks + 1, label + " contact")
	var peak := 0.0
	for i in 64:
		await process_frame
		peak = maxf(peak, leaf.pos.y - start.y)
	_check(peak > 0.27 and peak < 1.2 and leaf.pos.x > start.x + 0.35, label + " forward arc")
	_check(leaf.state == Litter.REST and leaf.pos.y == start.y, label + " settles back")
	var stop := leaf.pos
	await _frames(15)
	_check(leaf.pos == stop and leaf.kicks == kicks + 1, label + " no repeated kicks")
	print(label, " lift=", peak, " displacement=", stop - start)


func _cycle(garden: Garden) -> void:
	var litter := garden.leaves
	var branch := litter.trees[0]
	var count := litter.items.size()
	var falls := 0
	var lands := 0
	var lost := 0
	var carried := 0
	var origins := {}
	# Exercise multiple complete cycles without moving the camera.
	for frame in 3600:
		litter.tick(DT, frame * DT, garden.global_transform, branch.root, null)
		for leaf in branch.leaves:
			var before: int = origins.get(leaf.index, [leaf.state,leaf.pos])[0]
			if before != leaf.state and leaf.state == Litter.FALL:
				falls += 1
				var distance := INF
				for point in branch.tips:
					distance = minf(distance, point.distance_to(leaf.pos))
				_check(distance < 0.45, "drops from crown")
			if before == Litter.FALL and leaf.state == Litter.REST:
				lands += 1
				_check(litter._ground(leaf.pos) != null, "must have a floor")
				var tip: Vector3 = origins[leaf.index][1]
				if Vector2(leaf.pos.x - tip.x, leaf.pos.z - tip.z).length() > 0.4:
					carried += 1
			if before == Litter.FALL and leaf.state == Litter.LOST:
				lost += 1
				_check(litter._ground(leaf.pos) == null, "falls beyond rim")
			if not origins.has(leaf.index) or before != leaf.state:
				origins[leaf.index] = [leaf.state, leaf.pos]
	_check(litter.items.size() == count and litter.multimesh.instance_count == count, "fixed pool")
	_check(falls >= 14 and falls < 70 and lands >= 5 and carried >= 4, "occasional wind-driven descent")
	print("60s one maple drops=", falls, " landed=", lands, " drifted=", carried, " over rim=", lost)
	var stray := branch.leaves.back() as Litter.Leaf
	stray.pos = Vector3(-10.0, stray.plane + 0.04, 4)
	stray.state = Litter.FALL
	stray.velocity = Vector3.ZERO
	for frame in 15:
		litter.tick(DT, frame * DT, garden.global_transform, branch.root, null)
	_check(stray.state == Litter.LOST and stray.pos.y < stray.plane - 0.05, "no invisible plane")
	for frame in 400:
		litter.tick(DT, frame * DT, garden.global_transform, branch.root, null)
	_check(stray.pos.x > -9.0, "recycled after falling into clouds")


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	var garden: Garden = game.world.garden
	await _frames(3)
	var fall := garden.leaves.items[0]
	var pose := fall.pos
	paused = true
	await _frames(8)
	_check(pose == fall.pos, "pause")
	garden.hide()
	paused = false
	await _frames(8)
	_check(pose == fall.pos, "hidden")
	garden.show()
	await _frames(8)
	_check(pose != fall.pos, "resume")
	# Place three existing leaves on known clear spots, one per actual actor.
	var actors := [game.player, game.family[0], game.bugs[0].body]
	for i in actors.size():
		var leaf := garden.leaves.items[i + 4]
		leaf.pos = Vector3(-2.7 + i * 1.85, leaf.plane, 4.12)
		leaf.life = 30.0
		await _contact(game, actors[i], garden, leaf, ["hero", "family", "beetle"][i])
	_cycle(garden)
	for region in game.route.REGIONS.size():
		game.route.open_zone(game, region)
	var trees := 0
	var total := 0
	for area in [game.world] + game.route.gardens:
		var litter: Litter = area.garden.leaves
		trees += litter.trees.size()
		total += litter.items.size()
		if not litter.items.is_empty():
			_check(area.garden.get_node("LeafFall").multimesh == litter.multimesh, "one batch per garden")
		for branch in litter.trees:
			_check(not branch.tips.is_empty() and branch.leaves.size() <= 23, "bounded per tree")
			for leaf in branch.leaves:
				_check(leaf.pos.is_finite() and (leaf.state != Litter.REST or litter._ground(leaf.pos) != null), "finite and supported")
	print("trees=", trees, " leaves=", total)
	_check(trees >= 40 and total > 500, "across the chapter")
	game._stop_effects()
	game.queue_free()
	await _frames(8)
	print("FAILED CHECKS ", failures)
	quit(0 if failures == 0 else 1)
