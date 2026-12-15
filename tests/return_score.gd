extends SceneTree
## Exercise the same pausable audio node as both the title and the chapter.
## No settings file is saved. The old cavern source is injected headlessly.
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	var settings = load("res://scripts/settings/game_settings.gd").current()
	var chimes = load("res://scripts/return/chimes.gd")
	var cavern := settings.get_node_or_null("CavernAmbience") as AudioStreamPlayer
	if not cavern:
		cavern = AudioStreamPlayer.new()
		cavern.name = "CavernAmbience"
		cavern.process_mode = Node.PROCESS_MODE_PAUSABLE
		cavern.stream = settings.AMBIENT_STREAM
		cavern.bus = &"Ambience"
		settings.add_child(cavern)
		cavern.play()
	check(cavern.playing, "fixture starts with a live cavern player")
	var total := 0.0
	for track in chimes.SCORE:
		total += track.get_length()
		check(track.loop and track.get_length() > 35, "imported loop " + track.resource_path)
	check(total > 535, "music duration %.2fs" % total)

	var title = chimes.new()
	root.add_child(title)
	check(title._front.stream == chimes.SCORE[chimes.Cue.WINDOW] and title._front.playing, "title")
	check(not cavern.playing, "no cavern after entering garden")
	title.free()

	var hero := Node3D.new()
	root.add_child(hero)
	var music = chimes.new()
	music.follow(hero, false)
	root.add_child(music)
	check(music._cue == chimes.Cue.SPROUT and music._front.playing, "first island")
	hero.position.z = -41
	music._process(0.1)
	check(music._cue == chimes.Cue.SPROUT, "no restart at edge of crossing")
	hero.position.z = -51.6
	music._process(chimes.FADE_SECONDS * 0.5)
	var a: float = music._front.volume_linear
	var b: float = music._tail.volume_linear
	check(is_equal_approx(a, b) and is_equal_approx(a*a+b*b, chimes.MUSIC_GAIN**2), "equal power midpoint")
	paused = true
	await process_frame
	check(music._front.stream_paused and music._tail.stream_paused and music._fade == 0.5, "both decks pause")
	paused = false
	await process_frame
	check(not cavern.playing and music._front.playing and music._tail.playing, "resume without old drone")
	music._process(chimes.FADE_SECONDS)
	check(music._cue == chimes.Cue.BELFRY and not music._tail.stream, "glade steady state")
	var previous: int = chimes.Cue.BELFRY
	var islands := [-22, -51, -74, -144, -244, -344, -444]
	for expected: int in [3, 4, 5, 6, 7, 6, 5, 4, 3, 2, 1]:
		hero.position.z = islands[expected-1]
		music._process(0.01)
		check(music._front.stream == chimes.SCORE[expected] and music._tail.stream == chimes.SCORE[previous]
				and music._front.bus == &"Ambience" and music._tail.bus == &"Ambience", "crossing to z=%d" % hero.position.z)
		previous = expected
		music._process(chimes.FADE_SECONDS)
	music.learned()
	music._process(0.2)
	check(music._front.volume_linear < chimes.MUSIC_GAIN and not music._tail.playing, "space for learned motif")
	music._process(2.5)
	check(is_equal_approx(music._front.volume_linear, chimes.MUSIC_GAIN), "restore gain")
	music.land(1.0)
	check(music._voices[0].bus == &"Effects", "effects stay independent")
	music.home()
	music._process(3.0)
	check(music._cue == chimes.Cue.DAWN and music._front.playing, "dawn after the victory")
	music.silence()
	check(not music._front.playing and not music._tail.playing and not music._voices[0].playing, "music drains on exit")
	music.free()
	var sanctuary = chimes.new()
	sanctuary.follow(hero, true)
	root.add_child(sanctuary)
	check(sanctuary._cue == chimes.Cue.THUNDERFLOWER and sanctuary._front.playing, "direct sanctuary start")
	sanctuary.free()
	hero.free()
	cavern.stop()
	cavern.stream = null
	# --fixed-fps can finish a quarter of simulated time in one mixer block.
	# Let the audio thread release the last Vorbis playbacks before shutdown.
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("FAILED CHECKS ",failed)
	quit(1 if failed else 0)
