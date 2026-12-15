extends SceneTree
## Matched views and quick starts. The full input walkthrough lives in return_echo.
var game
var zone
var errors := 0
var out := ""
var preview := ""
var baseline := false
var west_first := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--try="):
			preview = arg.trim_prefix("--try=")
		if arg=="--baseline":
			baseline = true
		if arg=="--west-first":
			west_first = true
	call_deferred("_start")

func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ",label)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _finish() -> void:
	game._stop_effects()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await _frames(12)
	# Allow the mixer to release short sounds even at fixed FPS in headless mode.
	OS.delay_msec(260)
	await _frames(8)
	quit(1 if errors else 0)

func _move(point: Vector3) -> void:
	game.checkpoint = zone.position + point + Vector3.UP*0.04
	game.player.position = game.checkpoint
	game.player.velocity = Vector3.ZERO
	game.target = game.checkpoint + Vector3(0,0.7,-1.08)
	game.eye.position = game.target + game.eye.basis.z*26

func _shot(key: String, point: Vector3) -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		return
	_move(point)
	await _frames(8)
	await RenderingServer.frame_post_draw
	var file := out.path_join(key+".png")
	_check(root.get_texture().get_image().save_png(file)==OK,file)

func _wing(side: int, step: int) -> void:
	if side==0:
		zone.charged[step] = true
	else:
		if preview:
			zone.rows[2*step+1].strip()
		else:
			zone.splash(zone.PAIRS[step][1])
		for i in 2:
			zone.rows[2*step+i].rooted = true
	if preview or baseline:
		zone._connect_wings()
	else:
		zone._answer(1)

func _practice(fork: Vector3, hub: Vector3) -> void:
	# Pre-open the approach as well so the player can retrace a solved wing.
	for side in 2:
		if preview!="both" and preview!=("west" if side==0 else "east"):
			continue
		for step in 2:
			var sentry = zone.patrol[2*side+step]
			sentry.life = 0
			sentry.eaten = true
			sentry.body.collision_layer = 0
			sentry.body.hide()
			sentry.shade.hide()
			_wing(side,step)
		zone.ridge[side].activate()
	for bridge in zone.paths:
		bridge.advance(4.0)
	_move(fork if preview=="fork" else hub)
	if DisplayServer.get_name()=="headless":
		await _frames(60)
		_check_display()
		_check(game.player.is_on_floor(),"grounded at "+preview)
		_check(zone.loop[0].ready_to_cross==(preview=="west" or preview=="both"),"west bridge")
		_check(zone.loop[1].ready_to_cross==(preview=="east" or preview=="both"),"east bridge")
		_check(zone._live(3)==(preview=="both"),"central socket")
		print("Practice ",preview,". Failures ",errors)
		await _finish()

func _check_display() -> void:
	if baseline:
		return
	var twin: MeshInstance3D = zone.spires
	_check(twin.mesh.get_surface_count()==1,"single batch for both paths and four sources")
	var shader := twin.get_active_material(0) as ShaderMaterial
	var strength: Vector2 = shader.get_shader_parameter("charge")
	var sources: Vector4 = shader.get_shader_parameter("sources")
	_check(sources == Vector4(float(zone.charged[0]),float(zone.charged[1]),
		float(zone.rows[0].rooted),float(zone.rows[2].rooted)),"two independent cues per wing")
	for side in 2:
		var active: bool = zone.circuit[side]
		_check(strength[side]==float(active),"current corresponds to the side")
		for i in 2:
			_check(zone.spires._glows[side*2+i].visible==active,"matching beacon on both landings")
			var lamp: MeshInstance3D = zone.spires._gems[side*2+i]
			var height: float = lamp.position.y-zone.spires._roots[side*2+i].y
			_check((height>0.8)==active,"lit crystal rises")

func _start() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _frames(6)
	game.acid = true
	game.battled = true
	game.skills.core = true
	game.skills.known = 2
	game.skills.equip(2)
	var route = game.route
	for i in 2:
		route._link(route.ECHO.x,route.ECHO.z-i*100-84,route.ECHO.z-i*100-92)
	zone = route.open_zone(game,2)
	route.unlocked = 6
	route.landed = 6
	var fork := Vector3(0,0,-27)
	var hub := Vector3(-2,0,-51.8)
	if preview:
		await _practice(fork,hub)
		return
	var fx := AudioServer.get_bus_index(&"Effects")
	var muted := AudioServer.is_bus_mute(fx)
	var level := AudioServer.get_bus_volume_db(fx)
	AudioServer.set_bus_mute(fx, false)
	AudioServer.set_bus_volume_db(fx, 0)
	_move(fork)
	await _frames(52)
	_check_display()
	await _shot("fork",fork)
	await _shot("hub_off",hub)
	var first := 0 if west_first else 1
	for pass_no in 2:
		var side := first if pass_no==0 else 1-first
		var part := "west" if side==0 else "east"
		var state := part if pass_no==0 else "both"
		_wing(side,0)
		await _frames(16)
		_check_display()
		_check(not zone.circuit[side] and not zone._live(3),"one task cannot power "+part)
		await _shot(part+"_half",Vector3(-25 if side==0 else 25,0,-50))
		_wing(side,1)
		if not baseline:
			var music = game.music
			if pass_no==0:
				_check(music._accent==music.Accent.SPIRE, "first tower sounds alone")
				_check(is_equal_approx(music._lead.pitch_scale, pow(2.0,-5.0/12.0) if side==0 else 1.0), "tower note "+part)
			else:
				_check(music._accent==music.Accent.CROSSING,"second tower completes the phrase")
		await _frames(170)
		_check(zone.circuit[side] and zone.loop[side].ready_to_cross,"loop "+part)
		_check(zone.spine.ready_to_cross,"return path available")
		_check(zone._live(3)==(pass_no==1) and not zone.exit.ready_to_cross,"socket before exit")
		zone.retry()
		_check_display()
		_check(zone.circuit[side],"wing survives retry")
		await _shot(part+"_full",Vector3(-25 if side==0 else 25,0,-50))
		await _shot("hub_"+state,hub)
		await _shot("fork_"+state,fork)
		await _shot("bridge_"+state,Vector3(0,0,-37))
	if not baseline:
		var flow: ShaderMaterial = zone.spires.get_active_material(0)
		var before: float = flow.get_shader_parameter("phase")
		paused = true
		await _frames(5)
		_check(flow.get_shader_parameter("phase")==before,"pause freezes current")
		paused = false
	AudioServer.set_bus_volume_db(fx, level)
	AudioServer.set_bus_mute(fx, muted)
	print("Twins ", "west" if west_first else "east"," first. Failures ",errors)
	await _finish()
