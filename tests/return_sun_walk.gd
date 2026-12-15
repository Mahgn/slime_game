extends "res://tests/return_play.gd"
## --reverse checks the open path around the flower and a different mirror order.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	game.bridge_roots = null
	route.unlocked = 3
	route.landed = 3
	route.sun = route.SunPath.new()
	route.sun.position = route.SUN
	route.add_child(route.sun)
	route.sun.build(game)
	game.checkpoint = route.SUN+route.sun.ENTRY
	game.player.position = game.checkpoint
	game.target = game.checkpoint
	if "--gears" in OS.get_cmdline_user_args():
		await _gears(route.sun)
	elif "--highbank" in OS.get_cmdline_user_args():
		await _highbank(route.sun)
	elif "--reverse" in OS.get_cmdline_user_args():
		await _reverse(route.sun)
	else:
		await play_sun()
		check(route.sun.together and route.sun.rescued and game.falls==0,"direct route and optional moth")
	await _finish()


func _gears(sun) -> void:
	# Stage only the first two gardens, then use actual movement, aiming
	# and lashes to test the reset and alignment before the light arrives.
	sun.dials[0].turn(game,0)
	for mirror in [0,0,1]:
		sun.dials[1].turn(game,mirror)
	var last = sun.dials[2]
	var x: float = sun.position.x
	var z: float = sun.position.z
	game.player.position = sun.position+Vector3(22.5,0.04,-46.3)
	game.target = game.player.position
	await frames(85)
	aim(last.mirrors[0].global_position)
	await frames(5)
	check(last.guide.visible and last.guide.mirror==0 and last.guide.direction==1
			and last.power==[true,false,false,false],"aim previews the splitter without turning it")
	await snap("split")
	Input.action_press("garden_whip")
	await frames(3)
	Input.action_release("garden_whip")
	await frames(13)
	await snap("split_light")
	await frames(17)
	check(last.directions==[1,3,2,1] and last.can_reset() and last.power==[true,true,true,false],
			"only the splitter turns and the beam reaches both sides")
	aim(last.mirrors[1].global_position)
	await frames(5)
	check(last.guide.visible and last.guide.mirror==1 and last.guide.direction==0,
			"the west mirror previews a northward reflection")
	await snap("west_turn")
	await _turn(last,1)
	await snap("one_bloom")
	await move_to("down",z-43.4)
	aim(last.source.global_position)
	Input.action_press("garden_whip")
	await frames(3)
	Input.action_release("garden_whip")
	await frames(32)
	check(last.directions==[0,3,2,1] and not last.can_reset() and last.lit==[false,false]
			and sun.dials[1].complete,"a precise lash at the sun resets only the current puzzle")
	await move_to("up",z-46.3)
	aim(last.mirrors[1].global_position)
	await frames(5)
	check(last.guide.visible and last.guide.mirror==1 and last.guide.direction==0 and not last.power[1],
			"a dial in shadow shows the same turn")
	await snap("in_shadow")
	await _turn(last,1)
	check(last.lit==[false,false],"the unpowered mirror cannot open a bud")
	await move_to("right",x+28)
	await _turn(last,2,2)
	await move_to("up",z-51.65)
	await _turn(last,3,2)
	await move_to("down",z-46.3)
	await move_to("left",x+22.5)
	await _turn(last,0)
	await frames(25)
	check(last.complete and sun.complete and not last.can_reset() and game.falls==0 and not last.guide.visible,
			"turning the splitter last lights both flowers and hides the guide")
	await snap("both_blooms")


func _highbank(sun) -> void:
	# Stage only the arrival. From here on, test the actual controller
	# pressed against the rock and the camera while climbing and descending.
	var origin: Vector3 = sun.position
	sun.links[2].activate(true)
	sun.links[2].advance(5.0)
	game.player.position = origin+sun.ANCHORS[5]
	await frames(65)
	await snap("bank_approach")
	await move_to("left",origin.x)
	await frames(18)
	await snap("bank_fork")
	Input.action_press("garden_left")
	await frames(28)
	Input.action_press("garden_jump")
	await frames(3)
	Input.action_release("garden_jump")
	await frames(45)
	Input.action_release("garden_left")
	await frames(10)
	check(game.player.is_on_floor() and absf(game.player.position.y-origin.y)<0.05 and
			game.player.position.x<origin.x-1.0 and not sun.rescued, "walking and a tap stop below the moth")
	await snap("bank_foot")
	await leap("left","bank_high")
	check(game.player.is_on_floor() and absf(game.player.position.y-origin.y-1.42)<0.05 and
			sun.rescued and not sun.spent, "a full jump from the foot reaches the moth")
	await frames(25)
	await snap("bank_perch")
	await move_to("right",origin.x+3.4)
	check(game.player.is_on_floor() and sun.bank==5 and game.falls==0 and
			absf(game.player.position.y-origin.y)<0.05, "returned to the lower landing")
	# The hanging vines also frame a jump from the south approach.
	await move_to("down",origin.z-20.95)
	await move_to("left",origin.x-3.54)
	await frames(32)
	await snap("bank_south")
	await leap("up","bank_south")
	check(game.player.is_on_floor() and absf(game.player.position.y-origin.y-1.42)<0.05 and
			game.falls==0, "the south face is climbable from the family approach too")


func _reverse(sun) -> void:
	var x: float = sun.position.x
	var z: float = sun.position.z
	await frames(28)
	await move_to("up",z+1.6)
	await _turn(sun.dials[0],0)
	await wait_bridge(sun.links[0])
	await move_to("right",x+6.6)
	await move_to("up",z)
	await move_to("right",x+14)
	await move_to("right",x+19.62)
	await move_to("up",z-5.2)
	await snap("sun_bank")
	await move_to("right",x+26.6)
	check(game.player.is_on_floor() and absf(game.player.position.y-sun.position.y)<0.05 and game.falls==0,
		"walked around the flower to the far mirror without jumping")
	await _turn(sun.dials[1],1)
	await move_to("down",z+1.5)
	await _turn(sun.dials[1],0,2)
	await frames(26)
	check(sun.dials[1].complete and sun.ferry.ready_to_board,"mirrors also work in reverse order")


func play_echo() -> void:
	pass
