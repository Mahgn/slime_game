extends "res://tests/return_nursery_frame.gd"
## Full native release run. Reuse the same input and assertions as return_play.
## Run without --fixed-fps. -- --trace=PATH optionally saves raw intervals.
## -- --shots=DIR is for separate, fixed-step image comparisons only.

var _labels := ["menu","opening","crossing","grove","sun","nursery","tide","crown","heart"]
var _starts := PackedInt32Array()
var _trace := ""
var _shots := ""
var _stage := 0
var _locations := PackedVector3Array()
var _draws := PackedInt32Array()

func _test() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP needs a rendering window")
		quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="): _trace = arg.trim_prefix("--trace=")
		if arg.begins_with("--shots="): _shots = arg.trim_prefix("--shots=")
	if not _shots.is_empty(): RenderingServer.render_loop_enabled = false
	seed(34567)
	var profile = preload("res://scripts/return/menu.gd").prepare_profile()
	profile.limit_frames = false
	profile.changed.emit()
	AudioServer.set_bus_mute(0,true)
	root.mode = Window.MODE_FULLSCREEN
	await process_frame
	var title = load("res://scenes/return/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await frames(36)
	print("DISPLAY ",root.size," vsync=",DisplayServer.window_get_vsync_mode()," msaa=",root.msaa_3d," max_fps=",Engine.max_fps," hz=",DisplayServer.screen_get_refresh_rate())
	check(root.size == DisplayServer.screen_get_size(root.current_screen),"native fullscreen resolution")
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED and Engine.max_fps == 0,"VSync enabled, uncapped")
	check(root.msaa_3d == Viewport.MSAA_4X,"MSAA 4x")
	_starts.append(0)
	if _shots.is_empty():
		RenderingServer.frame_post_draw.connect(_record)
	await frames(240)
	if not _shots.is_empty(): await _capture("menu")
	if _shots.is_empty():
		RenderingServer.frame_post_draw.disconnect(_record)
		_summary("menu",_times.duplicate())
	_last = 0
	title.queue_free()
	await frames(5)
	seed(34567)
	await _play_chapter()

func frames(count: int) -> void:
	if _stage == 0 and is_instance_valid(game):
		_stage = 1
		_starts.append(_times.size())
		if _shots.is_empty(): RenderingServer.frame_post_draw.connect(_record)
	await super.frames(count)

func _record() -> void:
	var now := Time.get_ticks_usec()
	if _last:
		_times.append(now-_last)
		_locations.append(game.player.position if _stage else Vector3.ZERO)
		_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) as int)
	_last = now
	if _stage and game.route.unlocked+1 > _stage:
		_stage = game.route.unlocked+1
		_starts.append(_times.size())
		print("OPEN ",_labels[_stage]," at ",game.time," n=",_times.size())

func snap(label: String) -> void:
	if _shots.is_empty() or label not in [
			"arena", "arch", "recoil", "home", "bridge", "pair", "grove", "center_jump", "chime_center", "east_echo_jump",
			"sun", "beam", "moth_bridge", "nursery_core", "nursery_pair", "tide_grotto", "tide_lagoon",
			"crown_fork", "crown_east_bend", "crown_west_bend", "both_blooms", "open2", "heart_bloom", "arrival", "warning", "release", "first_jump", "family",
			"storm_mark", "storm_strike", "dawn_garden"]:
		await super.snap(label)
		return
	await _capture(label)

func _capture(label: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	check(root.get_texture().get_image().save_png(_shots.path_join(label+".png"))==OK,"saved "+label)

func _after_chapter() -> void:
	if _shots.is_empty():
		RenderingServer.frame_post_draw.disconnect(_record)
		check(_stage == _labels.size()-1,"reached final zone")
		_starts.append(_times.size())
		for i in range(1,_starts.size()-1):
			if _starts[i+1]>_starts[i]:
				_summary(_labels[i],_times.slice(_starts[i],_starts[i+1]))
		_summary("chapter",_times.slice(_starts[1]))
		if not _trace.is_empty():
			var file := FileAccess.open(_trace,FileAccess.WRITE)
			file.store_line("stage,us,x,y,z,draws")
			for i in range(_starts.size()-1):
				for j in range(_starts[i],_starts[i+1]):
					var p := _locations[j]
					file.store_line("%s,%d,%.2f,%.2f,%.2f,%d" % [_labels[i],_times[j],p.x,p.y,p.z,_draws[j]])
			file.close()
	var pixels := root.get_texture().get_image().get_size()
	print("RENDER ",pixels," scale=",root.scaling_3d_scale)
	var clip := root.size.min(Vector2i(roundi(root.size.y*16.0/9.0),roundi(root.size.x*9.0/16.0)))
	check(pixels.distance_to(clip) < 2.0 and is_equal_approx(root.scaling_3d_scale,1.0),"native 16:9 render")
	await _finish()
