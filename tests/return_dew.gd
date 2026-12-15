extends "res://tests/return_play.gd"
## Capture the same small corner against the actual game for each progression state.
var hud

func _stage(label: String) -> void:
	await frames(3)
	await snap(label)
	var mat: ShaderMaterial = hud.dew.material
	var s = game.skills
	check(hud.dew.visible and mat.get_shader_parameter("life")==float(game.health),label+" health")
	check(mat.get_shader_parameter("echo")==int(s.active if s.core else -1),label+" equipped ability")
	check(mat.get_shader_parameter("seeds")==int(s.found if s.core else 0),label+" seed count")
	check(is_equal_approx(mat.get_shader_parameter("acid"),1.-game.shot_cd/game.SHOT_COOLDOWN if game.acid else -1.),label+" spit refill")
	if s.active:
		check(is_equal_approx(mat.get_shader_parameter("readiness"),1.-s.cooldowns[s.active]/s.DELAYS[s.active]),label+" ability refill")
		check(mat.get_shader_parameter("casting")==bool(s.guard>0 or s.winding>0),label+" ability active")
	if mode!="headless":
		var image := root.get_texture().get_image()
		var area := Vector2i(Vector2(306,88)*image.get_width()/1280.0)
		var cutout := image.get_region(Rect2i(Vector2i.ZERO,area))
		check(cutout.save_png(out+"/"+mode+"_"+label+"_corner.png")==OK,"HUD "+label)

func _test() -> void:
	if CAPTURE_SIZES.has(mode):
		root.mode = Window.MODE_WINDOWED
		root.unresizable = true
		root.size = CAPTURE_SIZES[mode]
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(30)
	game.set_physics_process(false)
	hud = game.find_child("HUD",true,false)
	check(not hud.dew.visible,"intro hides HUD")
	var hints: bool = game.preferences.show_hints
	game.preferences.show_hints = true
	game.battled = true
	await _stage("first")
	game.acid = true
	game.health = 3
	await _stage("acid")
	var s = game.skills
	s.core = true
	await _stage("pearl")
	s.active = 1
	s.found = 2
	await _stage("spikes")
	game.shot_cd = game.SHOT_COOLDOWN*0.5
	s.cooldowns[1] = s.DELAYS[1]*0.55
	game.health = 1
	await _stage("cooldown")
	s.active = 2
	s.found = 6
	game.shot_cd = 0.0
	game.health = game.HEARTS
	await _stage("shell")
	s.guard = 1.0
	s.cooldowns[2] = s.DELAYS[2]-.2
	await _stage("guard")
	s.guard = 0.
	s.cooldowns[2] = s.DELAYS[2]
	game.shot_cd = game.SHOT_COOLDOWN
	game.health = 0
	await _stage("spent")
	# Stage the corner over the paving of the first bridge.
	game.eye.position += Vector3(12,0,13.4)
	s.active = 1
	game.shot_cd = 0.
	game.health = 2
	game.hurt = .85
	await _stage("hit")
	game.hurt = 0.
	s.cooldowns[1] = 0.
	await _stage("light")
	s.winding = .25
	s.cooldowns[1] = s.DELAYS[1]-.1
	await _stage("winding")
	s.winding = 0.
	s.cooldowns[1] = 0.
	game.preferences.show_hints = false
	await _stage("no_hints")
	game.preferences.show_hints = hints
	hud.paused = true
	await frames(3)
	check(not hud.dew.visible,"pause hides HUD")
	hud.paused = false
	game.won = true
	await frames(3)
	check(not hud.dew.visible,"ending hides HUD")
	await _finish()
