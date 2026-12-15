extends SceneTree
## Enter the same rising span at different times with real movement and gravity.
const DT := 1.0/60
var game
var failures := 0
var baseline := false
var folder := ""

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg=="--baseline":
			baseline = true
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	call_deferred("_run")

func _check(ok: bool,label: String):
	if not ok:
		print("FAIL ",label)
		failures += 1

func _frame(key: String):
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var filename := ("old_" if baseline else "new_")+key+".png"
	_check(root.get_texture().get_image().save_png(folder.path_join(filename))==OK,filename)

func _run():
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 6:
		await physics_frame
	game.set_physics_process(false)
	var r = game.route
	var p: CharacterBody3D = game.player
	var jammed := 0
	var complete := 0
	var fallen := 0
	# Start a fresh wave for each run. No artificial support during a miss.
	var runs := [[0,false],[30,false]]
	for tick in range(46,90,2):
		runs.append([tick,false])
		runs.append([tick,true])
	if not folder.is_empty():
		runs = [[0,false],[50,false],[50,true],[80,false]]
		game.eye.position = Vector3(-2,3.55,-13.1)+game.eye.basis.z*26
	for trial in runs:
		var link = r.bridges[0]
		link.activate()
		p.position = Vector3(-2,2.915,-8.25)
		p.velocity = Vector3.ZERO
		game.charge = 0
		game.coyote = 0
		var deep := 0
		var worst := 0
		var gap := 0.0
		var jump := 0.0
		var label := str(trial)
		link.advance(trial[0]*DT)
		for frame in 125:
			if frame==0:
				Input.action_press("garden_up")
			if trial[1]:
				if frame==5:
					Input.action_press("garden_jump")
				if frame==15:
					Input.action_release("garden_jump")
			await physics_frame
			game._walk(DT)
			r.advance(game,DT)
			var depth := 2.9-p.position.y
			jump = maxf(jump,-depth)
			if trial==[50,false] and frame==75:
				await _frame("bridge")
			deep = deep+1 if depth>0.04 else 0
			worst = maxi(deep,worst)
			gap = maxf(gap,depth)
			if p.position.z < -15.0 or p.position.y < 0.9 or deep>=45:
				break
		Input.action_release("garden_up")
		print("run ",label," longest dip ",worst," depth ",gap," peak ",jump," finish ",p.position)
		_check((jump>0.6)==trial[1],"jump input "+label)
		if not baseline and trial[0]>=46:
			_check(worst==0 and p.position.z< -15.0,"continuous crossing "+label)
		if worst>=45:
			jammed += 1
		elif p.position.y<0.9:
			fallen += 1
		elif p.position.z< -15.0:
			complete += 1
		else:
			_check(baseline,"blocked "+label)
		r.bridges.remove_at(0)
		link.free()
		r._link(-2.0,-9.7,r.BANK.z+7.65)
		r.bridges.push_front(r.bridges.pop_back())
	print("crossed ",complete," fell ",fallen," stuck ",jammed)
	_check(jammed>0 if baseline else jammed==0,"trapped landings")
	_check(fallen>0,"can miss an unbuilt path")
	await _garden()
	game._stop_effects()
	game.queue_free()
	for i in 12:
		await process_frame
	OS.delay_msec(230)
	if failures==0:
		print("PASS bridge and side flower")
	print("FAILED CHECKS ",failures)
	quit(0 if failures==0 else 1)

func _garden():
	var r = game.route
	var sun = r._open_props(game,r.SunPath)
	r.sun = sun
	var p: CharacterBody3D = game.player
	p.position = r.SUN+Vector3(21.3,0.015,-24)
	p.velocity = Vector3.ZERO
	game.acid = true
	for bug in sun.guards:
		game._damage(bug,bug.life)
	sun.advance(game,DT)
	game.target = p.position+Vector3(-1,0.7,-0.6)
	game.eye.position = game.target+game.eye.basis.z*26
	for i in 12:
		await physics_frame
	var flower: Vector3 = sun.side.global_position
	var floor_count := 0
	var space := p.get_world_3d().direct_space_state
	for i in 13:
		var at := flower+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12)*(0.81 if i<12 else 0.0)
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.12,at-Vector3.UP*0.09,1)
		if not space.intersect_ray(ray).is_empty():
			floor_count += 1
	print("flower on rock ",floor_count,"/13 at ",flower)
	_check(baseline or floor_count==13,"fully supported flower bed")
	await _frame("side_flower")
	_check(sun.contact(game,sun.side.bud),"acid response")
	for i in 221:
		sun.advance(game,DT)
	for i in 36:
		await physics_frame
	_check(baseline or (sun.side.opened and sun.side.platform.collision_layer==0),"grounded bloom")
	_check(sun.links[2].ready_to_cross and not sun.lily.opened,"independent side path")
	await _frame("side_open")
	if not baseline:
		_side_span(sun.links[2],p)

func _side_span(link, p: CharacterBody3D):
	# This span is built backwards below a rotated parent. Its true surface
	# is at y=2.9, with the short axis along world Z.
	var saved := p.global_position
	_check(link._reverse and absf(link.global_basis.z.x)>0.99,"rotated return path")
	for piece in link._courses:
		var at: Vector3 = link.to_global(piece.rest)
		p.global_position = at-Vector3.UP*0.35
		_check(link._underfoot(piece,p),"recover intersecting body on side path")
		p.global_position = at-Vector3.UP
		_check(not link._underfoot(piece,p),"leave a deep fall alone")
		p.global_position = at+Vector3.BACK*6.0
		_check(not link._underfoot(piece,p),"no catch outside path")
		p.global_position = at+Vector3.UP*0.20
		_check(not link._underfoot(piece,p),"no catch in midair")
	p.global_position = saved
	print("checked side span footprint on ",link._courses.size()," plates")
