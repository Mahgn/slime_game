extends SceneTree
var game
var out := ""
var mode := "headless"
var failed := 0
var snapshots_only := false
var family_preview := false
const CAPTURE_SIZES := {"native": Vector2i(1280,720), "wide": Vector2i(1440,810)}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg=="--snapshots-only": snapshots_only = true
		if arg=="--family-preview": family_preview = true
	# Optional contact-sheet mode keeps every physics tick and draws on demand.
	if snapshots_only: RenderingServer.render_loop_enabled = false
	_begin_run.call_deferred()

func _begin_run() -> void:
	# Loading the garden profile can switch back to fullscreen. Do it once
	# before sizing the test window, including for routes overriding _test.
	if CAPTURE_SIZES.has(mode):
		preload("res://scripts/return/menu.gd").prepare_profile()
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.unresizable = true
		root.size = CAPTURE_SIZES[mode]
	_test()

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func snap(label: String) -> void:
	print(label," ",game.player.position," hp=",game.health," gates=",game.gates.size()," falls=",game.falls)
	if mode=="headless":
		# Match frame_post_draw's position after this physics tick. Otherwise
		# the input following the charging snapshot affects the jump early.
		await process_frame
		return
	if snapshots_only: RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	if snapshots_only: RenderingServer.render_loop_enabled = false
	var frame := root.get_texture().get_image()
	var err := frame.save_png(out+"/"+mode+"_"+label+".png")
	var correct_size: bool = frame.get_size() == CAPTURE_SIZES.get(mode,frame.get_size())
	check(err==OK and correct_size,"saved "+label+" "+str(frame.get_size()))

func check(ok: bool,label: String) -> bool:
	if not ok:
		failed+=1
	print("PASS " if ok else "FAIL ",label)
	return ok

func key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event,true)

func _test() -> void:
	await _play_chapter()

func _play_chapter() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(81)
	if game.get("player")==null:
		quit(2)
		return
	var party: Array = [game,game.player,game.eye,game.music] + game.family
	await snap("start")
	await frames(219)
	await snap("lookout")
	if mode=="preview":
		Input.action_press("garden_right")
		await frames(121)
		Input.action_release("garden_right")
		await frames(26)
		await snap("arena")
		await _finish()
		return
	check(game.player.is_on_floor(),"spawn grounded")
	Input.action_press("garden_right")
	for tick in 160:
		if game.bugs[0].wind >= game.WINDUP*0.8:
			break
		await physics_frame
	check(game.bugs[0].wind > game.WINDUP*0.7 and game.bolts.is_empty(), "windup before first shot")
	await snap("windup")
	await frames(13)
	Input.action_release("garden_right")
	await frames(5)
	await frames(15)
	await snap("enemy")
	await frames(17)
	await snap("arena")
	check(game.gates.size()==2 and game.bolts.size()==1,"enemy targets barrier")
	if not family_preview:
		key(KEY_ESCAPE,true)
		await process_frame
		await process_frame
		key(KEY_ESCAPE,false)
		var paused_at: float = game.time
		await frames(14)
		check(paused and game.time==paused_at,"pause freezes scene")
		await snap("pause")
		key(KEY_ESCAPE,true)
		await process_frame
		await process_frame
		key(KEY_ESCAPE,false)
	await frames(40)
	check(not paused and game.gates.size()==1,"spit melts first wall")
	await move_to("right",9.56)
	aim(game.bugs[0].body.position)
	Input.action_press("garden_whip")
	await frames(9)
	await snap("whip")
	await frames(5)
	await snap("recoil")
	await frames(55)
	Input.action_release("garden_whip")
	check(game.bugs[0].life==0,"whip kills in three swings")
	await frames(16)
	await snap("remains")
	Input.action_press("garden_absorb")
	await frames(19)
	check(game.sip>0.0 and not game.acid,"absorb in progress")
	await snap("sip")
	Input.action_release("garden_absorb")
	await frames(3)
	check(game.sip==0.0,"interrupt absorption")
	Input.action_press("garden_absorb")
	await frames(45)
	await snap("learned")
	await frames(1)
	Input.action_release("garden_absorb")
	check(game.acid,"acid learned")
	await _continue_chapter(party)

