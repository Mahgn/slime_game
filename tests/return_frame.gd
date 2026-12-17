extends SceneTree
## Run with --disable-vsync --windowed --resolution 1920x1080.
## Use --fixed-fps 60 for one physics tick per draw or 30 for a two-tick stress run.
## Compare the same file against both packs. Screenshots are outside the sample.
const WARM := 48
const FRAMES := 180
var game
var failed := false
var start := 0
var sim_ms := 0.0
var out := ""

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP return_frame requires a rendering window")
		quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	run.call_deferred()

func _begin_frame() -> void:
	if not start:
		start = Time.get_ticks_usec()

func _end_frame() -> void:
	sim_ms = (Time.get_ticks_usec()-start)*0.001
	start = 0

func run() -> void:
	seed(34567)
	var profile = preload("res://scripts/return/menu.gd").prepare_profile()
	profile.limit_frames = false
	profile.changed.emit()
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	await process_frame
	root.unresizable = true
	root.size = Vector2i(1920,1080)
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	physics_frame.connect(_begin_frame)
	RenderingServer.frame_pre_draw.connect(_end_frame)
	var before := Time.get_ticks_usec()
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	print("SETUP ms=", (Time.get_ticks_usec()-before)*0.001, " resolution=",root.size)
	var route = game.route
	# Drive the same preparation slices explicitly to time them independently.
	route.set_process(false)
	await sample("garden")
	game.acid = true
	game.battled = true
	route.sun = route._open_props(game,route.SunPath)
	land(route.SUN+route.SunPath.ENTRY,3)
	for index in route.REGIONS.size():
		var label: String = route.REGIONS[index]
		await prepare(label,index)
		if not route._prepared:
			failed = true
			break
		var t := Time.get_ticks_usec()
		var zone = route.open_zone(game,index)
		print("OPEN ", label, " ms=", (Time.get_ticks_usec()-t)*0.001)
		land(zone.position+zone.ENTRY,4+index)
		await sample(label)
	call_group(&"garden_music", &"silence")
	game._stop_effects()
	RenderingServer.viewport_set_measure_render_time(rid,false)
	game.queue_free()
	for drain in 36:
		await process_frame
		OS.delay_msec(10)
	quit(1 if failed else 0)

func land(at: Vector3, index: int) -> void:
	game.route.unlocked = index
	game.route.landed = index
	# Stay on the same shore during long preparation runs under enemy fire.
	game.invulnerable = 120.0
	game.checkpoint = at
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.target = at
	game._camera(5.0)

func prepare(label: String,index: int) -> void:
	var slices: Array[float] = []
	var intervals: Array[float] = []
	for i in 12:
		await process_frame
		await RenderingServer.frame_post_draw
	var last := Time.get_ticks_usec()
	while not game.route._prepared and slices.size()<1200:
		await process_frame
		var before := Time.get_ticks_usec()
		game.route.prepare_next(game,index)
		slices.append((Time.get_ticks_usec()-before)*0.001)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append((now-last)*0.001)
		last = now
	print("BUILD ",label," total_ms=",snappedf(slices.reduce(func(a,b): return a+b,0.0),0.01))
	stats(label,"slice_ms",slices)
	stats(label,"stream_frame_ms",intervals)

func sample(label: String) -> void:
	var rid := root.get_viewport_rid()
	var traces := {"frame_ms":[],"sim_ms":[],"gpu_ms":[],"calls":[],"primitives":[]}
	var last := Time.get_ticks_usec()
	for frame in range(-WARM,FRAMES):
		match frame:
			8: Input.action_press("garden_up")
			20: Input.action_release("garden_up")
			22: Input.action_press("garden_right")
			31: Input.action_release("garden_right")
			42: Input.action_press("garden_jump")
			54: Input.action_release("garden_jump")
			105: Input.action_press("garden_left")
			114: Input.action_release("garden_left")
			117: Input.action_press("garden_down")
			129: Input.action_release("garden_down")
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame>=0:
			traces.frame_ms.append((now-last)*0.001)
			if sim_ms>0.0:
				traces.sim_ms.append(sim_ms)
			var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
			if gpu>0.0:
				traces.gpu_ms.append(gpu)
			traces.calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			traces.primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		last = now
	print("LAND ",label," position=",game.player.position," falls=",game.falls," nodes=",get_node_count())
	for metric in traces:
		stats(label,metric,traces[metric])
	if not game.player.is_on_floor() or game.falls!=0:
		failed = true
	if out and root.get_texture().get_image().save_png(out+"/"+label+".png")!=OK:
		failed = true

func stats(label: String,metric: String,values: Array) -> void:
	values.sort()
	var n := values.size()
	if n:
		print("METRIC ",label," ",metric," n=",n," p50=",snappedf(values[n/2],0.001),
			" p95=",snappedf(values[int(n*0.95)],0.001)," max=",snappedf(values.back(),0.001))
