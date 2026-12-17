extends SceneTree
## Drive the actual Controls. Also runs against --main-pack without test dependencies.
const SIZES := {"menu": Vector2i(1280,720), "menu_wide": Vector2i(1440,810)}
var mode := "menu_headless"
var out := ""
var failed := 0
var settings
var fixture: String

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
	_run.call_deferred()

func check(ok: bool, label: String) -> bool:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)
	return ok

func frames(count: int) -> void:
	for i in count:
		await process_frame

func snap(label: String) -> void:
	if not SIZES.has(mode):
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var err := frame.save_png(out.path_join(mode+"_"+label+".png"))
	check(err == OK and frame.get_size() == SIZES[mode], "saved "+label+" "+str(frame.get_size()))

func item(id: String) -> Control:
	if not current_scene:
		return null
	for control: Control in current_scene.find_children(id,"Control",true,false):
		if control.is_visible_in_tree():
			return control
	return null

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await frames(14)

func test_title_focus() -> void:
	var play := item("Play")
	var guide := item("Guide")
	var motion := InputEventMouseMotion.new()
	motion.position = guide.get_global_transform_with_canvas() * (guide.size * 0.5)
	motion.global_position = motion.position
	motion.relative = Vector2(0, 3)
	root.push_input(motion, true)
	await frames(2)
	check(guide.has_focus(), "pointer selects Guide")
	await key(KEY_UP)
	check(item("Settings").has_focus() and guide.get_theme_color("font_hover_color") == guide.get_theme_color("font_color"),
			"keyboard selection clears stale hover highlight")
	await key(KEY_UP)
	check(play.has_focus(), "return to Play by keyboard")

func tap_hero() -> void:
	var garden = current_scene.get_node("Garden")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = garden.camera.unproject_position(garden.hero.global_position + Vector3.UP*0.48)
		root.push_input(event, true)
	await frames(23)

func click(id: String, x := 0.5, hold_frames := 0) -> void:
	var control := item(id)
	if not check(control != null,"click "+id):
		return
	var point := control.get_global_transform_with_canvas() * (control.size * Vector2(x,0.5))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)
		await process_frame
		if down and hold_frames>0:
			await frames(hold_frames)
			check(item(id)!=null,"still in menu until mouse release on "+id)
	await frames(14)

func levels() -> Vector3:
	return Vector3(settings.master_volume,settings.ambience_volume,settings.effects_volume)

func slider_levels() -> Vector3:
	var values := Vector3.ZERO
	for i in 3:
		var slider := item(["Master","Music","Effects"][i]) as HSlider
		if check(slider != null,"audio slider "+str(i)):
			values[i] = slider.value / 100.0
	return values

func mixer_matches(values: Vector3) -> bool:
	for i in 3:
		var bus := AudioServer.get_bus_index(["Master","Ambience","Effects"][i])
		if bus < 0 or AudioServer.is_bus_mute(bus) != is_zero_approx(values[i]):
			return false
		if values[i] > 0 and not is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bus)),values[i]):
			return false
	return true

