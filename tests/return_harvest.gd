extends "res://tests/return_play.gd"
## Collect a real seed in the nursery, then overlap two pickups to test the HUD.

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var hud = game.find_child("HUD",true,false)
	var zone = game.route.open_zone(game,0)
	game.route.unlocked = 4
	game.route.landed = 4
	game.skills.core = true
	game.skills.known = 1
	game.skills.active = 1
	game.battled = true
	game.acid = true
	game.health -= 1
	zone.relic.hide()
	var fruit: Node3D = zone.seeds[1]
	var anchor := fruit.global_transform
	game.player.position = zone.position+Vector3(50.2,0.06,-51)
	game.target = game.player.position
	await frames(48)
	check(fruit.visible and fruit.global_transform==anchor,"fruit rests in the calyx")
	await snap("rosette")
	Input.action_press("garden_right")
	var source := Vector2.ZERO
	for tick in 60:
		source = game.eye.unproject_position(fruit.global_position)
		await physics_frame
		if not fruit.visible:
			break
	Input.action_release("garden_right")
	if not check(hud._flights.size()==1 and not fruit.visible,"one flight starts at pickup"):
		await _finish()
		return
	var flight = hud._flights[0]
	check((flight.origin*hud.size).distance_to(source)<4.0,"origin projects from the fruit")
	check(game.skills.found==1 and game.health==game.HEARTS,"progress and healing are immediate")
	check(hud._seed_count()==0 and hud.dew_material.get_shader_parameter("seeds")==1,"first counter waits at zero")
	await frames(6)
	await snap("lift")
	key(KEY_ESCAPE,true)
	await process_frame
	key(KEY_ESCAPE,false)
	var elapsed: float = flight.elapsed
	await frames(18)
	check(paused and hud._seed_count()==0 and flight.elapsed==elapsed,"pause freezes flight")
	key(KEY_ESCAPE,true)
	await process_frame
	key(KEY_ESCAPE,false)
	await frames(16)
	await snap("flight")
	check(hud._seed_count()==0,"no early increment after pause")
	await frames(16)
	await snap("approach")
	await frames(6)
	check(hud._seed_count()==1 and hud._bloom>0 and hud._flights.is_empty(),"arrival increments once and pulses")
	await snap("arrival")
	await frames(28)
	check(hud._bloom==0 and game.skills.found==1,"pulse ends and the empty flower stays empty")
	await snap("picked")

	game.skills.found = 4
	game.skills.harvest(game.player.position+Vector3.LEFT)
	await frames(15)
	game.skills.harvest(game.player.position+Vector3.RIGHT)
	await frames(20)
	check(hud._seed_count()==4 and hud._flights.size()==2,"both flights pending")
	await frames(14)
	check(hud._seed_count()==5 and hud.dew_material.get_shader_parameter("seeds")==5,"arrivals stay separate")
	await frames(16)
	check(hud._seed_count()==6 and hud.dew_material.get_shader_parameter("seeds")==6,"last seed opens leaf on arrival")
	await snap("full")

	game.skills.found = 5
	game.skills.harvest(game.player.position)
	await frames(3)
	check(hud._flights.size()==1,"restart during flight")
	game.queue_free()
	await frames(3)
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	hud = game.find_child("HUD",true,false)
	check(hud._seed_count()==0 and hud._bloom==0 and hud._flights.is_empty(),"fresh scene has no live flights")
	await _finish()