func _continue_chapter(party: Array) -> void:
	if game.hunt:
		check(game.family.is_empty() and game.family_shades.is_empty(),"the hunt starts without companions or their shadows")
	await move_to("right",10.55)
	await frames(15)
	aim(Vector3(10.6,0,-0.75))
	Input.action_press("garden_acid")
	await frames(11)
	Input.action_release("garden_acid")
	await snap("acid")
	print("aim ",game.facing," shots ",game.bolts.size())
	await frames(20)
	await snap("melt")
	await frames(12)
	check(game.gates.is_empty(),"player melts second wall")
	await move_to("up",-2.35)
	await frames(8)
	await snap("ledge")
	if not game.hunt:
		check(game.route.opening.gift.visible and game.route.opening.gift.position.distance_to(
				game.slime.flower_point())<0.5,"freed light follows the sprout")
	await jump("up",56)
	await snap("terrace")
	check(game.player.position.y>1.3 and game.player.position.z<-4.7,"upper terrace jump")
	check(game.checkpoint.y>1.3,"upper checkpoint")
	await frames(10)
	if game.hunt:
		var guard = game.bugs[1]
		for i in 92:
			if guard.stagger>0: break
			await physics_frame
		print("terrace ",game.player.position," guard ",guard.body.position," wind ",guard.wind," stagger ",guard.stagger," hp ",guard.life)
		check(guard.stagger>0 and guard.life==2 and game.chase.ripe[11]<=0,"terrace guard charges into a fruit")
		aim(guard.body.position)
		Input.action_press("garden_whip")
		await frames(15)
		Input.action_release("garden_whip")
		check(guard.life==0,"whip bursts the sap on the terrace guard")
	else:
		aim(game.bugs[1].body.position)
		Input.action_press("garden_acid")
		await frames(53)
		aim(game.bugs[1].body.position)
		await frames(53)
		aim(game.bugs[1].body.position)
		await frames(30)
		Input.action_release("garden_acid")
		check(game.bugs[1].life==0,"re-aimed acid defeats second beetle")
	await move_to("left",6.0)
	await frames(8)
	await snap("last")
	await jump("left",56)
	check(game.player.position.y>2.8 and game.player.position.x<4,"last jump")
	await snap("arch")
	await move_to("left",-1.2)
	await move_to("down",-2.6)
	await frames(164)
	await snap("home")
	if check(not game.won and game.falls==0 and game.crossing and game.path!=null,
			"reaching the first arch opens the way without ending the game"):
		await move_to("left",-2.2)
		await cross_bridge("bridge",-11.85,game.path.position+game.SPAWN)
		await play_crossing()
		if family_preview and not game.hunt:
			await _finish()
			return
		if check(not game.crossing and game.grove!=null and not game.won,"second bridge opens to the grove"):
			await move_to("left",game.grove.position.x)
			await _vista()
			if "--intro-only" in OS.get_cmdline_user_args():
				await _finish()
				return
			await cross_bridge("sky",-40.0,game.grove.position+game.grove.ENTRY)
			await play_grove()
		if check(game.sanctuary and game.heart!=null and not game.won,"the gardens open the way to the flower"):
			await play_heart()
			await frames(57)
			var story = game.route.journey
			if game.hunt:
				check(story._sent==0 and story._lights.is_empty(),"no family signals or gifts on the hunt")
				check(game.chase._sightings==7,"saw the whale at all three later crossings")
			else:
				check(story._sent==15,"answered the distant flower at every visible crossing")
			check(story.growth.count(1.0)==8,"both banks, all four gardens and the court flowered")
			check(game.skills.found==6 and game.dawn!=null,"all six seeds bloomed")
			await snap("dawn_garden")
			var visited := "--flower" in OS.get_cmdline_user_args() or "--west-first" in OS.get_cmdline_user_args()
			check((game.slime.blossom!=null)==visited,"secret flower stays with the hero")
			if not game.hunt:
				for ally in game.family:
					check((ally.blossom!=null and ally.blossom.scale.x>0.25)==visited,"family reflects the visit")
	if game.hunt:
		check(current_scene==game and party==[game,game.player,game.eye,game.music]
				and game.family.is_empty() and game.family_shades.is_empty(),"same solo hero, scene, camera and music to the end")
	else:
		check(current_scene==game and game.family.size()==3 and party==[game,game.player,game.eye,game.music]+game.family,
				"same scene, hero, camera, music and three companions from start to finish")
	await _after_chapter()