func test_settings() -> void:
	var initial := levels()
	var startup_limit := Engine.max_fps
	var startup_sync := DisplayServer.window_get_vsync_mode()
	await click("Settings")
	check(slider_levels().is_equal_approx(initial),"sliders match settings")
	await key(KEY_LEFT)
	check(slider_levels().x < initial.x,"keyboard changes volume")
	await click("Master",0)
	check(AudioServer.is_bus_mute(0),"zero silences master")
	await click("Master",0.26)
	await click("Fullscreen")
	await click("Frequency")
	await key(KEY_ESCAPE)
	check(not settings.limit_frames and Engine.max_fps == startup_limit and DisplayServer.window_get_vsync_mode() == startup_sync,
			"Escape leaves frame pacing unchanged")
	check(item("Play") != null and not settings.fullscreen and levels() == initial and mixer_matches(initial),
			"Escape discards audio and window changes")
	await click("Settings")
	await click("Master",0.73)
	await click("Music",0.32)
	await click("Effects",0.82)
	var chosen := slider_levels()
	check(chosen.x < 1 and chosen.y < 0.6 and chosen.z < 1 and chosen.min_axis_index() == 1,
			"pointer updates all sliders independently")
	await click("Frequency")
	await snap("settings")
	await click("Hints")
	var fullscreen := DisplayServer.get_name() == "headless" or mode == "menu_display"
	if fullscreen:
		await click("Fullscreen")
	if not check(settings._settings_path == fixture,"apply only to isolated file"):
		return
	await click("Apply")
	await frames(24)
	check(item("Play") != null and levels().is_equal_approx(chosen) and mixer_matches(chosen),
			"Apply returns to title and updates audio buses")
	check(settings.load_settings(fixture) == OK and levels().is_equal_approx(chosen)
			and settings.fullscreen == fullscreen and settings.limit_frames and not settings.show_hints,"saved settings survive reload")
	if DisplayServer.get_name() != "headless":
		check(Engine.max_fps == 75 and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED,
				"frame limit active after apply and reload")
	if mode == "menu_display":
		await frames(24)
		check(root.mode == Window.MODE_FULLSCREEN,"real fullscreen applied")
		await click("Settings")
		await click("Fullscreen")
		await click("Apply")
		await frames(24)
		check(root.mode == Window.MODE_WINDOWED,"real window restored")
		fullscreen = false
	await click("Settings")
	await click("Defaults")
	check(slider_levels().is_equal_approx(initial) and item("Hints").button_pressed and not item("Frequency").button_pressed,"defaults preview")
	await click("Back")
	check(levels().is_equal_approx(chosen) and mixer_matches(chosen) and settings.fullscreen == fullscreen and not settings.show_hints,
			"Back discards defaults")
	check(settings.limit_frames, "Back keeps frame limit")
	await click("Settings")
	await click("Frequency")
	await click("Apply")
	await frames(24)
	check(settings.load_settings(fixture) == OK and not settings.limit_frames and Engine.max_fps == startup_limit
			and DisplayServer.window_get_vsync_mode() == startup_sync, "restored screen pacing and saved choice")

func fresh_start(previous: int, action: String) -> bool:
	var game = current_scene
	if not check(game != null and game.scene_file_path == "res://scenes/return/hunt.tscn"
			and game.get_instance_id() != previous and not paused,action+" starts the route"):
		return false
	check(game.checkpoint == game.chase.START and game.health == game.HEARTS and not game.acid and not game.won,
			action+" starts at the garden with full health and no acid")
	check(game.cast == 0 and game.whip_cd == 0 and game.shot_cd == 0,action+" does not trigger an attack")
	return true

