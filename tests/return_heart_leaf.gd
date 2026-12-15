extends "res://tests/return_heart.gd"
## No relocation or combat overrides. Use both side leaves, then jump the echo.

func _wait_phase(target: int,ticks: int) -> bool:
	for i in ticks:
		if heart.phase==target:
			return true
		await physics_frame
	return check(false,"expected phase "+str(target)+", got "+str(heart.phase))

func _leap_to(action: String,leaf) -> bool:
	Input.action_press("garden_jump")
	await frames(24)
	Input.action_press("garden_"+action)
	await frames(5)
	Input.action_release("garden_jump")
	await frames(47)
	Input.action_release("garden_"+action)
	await frames(16)
	await snap(action+"_leaf")
	return check(leaf.occupied() and game.player.position.y>heart.CLEARANCE,
			"landed above the wave on the "+action+" leaf")

func _ground_storm(count: int,label: String) -> bool:
	if not await _wait_phase(heart.Phase.STORM,75):
		return false
	if not check(heart.mark.visible and heart.bolts_left==count and heart._grounded(),
			"first strike targets the "+label+" leaf"):
		return false
	for tick in 36:
		if heart.elapsed>=0.56:
			break
		await physics_frame
	await snap(label+"_mark")
	var clock: float = heart.elapsed
	var lightning: float = heart.bolt.age
	paused = true
	await frames(36)
	check(heart.elapsed==clock and lightning==heart.bolt.age and heart.mark.visible,
			"pause freezes the mark and the lightning")
	paused = false
	await frames(26)
	await snap(label+"_strike")
	if not check(heart.bolt.visible and not heart.mark.visible and heart.bolts_left==0 and game.health==4,
			"one grounded bolt cancels the volley of "+str(count)):
		return false
	return await _wait_phase(heart.Phase.WAVE,120)

func _late_catch() -> bool:
	await click(MOUSE_BUTTON_RIGHT)
	if not await _wait_phase(heart.Phase.STORM,75):
		return false
	var spot: Vector3 = heart.mark.position
	await walk("right",26)
	await frames(24)
	Input.action_press("garden_jump")
	await frames(24)
	Input.action_press("garden_right")
	await frames(4)
	Input.action_release("garden_jump")
	await frames(27)
	Input.action_release("garden_right")
	print("SECOND ",heart.bolts_left," echo=",heart.echo_mark.visible," spot=",spot,
			" position=",game.player.position-heart.position," marker=",heart.mark.position)
	check(heart.bolts_left==2 and heart.echo_mark.visible and heart.mark.visible and
			not heart._grounded(), "second bolt threatens both the previous spot and the new target")
	var clock: float = heart.elapsed
	var leader: float = heart.echo_bolt.age
	paused = true
	await frames(24)
	check(heart.echo_mark.visible and clock==heart.elapsed and leader==heart.echo_bolt.age,
			"pause freezes both targets")
	paused = false
	for i in 65:
		if heart._grounded() or not heart.mark.visible:
			break
		await physics_frame
	print("LAND ",heart.bolts_left," echo=",heart.echo_mark.visible," height=",game.player.position-heart.position," marker=",heart.mark.position," time=",heart.elapsed)
	if not check(heart.mark.visible and heart._grounded() and heart.east.occupied()
			and not heart.echo_mark.visible, "landing after the warning redirects both bolts"):
		return false
	await snap("late_catch")
	if not await _wait_phase(heart.Phase.WAVE,140):
		return false
	return check(game.health==4 and heart.bolts_left==0, "late catch cancels the last strike")

func play() -> void:
	heart = game.heart
	await frames(100)
	check(not heart.west.visible and not heart.east.visible,"first round has a clear arena")
	await click(MOUSE_BUTTON_RIGHT)
	if not await _wait_phase(heart.Phase.CHARGE,45):
		return
	await dodge("first")
	await frames(17)
	await walk("up",39)
	await frames(10)
	await click(MOUSE_BUTTON_LEFT)
	await frames(55)
	if not check(heart.life==2 and heart.west.visible and not heart.east.visible,
			"wounding the core exposes the golden bud"):
		return
	await snap("side_bud")
	var mouse := InputEventMouseMotion.new()
	mouse.position = game.eye.unproject_position(heart.west.global_position+game.OFFSET)
	root.push_input(mouse,true)
	Input.action_press("garden_acid")
	await frames(2)
	Input.action_release("garden_acid")
	await frames(26)
	if not check(heart.west.blooming and heart.phase==heart.Phase.BUD,
			"acid unfolds the side leaf without waking the boss"):
		return
	var height: float = heart.west.position.y
	paused = true
	await frames(36)
	check(height==heart.west.position.y and not heart.west.opened,"pause freezes growth")
	paused = false
	await frames(32)
	if not await _leap_to("left",heart.west):
		return
	if not await _ground_storm(2,"west"):
		return
	await snap("sheltered")
	if not await _wait_phase(heart.Phase.OPEN,70):
		return
	await frames(47)
	check(game.health==4 and not heart.west.visible and game.player.is_on_floor()
			and game.player.position.y<0.01,"spent leaf returns safely to the floor")
	await walk("right",52)
	await click(MOUSE_BUTTON_LEFT)
	await frames(20)
	await snap("helper")
	check(heart.life==1 and game.family[2].position.y>0.6,"the little slime jumps to help")
	await frames(54)
	check(heart.east.opened and game.family[2].position.z>6,"helper blooms the leaf and returns")
	if "--late" in OS.get_cmdline_user_args():
		if not await _late_catch():
			return
	else:
		if not await _leap_to("right",heart.east):
			return
		await click(MOUSE_BUTTON_RIGHT)
		if not await _ground_storm(3,"family"):
			return
	if not await _wait_phase(heart.Phase.CHARGE,70):
		return
	check(heart.second and game.health==4 and heart.east.closing,"family leaf absorbs only the first pulse")
	await dodge("echo")
	await frames(45)
	check(heart.phase==heart.Phase.OPEN and not heart.east.visible,"jump clears the echo")
	await walk("left",52)
	await click(MOUSE_BUTTON_LEFT)
	await frames(12)
	check(heart.life==0 and game.health==4 and game.falls==0,"won with two leaves and no hits")