func _vista() -> void:
	pass

func _after_chapter() -> void:
	key(KEY_R,true)
	await frames(4)
	key(KEY_R,false)
	game = current_scene
	check(game.slime.blossom==null and not game.acid and game.health==4 and game.gates.size()==2 and not game.won
			and not game.crossing and not game.sanctuary and game.checkpoint==game.SPAWN,"restart clears state")
	Input.action_press("garden_down")
	for tick in 120:
		if game.player.position.y < -0.1:
			break
		await physics_frame
	Input.action_release("garden_down")
	check(not game.player.is_on_floor() and game.player.position.y < -0.1,"walked off spawn island")
	await frames(35)
	check(game.falls==1 and game.player.position.distance_to(game.SPAWN)<0.2,"fall returns to safety")
	if mode=="headless":
		Input.action_press("garden_right")
		for tick in 220:
			if game.gates.size()==1:
				break
			await physics_frame
		Input.action_release("garden_right")
		check(game.gates.size()==1, "arena reopened after fall")
		await move_to("right",9.56)
		var wait_left := 740
		while game.falls==1 and wait_left>0:
			await physics_frame
			wait_left -= 1
		check(game.falls==2 and game.health==4 and game.checkpoint.x>7 and game.player.position.distance_to(game.checkpoint)<0.2,"defeat respawns at arena")
		check(game.bolts.is_empty() and game.hurt==0 and game.invulnerable>0,"defeat clears attacks")
		key(KEY_ESCAPE,true)
		key(KEY_ESCAPE,false)
		var baseline := 0
		for i in 10:
			key(KEY_R,true)
			await frames(6)
			key(KEY_R,false)
			check(paused and current_scene==game,"restart requires confirmation")
			key(KEY_DOWN,true)
			key(KEY_DOWN,false)
			key(KEY_ENTER,true)
			key(KEY_ENTER,false)
			await frames(9)
			game = current_scene
			if i==0:
				baseline = get_node_count()
			check(not paused and game.time>0 and game.falls==0 and game.bolts.is_empty() and game.gates.size()==2 and get_node_count()==baseline,"clean reload "+str(i+1))
	await _finish()

func _finish() -> void:
	# The garden normally resumes the dungeon loop on scene exit. The test
	# exits the process instead and bypasses GameSettings.request_quit().
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await frames(12)
	# Fixed FPS can run faster than the mixer even with a window open.
	OS.delay_msec(210)
	await frames(8)
	print("FAILED CHECKS ",failed)
	quit(failed)

func move_to(dir: String,coordinate: float) -> void:
	# Follow landmarks under real input, with room for one braking step.
	var axis: Vector3 = {"right":Vector3.RIGHT,"up":Vector3.FORWARD,"left":Vector3.LEFT,"down":Vector3.BACK}[dir]
	var target := coordinate*(axis.x+axis.z)
	Input.action_press("garden_"+dir)
	for tick in 180:
		if game.player.position.dot(axis) >= target-0.08 or game.won:
			break
		await physics_frame
	Input.action_release("garden_"+dir)
	await frames(5)
	check(game.won or absf(game.player.position.dot(axis)-target)<0.1, "reached "+dir+" "+str(coordinate))

func aim(point: Vector3) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = game.eye.unproject_position(point+game.OFFSET)
	root.push_input(mouse,true)
	print("aim ",mouse.position," vs ",game.cursor," player ",game.eye.unproject_position(game.player.position+game.OFFSET))

func jump(dir: String,ticks: int) -> void:
	Input.action_press("garden_jump")
	await frames(34)
	if dir == "up":
		await snap("charging")
	Input.action_press("garden_"+dir)
	await frames(2)
	Input.action_release("garden_jump")
	await frames(20)
	await snap("jump"+dir)
	await frames(ticks-20)
	Input.action_release("garden_"+dir)
	await frames(15)

