extends "res://tests/return_play.gd"
## Stage landings instead of repeating the full walk through every garden.
## The lattice, pickup, fall, ferry, arch crossing and restart run on game time.

func _stand(zone,x: float,z: float) -> void:
	game.player.position = zone.position+Vector3(x,0.06,z)
	game.player.velocity = Vector3.ZERO
	game.target = game.player.position
	await frames(12)
	check(game.player.is_on_floor(),"land on shore (%s,%s)"%[x,z])

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	game.skills.core = true
	game.skills.known = 1
	game.skills.active = 1
	var nursery = route.open_zone(game,0)
	nursery.relic.hide()
	route.unlocked = 4
	route.landed = 4
	var walk = load("res://tests/return_nursery_walk.gd").new()
	walk.t = self
	walk.game = game
	walk.zone = nursery
	walk.start = nursery.position
	await _stand(nursery,2,-49)
	await walk._acid(nursery.HEART)
	await walk._spikes(nursery.HEART)
	await _stand(nursery,-2,-49)
	await walk._spikes(nursery.HEART)
	await wait_bridge(nursery._exit)
	check(nursery.complete and nursery._exit.ready_to_cross and game.skills.found==0,"exit opens with both secrets skipped")

	game.health -= 1
	await _stand(nursery,53,-51)
	check(game.skills.found==1 and not nursery.seeds[1].visible and game.health==game.HEARTS,"maple seed heals once after the exit opens")
	var safe: Vector3 = game.checkpoint
	check(safe.distance_to(nursery.position+Vector3(51,0,-51))<0.1,"maple island is a safe checkpoint")
	Input.action_press("garden_right")
	for i in 150:
		await physics_frame
		if not game.player.is_on_floor():
			break
	Input.action_release("garden_right")
	await frames(94)
	check(game.falls==1 and game.player.position.distance_to(safe)<0.12,"fall returns to the secret shore")
	check(game.skills.found==1 and not nursery.seeds[1].visible and nursery.complete,"fall retains the seed and the solved lattice")
	game.health -= 1
	await move_to("right",nursery.position.x+53)
	check(game.skills.found==1 and game.health==game.HEARTS-1,"returning to the seed cannot grant a second heal")
	await _stand(nursery,0,-77)
	for i in 440:
		if nursery.flight>=1:
			break
		await physics_frame
	check(nursery.flight>=1 and route.unlocked==4,"family reaches the arch before the next zone loads")
	await move_to("up",nursery.position.z-80)
	await frames(38)
	if not check(route.unlocked==5 and route.zones.size()==2 and game.skills.found==1,"arch opens tide with one seed and a skipped secret"):
		await _finish()
		return
	var tide = route.zones.back()
	await move_to("up",nursery.position.z-88)
	await move_to("up",tide.position.z+5.75)
	check(route.landed==5 and game.falls==1 and game.skills.found==1,"walk across the bridge without losing the seed")
	await _stand(tide,-27,1)
	check(game.skills.found==2 and not tide.seeds[0].visible,"grotto seed adds to the nursery total")
	await _stand(nursery,-48,-25)
	check(game.skills.found==3 and not nursery.seeds[0].visible,"a skipped secret remains available on returning")
	await _stand(tide,-27,1)
	check(game.skills.found==3 and route.unlocked==5 and route.zones.size()==2,"revisiting cannot duplicate seeds or gardens")
	key(KEY_ESCAPE,true)
	await process_frame
	await process_frame
	key(KEY_ESCAPE,false)
	var progress := game.find_child("SeedProgress",true,false) as Label
	check(progress!=null and progress.text.contains("Ясли  2/2") and progress.text.contains("Прилив  1/2")
			and not progress.text.contains("Корона"),"pause shows each visited garden's seeds after backtracking")
	key(KEY_R,true)
	await frames(12)
	key(KEY_R,false)
	check(paused and game==current_scene and game.skills.found==3,"R preserves seeds until confirmation")
	key(KEY_DOWN,true)
	key(KEY_DOWN,false)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await frames(9)
	game = current_scene
	check(not paused and game.skills.found==0 and game.falls==0 and game.route.zones.is_empty() and not game.route.unlocked,"restart clears all seeds, gardens and checkpoints")
	await _finish()
