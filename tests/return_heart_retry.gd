extends SceneTree
## Drive failed attempts through live input. No position, HP or phase overrides.
const Heart = preload("res://scripts/return/heart.gd")
const Phase = Heart.Phase
var game
var heart: Heart
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func attack(action: String) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = game.eye.unproject_position(game.OFFSET)
	root.push_input(mouse,true)
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)

func wait_phase(target: Heart.Phase, limit: int) -> void:
	for i in limit:
		if heart.phase == target:
			return
		await physics_frame
	check(false, "waiting for "+Phase.keys()[target]+", found "+Phase.keys()[heart.phase])

func wake() -> void:
	await wait_phase(Phase.BUD,60)
	await attack("garden_acid")
	await wait_phase(Phase.CHARGE,35)

func first_wave() -> void:
	Input.action_press("garden_jump")
	await wait_phase(Phase.WAVE,85)
	Input.action_release("garden_jump")
	await frames(32)

func test_wrong_attacks() -> void:
	Input.action_press("garden_up")
	await frames(36)
	Input.action_release("garden_up")
	await frames(6)
	await attack("garden_whip")
	check(game.whip_cd>0 and heart.strike(game,false).is_finite(),"closed bud is in reach of whip")
	await frames(20)
	check(heart.phase==Phase.BUD and heart.life==Heart.HEALTH,"whip cannot open or damage closed bud")
	await wake()
	await frames(54)
	var before := heart.elapsed
	await attack("garden_acid")
	check(not game.bolts.is_empty() and heart.phase==Phase.CHARGE,"second shot flies while charging")
	await frames(11)
	check(game.bolts.is_empty() and heart.elapsed>before and heart.phase==Phase.CHARGE
			and heart.life==Heart.HEALTH,"extra acid neither restarts charge nor damages flower")
	await wait_phase(Phase.WAVE,12)
	await frames(3)
	await key(KEY_ESCAPE)
	var clock: float = game.time
	var distance := heart.radius
	await frames(45)
	check(paused and distance>Heart.CONTACT and heart.radius==distance and heart.phase==Phase.WAVE
			and game.time==clock and game.health==game.HEARTS,"pause freezes active wave before contact")
	await key(KEY_ESCAPE)
	await wait_phase(Phase.REST,45)
	check(not paused and game.hurt>0 and game.health==game.HEARTS-1,"unpaused wave hits grounded player")
	await frames(95)
	check(game.health==game.HEARTS-1 and heart.phase==Phase.BUD and heart.radius==0
			and heart.opened==0,"missed wave costs one HP and keeps bud closed")

func test_timeout() -> void:
	await wake()
	await first_wave()
	check(heart.phase==Phase.OPEN and game.health==game.HEARTS-1,"jump opens core without damage")
	await wait_phase(Phase.REST,ceili(Heart.WINDOW*60)+1)
	await wait_phase(Phase.BUD,60)
	check(heart.life==Heart.HEALTH and heart.opened==0,"untouched core closes again")

func wound() -> void:
	await wake()
	await first_wave()
	await frames(32)
	await attack("garden_whip")
	await frames(12)
	await wait_phase(Phase.BUD,60)

func test_fall() -> void:
	await wound()
	check(heart.life==Heart.HEALTH-1,"wounded flower before fall")
	await attack("garden_acid")
	await wait_phase(Phase.STORM,35)
	Input.action_press("garden_down")
	var left_storm := false
	for tick in 150:
		if game.falls>0:
			break
		if game.player.position.z>Heart.COURT_EDGE and heart.phase==Phase.BUD \
				and not heart.mark.visible and not heart.bolt.visible and heart.bolts_left==0:
			left_storm = true
		await physics_frame
	Input.action_release("garden_down")
	check(left_storm and game.falls==1 and game.player.position.distance_to(Heart.ENTRY)<0.1,
			"retreat ends the storm and falling returns player to entry")
	check(heart.phase==Phase.BUD and heart.radius==0 and heart.ripple.get_shader_parameter("radius")==0
			and heart.life==Heart.HEALTH-1 and game.health==game.HEARTS-1 and game.bolts.is_empty(),
			"fall clears wave and preserves wounds")
	await frames(105)
	check(game.health==game.HEARTS-1 and game.invulnerable==0,"no lingering hit after respawn")

func test_defeat() -> void:
	await attack("garden_acid")
	await wait_phase(Phase.STORM,35)
	var hits := 0
	for tick in 340:
		if game.falls>1:
			break
		if game.health<game.HEARTS-1-hits:
			hits += 1
		await physics_frame
	check(hits==2,"two strikes hit before the wave")
	check(game.falls==2 and game.health==game.HEARTS and heart.life==Heart.HEALTH
			and game.player.position.distance_to(Heart.ENTRY)<0.1 and game.acid,
			"defeat restores player and flower at chapter entry")
	check(game.bolts.is_empty() and game.hurt==0 and game.invulnerable>0 and heart.radius==0
			and heart.phase==Phase.BUD and heart.opened==0 and not heart.second
			and not heart.mark.visible and not heart.bolt.visible and heart.bolts_left==0,
			"defeat clears attack state")

func test_reset() -> void:
	await wake()
	await wait_phase(Phase.WAVE,85)
	await key(KEY_ESCAPE)
	check(paused and heart.phase==Phase.WAVE,"pause during retry")
	await key(KEY_R)
	check(paused and current_scene==game and heart.phase==Phase.WAVE,"R preserves the wave until confirmation")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await frames(9)
	game = current_scene
	check(not paused and game!=null and game.scene_file_path=="res://scenes/return/ascent.tscn"
			and game.heart==null and not game.acid and game.health==game.HEARTS
			and game.falls==0 and game.bolts.is_empty() and not is_instance_valid(heart),
			"R from pause frees encounter and starts first garden")

func _run() -> void:
	var result := change_scene_to_file("res://scenes/return/heart.tscn")
	await frames(24)
	game = current_scene
	check(result==OK and game!=null and game.get("heart")!=null,"heart scene ready")
	if failed==0:
		heart = game.heart
		await test_wrong_attacks()
	if failed==0:
		await test_timeout()
	if failed==0:
		await test_fall()
	if failed==0:
		await test_defeat()
	if failed==0:
		await test_reset()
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