# Different paths finish at different times. Wait on simulated time with
# a hard limit so an unopened crossing still fails the test.
func wait_bridge(link) -> void:
	for tick in 210:
		if link.ready_to_cross:
			return
		await physics_frame
	check(false,"bridge still closed at "+str(link.global_position))


func cross_bridge(label: String, midpoint: float, entry: Vector3) -> void:
	# Monitor both seams, including frames between screenshots. No jump or
	# interaction input is sent to get through the arch.
	await wait_bridge(game.route.bridges[game.route.unlocked-1])
	var grounded := true
	var player_step := 0.0
	var camera_step := 0.0
	var captured := false
	var pulling := false
	Input.action_press("garden_up")
	for tick in 260:
		var before: Vector3 = game.player.position
		var view: Vector3 = game.eye.position
		if game.hunt and label.begins_with("road_") and not pulling and game.chase._glide>2.04 and game.chase.ending.can_taste(game):
			await snap(label+"_gel")
			pulling = true
			print(label," gel at ",game.chase._glide)
			Input.action_press("garden_absorb")
		if before.z<=entry.z+0.08:
			break
		if not captured and before.z<=midpoint:
			await snap(label)
			captured = true
		await physics_frame
		grounded = grounded and game.player.is_on_floor()
		player_step = maxf(player_step,before.distance_to(game.player.position))
		camera_step = maxf(camera_step,view.distance_to(game.eye.position))
	Input.action_release("garden_up")
	if game.hunt and label.begins_with("road_"):
		check(pulling,label+" gel within reach before the checkpoint")
	if pulling:
		await frames(40)
		Input.action_release("garden_absorb")
		check(game.chase.ending._caught & (2<<(game.route.unlocked-4)) != 0,label+" pulled gel while crossing")
	await frames(6)
	print(label," largest steps: player=",player_step," camera=",camera_step)
	check(captured and grounded and player_step<0.09 and camera_step<0.5,
			label+" continuous floor, movement and camera")
	check(game.player.position.distance_to(entry)<0.14 and game.checkpoint.is_equal_approx(entry),
			label+" reached checkpoint on foot")
	check(game.acid and game.health==4 and game.falls==0 and not game.won,
			label+" kept acid and recovered health")
	if mode=="headless":
		await move_to("down",midpoint)
		check(game.checkpoint.is_equal_approx(entry) and game.player.is_on_floor(),
				label+" backtracking keeps checkpoint")
		await move_to("up",entry.z)


func play_crossing() -> void:
	var bank: Vector3 = game.path.position
	var guard = game.bank_guard
	await frames(70)
	if not check(guard!=null and game.crossing,"crossing guard active"):
		return
	await snap("bud")
	aim(bank+game.path.BUDS[0])
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")
	await frames(33)
	await snap("bloom")
	await move_to("right",-0.76)
	await frames(18)
	check(game.path.lilies[0].opened,"acid grows a solid leaf")
	await snap("leaf")
	await leap("right","first")
	check(game.player.is_on_floor() and game.player.position.distance_to(bank+game.path.BUDS[0])<0.7,"first leaf supports hero")
	await leap("right","bank")
	check(game.path.limit==0 and guard.life==3,"the guard keeps the crossing locked")
	for shot in 3:
		aim(guard.body.position)
		Input.action_press("garden_acid")
		await frames(3)
		Input.action_release("garden_acid")
		await frames(56 if shot<2 else 31)
	# The guard can dodge a shot while sidestepping at the crossing.
	for retry in 2:
		if guard.life==0: break
		await frames(25)
		await shoot(guard.body.position)
		await frames(34)
	await snap("safe")
	check(guard.life==0 and game.path.cleared and game.checkpoint.is_equal_approx(bank+game.path.CLEARING),
			"safe clearing checkpoint")
	await frames(40)
	await snap("clearing" if game.hunt else "followers")
	await move_to("right",10.15)
	await move_to("up",bank.z+0.76)
	await frames(22)
	await snap("pair")
	for i in [1,2]:
		if i==2 and family_preview and not game.hunt:
			for tick in 260:
				if game.path.lilies[2].opened: break
				await physics_frame
			check(game.route.opening.helped and game.path.lilies[2].opened,"youngest opened the second leaf")
			await frames(24)
			break
		aim(bank+game.path.BUDS[i])
		Input.action_press("garden_acid")
		await frames(4)
		Input.action_release("garden_acid")
		await frames(66)
		check(game.path.lilies[i].opened,"northern pad "+str(i))
	await snap("route")
	await leap("up","north")
	check(game.player.is_on_floor() and game.player.position.distance_to(bank+game.path.BUDS[1])<0.73,"second leaf supports hero")
	await leap("up","diagonal",36)
	check(game.player.is_on_floor() and game.player.position.distance_to(bank+game.path.BUDS[2])<0.73,"diagonal jump")
	await leap("up","arrival")
	check(not game.won and not game.sanctuary and game.player.position.z<bank.z-9.4
			and game.route.unlocked==2 and game.route.bridges[1]._elapsed>=0 and not game.path.gathered(),
			"safe landing starts the second bridge without waiting for companions")
	await frames(35)
	await snap("lookout" if game.hunt else "together")
	await frames(224)
	if game.hunt:
		check(not game.won and not game.path.gathered() and game.falls==0,"the hero reaches the arch alone without falling")
	else:
		check(not game.won and game.path.gathered() and game.falls==0,"all four reach the arch without falling")
	await snap("haven")


