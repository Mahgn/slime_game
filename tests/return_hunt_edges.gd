extends "res://tests/return_hunt.gd"
## Exercise both checkpoints with real input and no fruit damage in the rematch.
var _errors := preload("res://tests/return_art.gd").ErrorLog.new()
var _ticks := 0

func _initialize() -> void:
	OS.add_logger(_errors)
	process_frame.connect(_watch)
	super._initialize()

func _watch() -> void:
	# A broken coroutine can otherwise strand the test or return a zero exit code.
	_ticks += 1
	_errors.lock.lock()
	var count := _errors.count
	_errors.lock.unlock()
	if count>0 or _ticks>4200:
		check(false,"hunt edges, Godot errors=%d frames=%d" % [count,_ticks])
		quit(2)

func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	if check(game.get("chase")!=null,"loaded the hunt"):
		if await _cross_gap(game.chase) and await _pause_capture(game.chase):
			if await _defeat(game.chase):
				await _rematch(game.chase)
	paused = false
	await _finish()
	OS.remove_logger(_errors)

func _cross_gap(ch: Hunt) -> bool:
	Input.action_press("garden_right")
	var below := false
	for tick in 180:
		if game.falls>0:
			break
		below = below or (not game.player.is_on_floor() and game.player.position.y<3.4)
		await physics_frame
	Input.action_release("garden_right")
	if not check(below and game.falls==1 and game.player.position.is_equal_approx(Hunt.START)
			and game.checkpoint==Hunt.START and ch.phase==Hunt.Phase.FEAST
			and ch.hunter.body.position==Hunt.GRAZER and game.health==game.HEARTS,
			"walking off the first ledge restores the fed slime and beetle"):
		return false
	await frames(12)
	await move_to("right",-34.8)
	await jump("right",56)
	if not check(game.falls==1 and game.checkpoint==Hunt.LANDING and game.player.is_on_floor(),
			"jump after the fall reaches the orchard checkpoint"):
		return false
	Input.action_press("garden_right")
	var shadow := await _until(Hunt.Phase.SHADOW,150)
	Input.action_release("garden_right")
	return shadow and await _until(Hunt.Phase.SNATCH,210)

func _escape() -> void:
	key(KEY_ESCAPE,true)
	await process_frame
	await process_frame
	key(KEY_ESCAPE,false)

func _pause_capture(ch: Hunt) -> bool:
	await frames(133)
	await _escape()
	var age := ch.age
	var clock: float = game.time
	var hero: Vector3 = game.player.position
	var maw := ch.maw.position
	var beetle := ch.hunter.body.position
	var camera: Transform3D = game.eye.transform
	var volume: float = game.music.whale_gain
	await frames(40)
	if not check(paused and ch.phase==Hunt.Phase.SNATCH and age==ch.age and clock==game.time
			and game.player.position==hero and ch.maw.position==maw and ch.hunter.body.position==beetle
			and game.eye.transform==camera and volume==game.music.whale_gain,
			"pause freezes the snatch, slime, predator and beetle"):
		return false
	await _escape()
	await frames(10)
	if not check(not paused and ch.phase==Hunt.Phase.SNATCH and ch.age>age
			and game.player.position!=hero and ch.maw.position!=maw and ch.hunter.body.position!=beetle,
			"resume continues the same snatch"):
		return false
	if not await _until(Hunt.Phase.FALL,355):
		return false
	Input.action_press("garden_right")
	Input.action_press("garden_whip")
	var landed := await _until(Hunt.Phase.TURN,410)
	await frames(160)
	Input.action_release("garden_right")
	Input.action_release("garden_whip")
	await frames(3)
	return check(landed and ch.resting and game.cast==0 and game.player.position.distance_to(Hunt.DROP)<0.1
			and game.gates.size()==4,"held keys do not walk or attack across the landing")

func _defeat(ch: Hunt) -> bool:
	var health: int = game.health
	await walk("right",18)
	if not check(not ch.resting and game.battled,"stepping toward cover starts the encounter"):
		return false
	var hits := 0
	for tick in 1200:
		if game.falls!=1:
			break
		if game.health<health:
			hits += 1
			health = game.health
		await physics_frame
	if not check(hits==game.HEARTS-1 and health==1 and game.health==game.HEARTS and game.falls==2,
			"after engagement the idle slime loses each heart and respawns at full health"):
		return false
	return check(ch.phase==Hunt.Phase.TURN and game.checkpoint==Hunt.DROP
			and game.player.position.distance_to(Hunt.DROP)<0.1 and game.slime.visible
			and is_equal_approx(game.slime.scale.x,Hunt.TINY) and not game.acid
			and ch.hunter.body.position==Hunt.PERCH and ch.hunter.life==3
			and ch._rush==0 and ch._wind==0 and game.bolts.is_empty(),
			"defeat restores the tiny drop and readies the same beetle")

func _rematch(ch: Hunt) -> void:
	var berries := ch.ripe.duplicate()
	await frames(210)
	if not check(ch.resting and game.health==game.HEARTS and ch._rush==0 and ch._wind==0 and game.bolts.is_empty(),"no automatic attack after respawn"):
		return
	Input.action_press("garden_whip")
	await frames(2)
	Input.action_release("garden_whip")
	for tick in 300:
		if ch._rush>0:
			break
		await physics_frame
	if not check(ch._rush>0,"beetle charges again after the retry"):
		return
	var before: Vector3 = game.player.position
	var health: int = game.health
	await walk("up",19)
	for tick in 30:
		if ch._rush==0:
			break
		await physics_frame
	if not check(game.player.position.z<before.z-0.8 and game.health==health and ch._rest>0 and ch._stun==0
			and ch.hunter.life==3 and ch.ripe==berries,"sidestep leaves the beetle recovering without fruit"):
		return
	aim(ch.hunter.body.position)
	Input.action_press("garden_whip")
	await frames(41)
	Input.action_release("garden_whip")
	if not check(ch.hunter.life==1 and ch._rest>0 and ch.ripe==berries,
			"two lashes land during recovery after the missed charge"):
		return
	for tick in 110:
		if ch._rest<=0 and ch._wind>0.27:
			break
		await physics_frame
	aim(ch.hunter.body.position)
	Input.action_press("garden_whip")
	await frames(10)
	Input.action_release("garden_whip")
	check(ch._wind>0 and ch.hunter.life==1 and game.whip_cd>0,"shell blocks a lash outside recovery")
	for tick in 60:
		if ch._rest>0:
			break
		await physics_frame
	aim(ch.hunter.body.position)
	Input.action_press("garden_whip")
	await frames(20)
	Input.action_release("garden_whip")
	if not check(ch.hunter.life==0 and ch.ripe==berries,"last lash after the spit wins without fruit"):
		return
	Input.action_press("garden_absorb")
	await frames(50)
	Input.action_release("garden_absorb")
	await frames(32)
	check(game.acid and ch.phase==Hunt.Phase.PROWL and game.slime.scale.x>0.98 and game.falls==2,
			"absorption after the rematch restores size and grants acid")