func test_game() -> void:
	var previous := current_scene.get_instance_id()
	if SIZES.has(mode):
		scene_changed.connect(snap.bind("play"),CONNECT_ONE_SHOT)
	await click("Play",0.5,6)
	if not fresh_start(previous,"Play"):
		return
	var game = current_scene
	var hud := game.find_child("HUD",true,false)
	check(hud != null and hud._hint().is_empty(),"hints can be hidden")
	await key(KEY_ESCAPE)
	var frozen: float = game.time
	check(paused and item("Resume") != null and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,"pause opens")
	await snap("pause")
	await click("Settings")
	await click("Music",0.9)
	await key(KEY_R)
	check(paused and item("Apply") != null and item("Confirm") == null,"R does not disrupt settings")
	await key(KEY_ESCAPE)
	check(paused and item("Resume") != null,"settings returns to pause")
	await click("Settings")
	await click("Hints")
	await click("Apply")
	check(paused and hud != null and hud._hint()==["WASD","Движение"],"Apply in pause restores controls")
	await click("Guide")
	check(paused and item("Back") != null,"controls open while paused")
	await key(KEY_ESCAPE)
	check(paused and root.gui_get_focus_owner() == item("Guide"),"Escape restores focus to controls")
	await click("Home")
	await snap("confirm")
	check(item("Stay") != null and root.gui_get_focus_owner() == item("Stay"),"return defaults to staying")
	await click("Stay")
	check(paused and game == current_scene and game.time == frozen and item("Resume") != null,
			"submenus and cancelled return preserve frozen game")
	await click("Resume")
	check(not paused and game.time > frozen and game.cast == 0.0,"resume without accidental attack")
	Input.action_press("garden_right")
	for i in 12:
		await physics_frame
	Input.action_release("garden_right")
	check(game.player.position.x > game.chase.START.x,"moved away from the start")
	await key(KEY_R)
	check(paused and current_scene == game and item("Stay") != null and root.gui_get_focus_owner() == item("Stay"),
			"R while playing pauses and defaults to staying")
	await key(KEY_R)
	check(paused and current_scene == game and item("Confirm") != null,"a second R cannot confirm")
	await key(KEY_ESCAPE)
	check(not paused and current_scene == game and game.player.position.x > game.chase.START.x,
			"Escape from direct R resumes the same run")
	await key(KEY_ESCAPE)
	frozen = game.time
	await key(KEY_R)
	check(paused and current_scene == game and item("Stay") != null and root.gui_get_focus_owner() == item("Stay"),
			"R during pause asks before restarting")
	await key(KEY_ENTER)
	check(paused and current_scene == game and item("Resume") != null and game.time == frozen,
			"Enter cancels and leaves the pause open")
	await click("Restart")
	await snap("restart")
	check(item("Stay") != null and root.gui_get_focus_owner() == item("Stay"),"restart defaults to staying")
	await key(KEY_ESCAPE)
	check(paused and current_scene == game and root.gui_get_focus_owner() == item("Restart"),
			"Escape cancels restart and keeps the same run")
	previous = game.get_instance_id()
	await click("Restart")
	await click("Confirm")
	if not fresh_start(previous,"Confirmed restart"):
		return
	previous = current_scene.get_instance_id()
	await key(KEY_R)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	if not fresh_start(previous,"Confirmed R"):
		return
	hud = current_scene.find_child("HUD",true,false)
	check(hud != null and hud._hint()==["WASD","Движение"],"control setting survives both restarts")
	await key(KEY_ESCAPE)
	await click("Home")
	await click("Confirm")
	check(not paused and item("Play") != null and root.gui_get_focus_owner() == item("Play"),
			"confirmed return restores title")
	await key(KEY_ESCAPE)
	check(item("Quit") != null and root.gui_get_focus_owner() == item("Quit"),"Escape selects exit")

func _run() -> void:
	if not check(change_scene_to_file("res://scenes/return/title.tscn") == OK,"load title"):
		quit(1)
		return
	await frames(4)
	settings = root.get_node_or_null("GameSettings")
	if not check(settings != null and item("Play") != null,"title and settings ready"):
		quit(1)
		return
	fixture = (out if not out.is_empty() else "user://").path_join("%s_%s_%s.cfg" % [mode,OS.get_process_id(),Time.get_ticks_usec()])
	settings.load_settings(fixture)
	if SIZES.has(mode):
		root.mode = Window.MODE_WINDOWED
		root.size = SIZES[mode]
	await frames(65)
	check(root.gui_get_focus_owner() == item("Play") and item("Quit") != null,"default play focus and exit")
	check(current_scene.find_children("*","Button",true,false).size() == 4
			and item("Settings") != null and item("Guide") != null,
			"title has just Play, Settings, Guide and Quit")
	await snap("title")
	await test_title_focus()
	await tap_hero()
	var garden = current_scene.get_node("Garden")
	check(garden.hero.position.y > garden.REST.y + 0.3 and item("Play").has_focus(),
			"click makes the slime hop without taking focus")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(item("Master") != null,"Down and Enter open settings")
	await frames(12)
	await tap_hero()
	check(garden.hop == 1.0 and item("Master") != null, "settings ignore slime clicks")
	await key(KEY_ESCAPE)
	check(root.gui_get_focus_owner() == item("Settings"),"Escape restores focus to settings")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(item("Back") != null and item("Master") == null,"keyboard opens controls")
	await snap("guide")
	await click("Back")
	await test_settings()
	if failed == 0:
		await test_game()
	paused = false
	var cavern := root.get_node_or_null("GameSettings/CavernAmbience") as AudioStreamPlayer
	if cavern:
		cavern.stop()
		cavern.stream = null
	if current_scene:
		current_scene.queue_free()
	await frames(12)
	OS.delay_msec(210)
	await frames(8)
	print("FAILED CHECKS ",failed)
	quit(failed)