func leap(dir: String,label: String,diagonal := 0,side := "right") -> void:
	Input.action_press("garden_jump")
	await frames(30)
	Input.action_press("garden_"+dir)
	if diagonal:
		Input.action_press("garden_"+side)
	Input.action_release("garden_jump")
	await frames(23)
	if label!="":
		await snap("leap_"+label)
	if diagonal:
		await frames(diagonal-23)
		Input.action_release("garden_"+side)
	await frames(55-maxi(23,diagonal))
	Input.action_release("garden_"+dir)
	await frames(12)
	print("land ",label," ",game.player.position," falls=",game.falls)


func play_grove() -> void:
	var grove = game.grove
	var center: Vector3 = grove.position
	await frames(52)
	await snap("grove")
	await move_to("up",center.z+2.1)
	if not await tune_bell(0,"center"):
		return

	# Approach the west gap south of the central bell. The first pair
	# of flowers line up, so the first bud must be out of the way.
	await move_to("left",center.x-6.1)
	await move_to("up",center.z)
	await open_leaves(center+Vector3(-9.85,0,0),center+Vector3(-13.2,0,0))
	await snap("west")
	await leap("left","west")
	await leap("left","")
	await leap("left","")
	if not check(game.player.is_on_floor() and game.falls==0 and grove.guards.size()==2,
			"landed at the two west sentries"):
		return
	if not await defeat_sentries():
		return
	await move_to("left",center.x-20.1)
	if not await tune_bell(1,"west"):
		return
	await move_to("right",center.x-16.95)
	await leap("right","")
	await leap("right","home_west")
	await leap("right","")
	check(game.falls==0 and grove.tuned[0] and grove.tuned[1] and not game.sanctuary,
			"west leaves remain passable and the last bridge stays closed")

	await move_to("down",center.z+1.6)
	await move_to("right",center.x+6.1)
	var near_leaf := center+Vector3(9.85,0,1.6)
	var far_leaf := center+Vector3(13.2,0,-1.6)
	await open_leaves(near_leaf,far_leaf)
	await snap("east")
	await leap("right","")
	await leap("up","east",55)
	if not await center_on_leaf(far_leaf,"right","up"):
		return
	await leap("right","")
	await move_to("right",center.x+20.0)
	if not await tune_bell(2,"east"):
		return
	await move_to("left",center.x+16.95)
	await leap("left","")
	await leap("down","home_east",55,"left")
	if not await center_on_leaf(near_leaf,"left","down"):
		return
	await leap("left","")
	await move_to("left",center.x+2.0)
	await snap("tuned")
	await move_to("up",center.z-5.0)
	await move_to("left",center.x)
	if check(grove.complete() and not game.won and game.route.sun!=null,
			"all three bells still singing at the exit"):
		var sun = game.route.sun
		await cross_bridge("sunrise",-63.45,sun.position+sun.ENTRY)
		await play_sun()


