extends SceneTree
## Run the mixer on the same timeline as the whale without loading the garden.
const Whale = preload("res://scripts/return/whale_sound.gd")
const Chimes = preload("res://scripts/return/chimes.gd")
var music := Chimes.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _run() -> void:
	load("res://scripts/settings/game_settings.gd").current()
	var fx := AudioServer.get_bus_index(&"Effects")
	var was_muted := AudioServer.is_bus_mute(fx)
	var original := AudioServer.get_bus_volume_db(fx)
	AudioServer.set_bus_mute(fx, false)
	AudioServer.set_bus_volume_db(fx, 0)
	root.add_child(music)
	var sound := Whale.new()
	root.add_child(sound)
	sound.build(self)
	var full := Chimes.MUSIC_GAIN
	for index in Whale.START.size():
		var at: float = Whale.START[index]
		sound.advance(at)
		sound.advance(at)
		var voice := sound.get_child(-1) as AudioStreamPlayer
		check(sound.get_child_count() == index + 1 and voice.playing and voice.bus == &"Effects"
			and voice.stream == Whale.CUES[index] and not voice.stream.loop, "one voice at %.2fs" % at)
		if index == 2:
			check(music._front.volume_linear < 0.1 * full, "music yields to the bite")
			paused = true
			await process_frame
			check(voice.stream_paused and music._front.stream_paused, "bite and music pause together")
			paused = false
			AudioServer.set_bus_mute(fx, true)
			sound.advance(at+0.1)
			check(is_equal_approx(music._front.volume_linear, full), "no ducking under muted effects")
			AudioServer.set_bus_mute(fx, false)
	sound.advance(14.6)
	check(is_equal_approx(music._front.volume_linear, full), "control returns at full volume")
	sound.distant()
	var echo := sound.get_child(-1) as AudioStreamPlayer
	sound._process(0.5)
	check(echo.stream == Whale.ECHO and echo.playing and not echo.stream.loop
		and music._front.volume_linear < full, "echo has its own sound and softer attenuation")
	sound._process(4.0)
	check(is_equal_approx(music._front.volume_linear, full) and not sound.is_processing(),
		"no lingering envelope")
	sound.distant()
	check(sound.get_child(-1) == echo and not sound.is_processing(),
		"circling at the lookout does not repeat the call")
	sound.advance(5.0)
	sound.free()
	check(is_equal_approx(music._front.volume_linear, full), "scene exit releases the music")
	music.free()
	AudioServer.set_bus_mute(fx, was_muted)
	AudioServer.set_bus_volume_db(fx, original)
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("FAILED CHECKS ", failures)
	quit(1 if failures else 0)
