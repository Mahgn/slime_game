extends SceneTree
## Straight through the encounter with movement, mouse aim and timed jumps.
## No relocation, direct changes to combat state or skips.
const SIZES := {"late":Vector2i(1280,720), "heart":Vector2i(1280,720), "heart_view":Vector2i(1280,720),
	"heart_wide":Vector2i(1440,810)}
var mode := "heart_headless"
var out := ""
var failed := 0
var game
var heart

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
	_test.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(ok: bool,label: String) -> bool:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ",label)
	return ok

func snap(label: String) -> void:
	print("CAPTURE ",label," ",game.player.position," hp=",game.health," boss=",heart.life,
		" phase=",heart.phase," wave=",snappedf(heart.radius,0.01))
	if not SIZES.has(mode):
		await process_frame
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.get_size()==SIZES[mode] and frame.save_png(out+"/"+mode+"_"+label+".png")==OK,
			"saved "+label+" "+str(frame.get_size()))

func aim() -> void:
	var mouse := InputEventMouseMotion.new()
	# Aim at the tip from the flank too, where a horizontal cursor plane
	# would send the second shot past the flower.
	var target: Vector3 = Vector3.UP*2.35 if heart.life==2 and heart.phase==heart.Phase.BUD else heart.CORE
	mouse.position = game.eye.unproject_position(target)
	root.push_input(mouse,true)

func click(button: MouseButton) -> void:
	aim()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = game.cursor
		event.pressed = down
		# Use the action explicitly for physics input, including headless.
		var action := "garden_acid" if button==MOUSE_BUTTON_RIGHT else "garden_whip"
		if down: Input.action_press(action)
		else: Input.action_release(action)
		root.push_input(event,true)
		await frames(2)

func walk(action: String, ticks: int) -> void:
	Input.action_press("garden_"+action)
	await frames(ticks)
	Input.action_release("garden_"+action)
	await frames(6)

# Shared by the full chapter and both paths without leaves. Let each mark
# settle, then move sideways and check the lightning landed on the old spot.
static func sidestep(tree,count: int) -> bool:
	var boss = tree.game.heart
	for i in count:
		for tick in 210:
			if boss.phase==boss.Phase.STORM and boss.mark.visible and boss.bolts_left==count-i:
				break
			await tree.physics_frame
		if not tree.check(boss.phase==boss.Phase.STORM and boss.mark.visible and boss.bolts_left==count-i,
				"marked strike %s of %s" % [i+1,count]):
			return false
		var spot: Vector3 = boss.mark.position
		await tree.frames(14)
		tree.check(boss.threatened and boss.mark.visible and boss.warning.get_shader_parameter("charge")>0,
			"incoming strike warns the player")
		if count==3:
			tree.check(boss.echo_mark.visible==(i>0),"previous strike returns only in the final volley")
			if i==1:
				await tree.snap("storm_echo")
			await tree.walk(["left","down","right"][i],27)
		else:
			await tree.walk("left" if (count+i)%2 else "right",27)
		tree.check(not boss.threatened and boss.mark.visible and boss.mark.position==spot,"warning stays at the strike point")
		if count==2 and i==0:
			await tree.snap("storm_mark")
		await tree.frames(13)
		if count==2 and i==0:
			await tree.snap("storm_strike")
		if not tree.check(boss.mark.position==spot and not boss.mark.visible and boss.bolt.visible
				and tree.game.health==4,"sidestep leaves the bolt behind"):
			return false
	for tick in 45:
		if boss.phase==boss.Phase.CHARGE:
			if count==3:
				await tree.walk("up",27)
			return true
		await tree.physics_frame
	return tree.check(false,"no wave after the storm")

func dodge(label: String) -> void:
	# A charged leap launched about one third of a second before contact.
	for tick in 72:
		if heart.elapsed>=0.58: break
		await physics_frame
	Input.action_press("garden_jump")
	await frames(21)
	if label=="first":
		await snap("warning")
	var until_contact: float = heart.WIND+(heart.distance-heart.CONTACT)/heart.speed
	await frames(maxi(0,roundi((until_contact-heart.elapsed-0.35)*60.0)))
	check(game.charge>0 and (heart.ripple.get_shader_parameter("charge")>0 or heart.ripple.get_shader_parameter("radius")>0),
		"visible wave as the jump charges before "+label)
	if label=="first":
		await snap("release")
	Input.action_release("garden_jump")
	await frames(15)
	await snap(label+"_jump")
	await frames(16)
	check(game.player.position.y>1.3 and game.health==4,"cleared "+label+" wave")

func play() -> void:
	heart = game.heart
	await frames(76)
	if not check(heart!=null and game.acid and game.health==4 and game.player.is_on_floor(),
			"chapter opens on solid ground with acid"):
		return
	await snap("arrival")
	await frames(36)
	for n in 3:
		await frames(12)
		if n!=1:
			await click(MOUSE_BUTTON_RIGHT)
		if n==0:
			for tick in 45:
				if heart.phase==heart.Phase.CHARGE: break
				await physics_frame
		elif not await sidestep(self,n+1):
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
		await click(MOUSE_BUTTON_LEFT)
		await frames(5)
		await snap("strike"+str(n+1))
		if not check(heart.life==2-n and game.health==4,"one successful lash "+str(n+1)):
			return
		await frames(23)
	check(not game.won and heart.bulb.collision_layer==0,"flower yields a passage")
	await snap("bloom")
	await walk("right",27)
	Input.action_press("garden_up")
	await frames(32)
	await snap("race")
	await frames(55)
	await snap("arch")
	await frames(34)
	Input.action_release("garden_up")
	await frames(163)
	await snap("family")
	check(game.won and heart.gathered() and game.health==4 and game.falls==0,
			"family reunited with no lost health or falls")

func _test() -> void:
	if SIZES.has(mode):
		preload("res://scripts/return/menu.gd").prepare_profile()
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.unresizable = true
		root.size = SIZES[mode]
	game = load("res://scenes/return/heart.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.get("heart")==null:
		quit(2)
		return
	await play()
	await _finish()

func _finish() -> void:
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await frames(12)
	OS.delay_msec(240)
	await frames(12)
	print("FAILED CHECKS ",failed)
	quit(failed)