func _turn(dial,index: int,count := 1) -> void:
	for i in count:
		var angle: int = dial.directions[index]
		aim(dial.mirrors[index].global_position)
		Input.action_press("garden_whip")
		await frames(3)
		Input.action_release("garden_whip")
		await frames(30)
		check(dial.directions[index]==(angle+1)%4,"one lash turns mirror "+str(index)+" one quarter")


func play_sun() -> void:
	var sun = game.route.sun
	var x: float = sun.position.x
	var z: float = sun.position.z
	var dials: Array = sun.dials
	await frames(28)
	await snap("sun")
	await move_to("up",z+1.6)
	await _turn(dials[0],0)
	await wait_bridge(sun.links[0])
	await snap("beam")
	if not check(dials[0].complete and sun.links[0].ready_to_cross,"first flower opens the east walk"):
		return
	await move_to("right",x+6.6)
	await move_to("up",z)
	await move_to("right",x+12)
	await snap("aqueduct")
	await move_to("right",x+18)
	await move_to("right",x+26.6)
	await move_to("down",z+1.5)
	await snap("twin")
	await _turn(dials[1],0,2)
	await move_to("up",z-1.6)
	await _turn(dials[1],1)
	await move_to("left",x+25)
	await frames(16)
	await snap("light")
	if not check(dials[1].complete and sun.ferry.ready_to_board,"two linked mirrors raise the ferry"):
		return
	await move_to("up",z-7.5)
	Input.action_press("garden_up")
	for i in 70:
		if sun.ferry.moving:
			break
		await physics_frame
	await frames(96)
	await snap("ferry")
	await frames(125)
	Input.action_release("garden_up")
	if not check(sun.ferry.north and game.player.is_on_floor() and game.falls==0,"sailed across on the moving leaf"):
		return
	await move_to("up",z-20.4)
	if not await defeat_sentries(sun):
		return
	await move_to("up",z-24)
	await move_to("left",x+21)
	await shoot(sun.side.global_position)
	await wait_bridge(sun.links[2])
	if not check(sun.links[2].ready_to_cross and not sun.links[3].ready_to_cross,"optional crossing is separate from shortcut"):
		return
	await move_to("left",x+11)
	await snap("moth_bridge")
	await move_to("left",x+1.45)
	await snap("moth")
	await move_to("left",x)
	check(not sun.rescued, "the moth waits above the path")
	await leap("left","perch")
	check(game.player.is_on_floor() and absf(game.player.position.y-sun.position.y-1.42)<0.05,
		"charged jump lands on the flowering bank")
	await frames(25)
	await snap("rescue")
	check(sun.rescued and not sun.spent,"moth joined the party")
	await move_to("right",x+4.4)
	check(game.player.is_on_floor() and absf(game.player.position.y-sun.position.y)<0.05,
		"walked down to the east landing")
	await move_to("right",x+9)
	await move_to("right",x+19)
	await move_to("right",x+25)
	await move_to("up",z-30.8)
	await shoot(sun.lily.global_position)
	await frames(70)
	await move_to("up",z-31.74)
	await leap("up","lotus")
	await leap("up","lotus_far")
	if not check(game.player.is_on_floor() and game.falls==0,"landed at the split beam"):
		return
	await move_to("left",x+22.5)
	await move_to("up",z-46.3)
	await snap("fork")
	await _turn(dials[2],0)
	await _turn(dials[2],1)
	check(dials[2].lit==[true,false] and not sun.complete,"one branch blooms in the split garden")
	await snap("amber")
	await move_to("right",x+28)
	await _turn(dials[2],2,2)
	check(dials[2].lit==[true,false] and dials[2].power[3],"east beam turns north, west stays lit")
	await move_to("up",z-51.65)
	await _turn(dials[2],3,2)
	await frames(30)
	await snap("daybreak")
	if not check(sun.complete and not sun.together,"both flowers open a shorter route"):
		return
	await move_to("down",z-46.3)
	await move_to("left",x+17.15)
	await move_to("up",z-48)
	await move_to("left",x+8.5)
	await snap("shortcut")
	await move_to("left",x)
	if not game.hunt:
		for tick in 150:
			if sun.together:
				break
			await physics_frame
		await snap("sun_reunion")
	await move_to("up",z-51)
	var ready: bool = (sun.complete and not sun.together) if game.hunt else sun.together
	if check(ready and game.route.zones.size()==1,"nursery road opens after the mirrors"):
		await play_echo()


