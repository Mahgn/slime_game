extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_lift.gd
## Compare the moving stones and the actual physics floor, including the
## frame when the temporary surfaces give way to a single continuous floor.

var failures := 0
var probes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		if failures < 8:
			print("FAIL ",label)
		failures += 1


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 10:
		await process_frame
	var links: Array = game.route.bridges.slice(0,2)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for k in links.size():
		links[k].activate(k == 1)
	# Land the real player on the first stone while the others are still
	# moving, then run across the exact frame that replaces the floor.
	var player: CharacterBody3D = game.player
	var earliest := INF
	var finish := 0.0
	for link in links:
		var times := {}
		var curves := {}
		var first: Node3D
		var last: Node3D
		for stone in link._courses:
			times[roundi(stone.duration*30.0)] = true
			curves[roundi(stone.lift_curve*10.0)] = true
			if not first or stone.delay+stone.duration < first.delay+first.duration:
				first = stone
			if not last or stone.delay+stone.duration > last.delay+last.duration:
				last = stone
		_check(times.size() >= 3 and curves.size() >= 3,"independent timings and easing")
		_check((first.rest.z < last.rest.z) == link._reverse,"wave from the active shore")
		earliest = minf(earliest,first.delay+first.duration)
		finish = maxf(finish,last.delay+last.duration)
		print("stones ",link._courses.size()," first ",first.delay+first.duration," last ",last.delay+last.duration)
	_check(earliest > 0.65 and finish > 1.8 and finish < 3.5,"readable assembly time")
	var walk_start := -1
	var moving := 0
	for frame in 235:
		await physics_frame
		for k in links.size():
			var link = links[k]
			for i in link._courses.size():
				var piece: Node3D = link._courses[i]
				var age: float = link._elapsed - piece.delay
				var landed: bool = link._elapsed >= piece.delay + piece.duration
				var at: Vector3 = link.to_global(piece.rest)
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP*0.16,at - Vector3.UP*0.16,1)
				var hit := not space.intersect_ray(ray).is_empty()
				probes += 1
				var where := "bridge %d stone %d frame %d age %.3f" % [k,i,frame,age]
				_check(hit == landed,"floor "+where)
				_check(piece.visible == (age > 0),"visibility "+where)
				_check(piece.scale.is_equal_approx(Vector3.ONE),"scale "+where)
				if age > 0 and age < 0.04:
					_check(piece.position.y < -5.0 and absf(piece.rotation.z) > 0.1,"rise "+where)
				if age > 0 and not landed and absf(piece.position.x-piece.rest.x) > 0.18:
					moving += 1
				if landed:
					_check(piece.position == piece.rest and piece.rotation.is_zero_approx(),"seat "+where)
		if frame == 37:
			paused = true
			var stone: Node3D = links[0]._courses[0]
			var pose := stone.transform
			var clock: float = links[0]._elapsed
			for i in 5:
				await process_frame
			_check(links[0]._elapsed == clock and stone.transform == pose,"pause mid-rise")
			paused = false
		if walk_start < 0 and links[0]._seated >= links[0]._courses.size()-2:
			_check(not links[0].ready_to_cross,"walk begins during assembly")
			walk_start = frame
			player.global_position = links[0].to_global(Vector3(0,0.015,-0.83))
			player.velocity = Vector3.ZERO
			Input.action_press("garden_up")
		if walk_start >= 0 and frame > walk_start+4:
			_check(player.is_on_floor(),"player grounded at frame %d" % frame)
	_check(moving > 60 and walk_start > 0,"sideways drift and early crossing")
	Input.action_release("garden_up")
	_check(player.position.z < -14.75,"walked to far bank")
	for link in links:
		_check(link.ready_to_cross and link._floor.collision_layer == 1,"completed floor")
		_check(not is_instance_valid(link._partial),"temporary floor released")
		var elapsed: float = link._elapsed
		link.activate(not link._reverse)
		link.advance(1.0)
		_check(elapsed == link._elapsed,"no replay on repeat trigger")
	game._stop_effects()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	for i in 5:
		await process_frame
	# Fixed FPS can finish ahead of the audio mixer.
	OS.delay_msec(210)
	for i in 8:
		await process_frame
	if failures == 0:
		print("PASS lift in both directions, pause, player crossing during handover and repeat trigger, ray probes ",probes)
	print("FAILED CHECKS ",failures)
	quit(0 if failures == 0 else 1)
