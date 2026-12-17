extends "res://tests/return_play.gd"
## Real-time rendering benchmark. Use --windowed --resolution 1920x1080
## without --fixed-fps. Verify VSync with -- --sync, or use --disable-vsync
## for throughput. Use -- --sync --native to test the full monitor resolution.
## Append -- --paced for the in-game frame limit.

var _times := PackedInt64Array()
var _last := 0
var _built := -1

func _initialize() -> void:
	_test.call_deferred()

func _test() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP needs a rendering window")
		quit()
		return

	seed(34567)
	var profile = preload("res://scripts/return/menu.gd").prepare_profile()
	# Exercise the menu setting in memory only, independent of the player's save.
	profile.limit_frames = OS.get_cmdline_user_args().has("--paced")
	profile.changed.emit()
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	await process_frame
	root.unresizable = true
	if OS.get_cmdline_user_args().has("--native"):
		root.mode = Window.MODE_FULLSCREEN
		await process_frame
	else:
		root.size = Vector2i(1920,1080)
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	route.sun = route._open_props(game,route.SunPath)
	route.prepare_next(game,0)
	var zone = route.open_zone(game,0)
	route.unlocked = 4
	route.landed = 4
	game.checkpoint = zone.position+zone.ENTRY
	game.player.position = game.checkpoint
	game.target = game.checkpoint
	game._camera(5.0)
	if OS.get_cmdline_user_args().has("--native"):
		check(root.size == DisplayServer.screen_get_size(root.current_screen),"native fullscreen resolution")
	print("DISPLAY ",root.size," vsync=",DisplayServer.window_get_vsync_mode()," msaa=",root.msaa_3d," max_fps=",Engine.max_fps," hz=",DisplayServer.screen_get_refresh_rate())
	if OS.get_cmdline_user_args().has("--sync"):
		check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED,"VSync enabled")
	if profile.limit_frames:
		check(Engine.max_fps == 75 and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "75 FPS mode")
	RenderingServer.frame_post_draw.connect(_record)
	await frames(24)
	await preload("res://tests/return_nursery_walk.gd").new().play(self,zone)
	RenderingServer.frame_post_draw.disconnect(_record)
	# Read back after sampling. ViewportTexture.get_size() includes canvas
	# scaling on this renderer, while get_image() gives the actual pixels.
	if OS.get_cmdline_user_args().has("--native"):
		var pixels := root.get_texture().get_image().get_size()
		print("RENDER ",pixels," scale=",root.scaling_3d_scale)
		var clip := root.size.min(Vector2i(roundi(root.size.y*16.0/9.0),roundi(root.size.x*9.0/16.0)))
		check(pixels.distance_to(clip) < 2.0 and is_equal_approx(root.scaling_3d_scale,1.0),"native 16:9 render")
	check(zone.complete and game.skills.found==2 and game.falls==0,"nursery with both seeds, no falls")
	check(_built>=0, "next region prepared")
	if _times.size() > 0:
		_summary("all",_times.duplicate())
		if _built > 0 and _built < _times.size():
			_summary("stream",_times.slice(0,_built))
			_summary("walk",_times.slice(_built))
	await _finish()

func _record() -> void:
	var now := Time.get_ticks_usec()
	if _last:
		_times.append(now-_last)
	_last = now
	if _built < 0 and game.route.unlocked == 4 and game.route._prepared:
		_built = _times.size()

func _summary(label: String, sample: PackedInt64Array) -> void:
	# Worst throughput across every consecutive set of 60 real frames.
	var window := 0
	var worst := 0
	for i in sample.size():
		window += sample[i]
		if i >= 60:
			window -= sample[i-60]
		if i >= 59:
			worst = maxi(worst,window)
	sample.sort()
	var elapsed := 0
	var on_time := 0
	var slow := 0
	var late := 0
	var n := sample.size()
	for us in sample:
		elapsed += us
		if us * 60 <= 1000000:
			on_time += 1
		# Halfway between two and three refresh periods on a 120 Hz screen.
		if us * 48 > 1000000:
			late += 1
		if us > 33333:
			slow += 1
	print("REALTIME %s n=%d sec=%.2f fps=%.2f p50=%.3f p95=%.3f p99=%.3f max=%.3f within60=%.2f%% over33=%d over20.83=%d min60=%.2f" % [
		label,n,elapsed*0.000001,n*1000000.0/elapsed,sample[ceili(n*0.5)-1]*0.001,
		sample[ceili(n*0.95)-1]*0.001,sample[ceili(n*0.99)-1]*0.001,sample[n-1]*0.001,
		100.0*on_time/n,slow,late,60000000.0/worst if worst else 0.0])
