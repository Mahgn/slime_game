extends SceneTree
## Exercise mixer envelopes in game time. No changes are saved to disk.
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	load("res://scripts/settings/game_settings.gd").current()
	var chimes = load("res://scripts/return/chimes.gd")
	var fx := AudioServer.get_bus_index(&"Effects")
	var music_bus := AudioServer.get_bus_index(&"Ambience")
	var was_muted := AudioServer.is_bus_mute(fx)
	var original := AudioServer.get_bus_volume_db(fx)
	var music_volume := AudioServer.get_bus_volume_db(music_bus)
	AudioServer.set_bus_mute(fx, false)
	AudioServer.set_bus_volume_db(fx, 0)
	var hero := Node3D.new()
	root.add_child(hero)
	var music = chimes.new()
	music.follow(hero, false)
	root.add_child(music)
	var full: float = chimes.MUSIC_GAIN
	music.land(1.0)
	music.leap(1.0)
	music._process(0.1)
	check(is_equal_approx(music._front.volume_linear, full), "ordinary travel leaves the score alone")

	music.bloom(0)
	var bud: AudioStreamPlayer = music._lead
	music._process(0.025)
	var first: float = music._front.volume_linear
	music.bloom(1)
	music._process(0.05)
	check(music._lead == bud and bud.bus == &"Effects" and first < full and first > music._front.volume_linear, "one soft onset for a double trigger")
	music.opening()
	var gate: AudioStreamPlayer = music._lead
	music._process(0.02)
	check(music._previous == bud and bud.volume_linear > 0 and bud.volume_linear < 1 and gate.stream != bud.stream, "opening replaces the small cue with a fade")
	music.bloom(2)
	music._process(0.04)
	check(music._lead == gate and not bud.playing, "no lingering response or interruption by a small cue")
	hero.position.z = -51.6
	music._process(0.2)
	var gain := Vector2(music._front.volume_linear, music._tail.volume_linear).length()
	check(gain > full * 0.5 and gain < full * 0.7 and music._tail.playing, "both score decks attenuate together")
	var held: float = music._elapsed
	paused = true
	await process_frame
	check(music._elapsed == held and gate.stream_paused and music._front.stream_paused, "pause holds the cue and the envelope")
	paused = false
	music._process(0.65)
	var returning := Vector2(music._front.volume_linear, music._tail.volume_linear).length()
	check(gain < returning and returning < full, "smooth return across a crossing")
	music._process(1.1)
	check(is_equal_approx(music._front.volume_linear, full) and not music._tail.playing, "full level at end of crossing")

	AudioServer.set_bus_volume_db(fx, linear_to_db(0.25))
	music.harvest()
	music._process(0.15)
	check(music._lead.stream == chimes.PHRASES[chimes.Accent.SEED] and music._front.volume_linear > full * 0.9 and music._front.volume_linear < full, "quiet effects need less room")
	AudioServer.set_bus_mute(fx, true)
	music._process(0.01)
	check(is_equal_approx(music._front.volume_linear, full), "muting mid-phrase restores the score")
	music._process(1.5)
	music.learned()
	music._process(0.2)
	check(music._accent == -1 and is_equal_approx(music._front.volume_linear, full), "muted cue never ducks")
	AudioServer.set_bus_mute(fx, false)
	AudioServer.set_bus_volume_db(fx, 0)
	music.learned()
	music.opening()
	check(music._lead.stream == chimes.PHRASES[chimes.Accent.LEARN], "learning takes priority over opening")
	music.home()
	music._process(3.5)
	music.bloom(3)
	check(music._lead.stream == chimes.PHRASES[chimes.Accent.HOME] and is_equal_approx(music._front.volume_linear, full), "final cue resolves uninterrupted")
	check(is_equal_approx(music_volume, AudioServer.get_bus_volume_db(music_bus)), "slider value untouched")
	music.silence()
	check(not music._lead.playing and not music._previous.playing, "both cue players stop")
	music.free()
	hero.free()
	AudioServer.set_bus_mute(fx, was_muted)
	AudioServer.set_bus_volume_db(fx, original)
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("FAILED CHECKS ", failures)
	quit(1 if failures else 0)