func play_echo() -> void:
	for i in 3:
		var zone = game.route.zones[i]
		var label: String = game.route.REGIONS[i]
		await cross_bridge("road_"+label,zone.position.z+11,zone.position+zone.ENTRY)
		print("Reached ",label," at ",game.time)
		var walk_script: String = get_script().resource_path.get_base_dir().path_join("return_"+label+"_walk.gd")
		var journey = load(walk_script).new()
		await journey.play(self,zone)
		if not check(zone.complete and game.skills.found==2*(i+1),label+" solved with both seeds"):
			return
		for tick in 490:
			if game.route.unlocked==5+i: break
			await physics_frame
		await frames(35)
		if not check(game.route.unlocked==5+i and zone.flight==(0 if game.hunt else 1),label+" opened next shore"):
			return
	if game.heart:
		await cross_bridge("dawn",game.heart.position.z+11,game.heart.position+game.heart.ENTRY)
		print("Reached flower at ",game.time," combos=",game.skills.combos," blocks=",game.skills.spent)


func center_on_leaf(at: Vector3,horizontal: String,vertical: String) -> bool:
	if not check(game.player.is_on_floor() and game.player.position.distance_to(at)<1.25,
			"landed on the diagonal leaf going "+horizontal):
		return false
	# The diagonal gap is longer than a full jump. Walk to the centre
	# of the supporting leaf before starting the next, straight leap.
	await move_to(horizontal,at.x)
	await move_to(vertical,at.z)
	return true


func shoot(at: Vector3) -> void:
	aim(at)
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")


func open_leaves(first: Vector3,second: Vector3) -> void:
	for bud in [first,second]:
		await shoot(bud)
		await frames(70)


func defeat_sentries(garden=null) -> bool:
	var guards: Array = game.grove.guards if garden==null else garden.guards
	for guard in guards:
		for shot in 7:
			if guard.life==0:
				break
			await shoot(guard.body.position)
			# Let the sentries commit, then jump just after the second shot.
			if guard==guards[0] and shot==0:
				await frames(29)
				await snap("sentries" if garden==null else "orchard")
				if guard.life>0:
					Input.action_press("garden_jump")
			if guard==guards[0] and shot==1:
				Input.action_release("garden_jump")
			if guard==guards[1] and garden!=null and shot%2==0:
				# The second sentry can now return several volleys.
				Input.action_press("garden_jump")
				await frames(19)
				Input.action_release("garden_jump")
			await frames(27)
			for tick in 40:
				if game.shot_cd<=0.0 and game.player.is_on_floor():
					break
				await physics_frame
		if not check(guard.life==0 and game.falls==0,"defeated sentry with acid"):
			print("sentry life=",guard.life," slime hp=",game.health," falls=",game.falls)
			return false
	return true


func tune_bell(index: int,label: String) -> bool:
	var grove = game.grove
	var target: Vector3 = grove.position+grove.BELLS[index]
	if index!=1:
		await shoot(target)
		for tick in 48:
			if grove.phase==grove.Phase.CHARGE: break
			await physics_frame
		if not check(grove.phase==grove.Phase.CHARGE,"woke "+label+" bell with acid"):
			return false
		await dodge(label,grove)
		if index==2:
			if not check(grove.second and grove.phase==grove.Phase.CHARGE,"east bell echoes"):
				return false
			await dodge("east_echo",grove)
		if not check(grove.phase==grove.Phase.OPEN,"cleared waves at "+label+" bell"):
			return false
		await frames(25)
	aim(target)
	Input.action_press("garden_whip")
	await frames(3)
	Input.action_release("garden_whip")
	await frames(19)
	await snap("chime_"+label)
	return check(grove.tuned[index] and not game.won,"tuned "+label+" bell by whip")


func walk(action: String,ticks: int) -> void:
	Input.action_press("garden_"+action)
	await frames(ticks)
	Input.action_release("garden_"+action)
	await frames(6)


