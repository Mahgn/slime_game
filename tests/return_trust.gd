extends "res://tests/return_play.gd"

func _stand(p: Vector3) -> void:
	game.player.position = p+Vector3.UP*0.04
	game.player.velocity = Vector3.ZERO
	game.target = game.player.position
	await frames(12)

func _press(action: String) -> void:
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(2)

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(16)
	game.preferences.show_hints = true
	var hud = game.find_child("HUD",true,false)
	check(hud._hint()==["WASD","Движение"],"first control is a verb, not a waypoint")
	await frames(212)
	check(hud._hint().is_empty(),"idle control expires")
	await move_to("right",2.5)
	await move_to("left",game.SPAWN.x)
	check(game.battled and game.bridge_roots!=null and hud._hint().is_empty(),"no route text while retreating")
	game.acid = true
	game.skills.core = true
	game.skills.known = 2
	game.skills.equip(1)
	var route = game.route
	game.grove = route.Grove.new()
	game.grove.position = route.GLADE
	game.add_child(game.grove)
	game.grove.build(game)
	route.unlocked = 2
	route.landed = 2
	await _stand(route.GLADE+Vector3(0,0,3.8))
	aim(route.GLADE+game.grove.BELLS[0])
	await frames(18)
	check(game.grove.bells[0]._dew>0.95 and game.grove.active<0 and hud._hint().is_empty(),"aim lights a bell without triggering it")
	await snap("bell_aim")
	var nursery = route.open_zone(game,0)
	route.unlocked = 4
	route.landed = 4
	await _stand(nursery.position+Vector3(-8.1,0,-25))
	var sprout = nursery.court[0]
	var spitter = nursery.court[1]
	game.skills.equip(1)
	check(hud._hint().is_empty(),"no instructions for the two living guards")
	sprout.provoke(game.player.position,true)
	aim(sprout.body.position)
	await _press("garden_acid")
	await frames(40)
	print("DEFLECT ",hud._hint(),game.deflected,sprout.body.position)
	check(game.deflected>0 and hud._hint().is_empty(),"deflection plays without telling the player how to win")
	await snap("court_deflect")
	game.health = 2
	game._damage(spitter,3)
	game.skills.equip(2)
	await _stand(spitter.body.position+Vector3(0,0,1.3))
	print("HEAL ",hud._hint())
	check(game.healing_nearby() and hud._hint()==["E","Удерживать для поглощения"],"first absorb control")
	await snap("court_heal")
	Input.action_press("garden_absorb")
	await frames(13)
	check(game.sip>0 and hud._hint().is_empty(),"progress replaces the control")
	Input.action_release("garden_absorb")
	await frames(3)
	check(game.health==2 and not spitter.eaten and game.sip==0,"interrupted healing spends nothing")
	Input.action_press("garden_absorb")
	await frames(52)
	Input.action_release("garden_absorb")
	await frames(3)
	check(game.health==3 and spitter.eaten and not game.healing_nearby(),"one extra heart from a familiar spitter")
	check(game.skills.active==2 and game.skills.known==2,"healing keeps the equipped skill")
	check(hud._hint().is_empty(),"no healing notification")
	for bug in nursery.ridge:
		game._damage(bug,4)
	nursery._hidden[1].strip()
	game.deflected = 0
	await _stand(nursery.position+Vector3(30.6,0,-48.45))
	check(hud._hint().is_empty() and game.skills.active==2,"no written solution with shell equipped")
	await _press("garden_swap")
	check(game.skills.active==1 and hud._hint().is_empty(),"swapping does not repeat the skill prompt")
	var tide = route.open_zone(game,1)
	route.unlocked = 5
	route.landed = 5
	game._damage(tide.guards[0],5)
	var shell = tide.shells[0]
	await _stand(shell.global_position)
	await frames(10)
	check(shell.charge>0 and shell._foam.albedo_color.is_equal_approx(Color("ffc44e"))
			and hud._hint().is_empty(),"the unguarded spring takes the colour of the shield")
	await snap("spring")
	var crown = route.open_zone(game,2)
	route.unlocked = 6
	route.landed = 6
	check(crown.hint(Vector3(29,0,-52)).is_empty(),"amber gives no prompt for the nearby optional circle")
	game._damage(crown.patrol[2],5)
	game._damage(crown.patrol[3],5)
	check(crown.hint(Vector3(26,0,-26)).is_empty(),"guard prompt clears before bridge")
	await _stand(crown.position+crown.CUPS[0])
	await _press("garden_swap")
	print("STORM ",hud._hint())
	check(crown.focus==0 and game.skills.active==2 and hud._hint().is_empty()
			and crown.circles[0].visible and crown.circles[0].scale.x<1,"storm closes the gold ring without a prompt")
	await snap("socket")
	await _press("garden_skill")
	check(game.skills.guard>0 and hud._hint().is_empty(),"guard held in circle")
	await frames(55)
	check(crown.charged[0],"caught lightning")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(5)
	check(hud.menu.seed_counts==[0,0,0],"three regional seed counts in pause")
	await snap("seed_totals")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(5)
	crown.complete = true
	crown.flight = 1.0
	await _stand(crown.position+Vector3(0,0,-79.75))
	await wait_bridge(route.bridges[6])
	var entry: Vector3 = game.heart.position+game.heart.ENTRY
	await _stand(entry)
	aim(game.heart.position)
	await frames(18)
	check(game.heart._dew>0.95 and game.heart.phase==game.heart.Phase.BUD and hud._hint().is_empty(),"dormant flower responds to aim")
	await snap("nectar")
	check(game.health==game.HEARTS and game.checkpoint==entry,"first entry")
	for attempt in 2:
		game.health = 1
		await move_to("down",game.heart.position.z+13)
		await move_to("down",crown.position.z-80)
		check(game.checkpoint!=entry,"back at crown")
		await move_to("up",game.heart.position.z+13)
		await move_to("up",entry.z)
		check(game.checkpoint==entry and game.health==1,"repeat entry without healing")
		if attempt==0:
			game.player.position.y = -20
		else:
			game.take_hit(Vector3.BACK)
		await frames(85)
		check(game.player.position.distance_to(entry)<0.16 and game.falls==attempt+1,"fall or death returns to arena")
	await _finish()