func strike_core(action: String) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = game.eye.unproject_position(game.heart.position+game.heart.CORE)
	root.push_input(mouse,true)
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(2)


func dodge(label: String,source=null) -> void:
	var wave = game.heart if source==null else source
	var health: int = game.health
	for tick in 72:
		if wave.elapsed>=0.58: break
		await physics_frame
	Input.action_press("garden_jump")
	await frames(21)
	if label=="first":
		await snap("warning")
	var contact: float = wave.WIND+(wave.distance-wave.CONTACT)/wave.speed
	await frames(maxi(0,roundi((contact-wave.elapsed-0.35)*60.0)))
	if source==null:
		check(game.charge>0 and (wave.ripple.get_shader_parameter("charge")>0 or wave.ripple.get_shader_parameter("radius")>0),
			"visible wave as the jump charges before "+label)
	if label=="first":
		await snap("release")
	Input.action_release("garden_jump")
	await frames(15)
	await snap(label+"_jump")
	await frames(16)
	check(game.player.position.y>wave.position.y+1.3 and game.health==health,"cleared "+label+" wave")


func play_heart() -> void:
	var heart = game.heart
	await frames(76)
	if not check(game.acid and game.health==4 and game.player.is_on_floor()
			and game.checkpoint.is_equal_approx(heart.position+heart.ENTRY),"entered the arena with acid"):
		return
	await snap("arrival")
	await frames(36)
	for n in 3:
		await frames(12)
		if n!=1:
			await strike_core("garden_acid")
		if n==0:
			for tick in 45:
				if heart.phase==heart.Phase.CHARGE: break
				await physics_frame
		elif not await preload("res://tests/return_heart.gd").sidestep(self,n+1):
			return
		if not check(heart.phase==heart.Phase.CHARGE and heart.life==3-n,"wave cycle "+str(n+1)):
			return
		await dodge(["first","second","third"][n])
		if n==2:
			if not check(heart.second and heart.phase==heart.Phase.CHARGE,"final challenge repeats"):
				return
			await dodge("echo")
		if not check(heart.phase==heart.Phase.OPEN,"vulnerable after last wave"):
			return
		await frames(17)
		await snap("open"+str(n+1))
		if n==0:
			await walk("up",43)
		await frames(10)
		await strike_core("garden_whip")
		await frames(5)
		await snap("strike"+str(n+1))
		if not check(heart.life==2-n and game.health==4,"one successful lash "+str(n+1)):
			return
		await frames(23)
	check(not game.won and heart.bulb.collision_layer==0,"flower yields a passage")
	await snap("heart_bloom")
	if game.hunt:
		await _finish_hunt()
		return
	for light in game.route.journey._lights:
		check(light.is_visible_in_tree(),"family sends light from its sprout")
	await walk("right",27)
	Input.action_press("garden_up")
	await frames(32)
	await snap("race")
	await frames(55)
	await snap("last_arch")
	for light in game.route.journey._lights:
		check(not light.visible,"gift reached the flower")
	await frames(34)
	Input.action_release("garden_up")
	await frames(163)
	await snap("family")
	check(game.won and heart.gathered() and game.health==4 and game.falls==0,
			"family reunited at full health with no falls")
	print("Route clock at reunion: ",game.time)


func _finish_hunt() -> void:
	await walk("right",27)
	await move_to("up",game.home.z)
	await move_to("left",game.home.x)
	for tick in 180:
		if game.heart.elapsed>=3.0 or game.won:
			break
		await physics_frame
	if not check(game.heart.elapsed>=3.0 and game.player.position.distance_to(game.home)<0.25 and not game.won,
			"the whale waits for a deliberate absorb even with all six seeds"):
		return
	await snap("last_arch")
	Input.action_press("garden_absorb")
	await frames(35)
	check(not game.won,"the final absorb needs a sustained hold")
	await snap("hunt_absorb")
	for tick in 85:
		if game.won:
			break
		await physics_frame
	Input.action_release("garden_absorb")
	check(game.won and game.health==4 and game.falls==0,"solo victory by absorbing at the rim with no falls")
	await frames(163)
	await snap("hunt_victory")
