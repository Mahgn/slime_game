extends "res://tests/return_play.gd"
## Stage the final blow in the isolated arena. Let the family come home,
## the camera settle and the actual victory code run at 60 physics ticks/s.

func _reunion(count: int) -> void:
	if is_instance_valid(game):
		game.queue_free()
		await frames(3)
	game = load("res://scenes/return/heart.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.battled = true
	game.skills.core = true
	game.skills.found = count
	game.heart.life = 1
	game.heart._damage(game,game.heart.CORE,Vector3.FORWARD)
	game.player.position = game.home+Vector3(0.9,0.04,0.8)
	game.target = game.player.position
	for tick in 340:
		await physics_frame
		if game.won:
			break
	check(game.won and game.heart.gathered() and game.finish==0.0,"reunion with %d seeds"%count)

func _test() -> void:
	await _reunion(0)
	await frames(130)
	check(game.sowing==null and game.dawn==null,"empty harvest keeps the ordinary ending")
	await snap("empty")
	for count in range(1,7):
		await _reunion(count)
		var hud = game.find_child("HUD",true,false)
		var garden = game.sowing
		if not check(garden!=null and garden._plants.size()==count and hud._seed_count()==count,
				"%d seeds at the counter, one site each"%count):
			await _finish()
			return
		var remaining := count
		var landed := 0
		var in_order := true
		var synced := true
		var on_target := true
		for tick in 238:
			await physics_frame
			var n: int = hud._seed_count()
			in_order = in_order and n in [remaining,remaining-1] and game.skills.found==count
			remaining = n
			for i in count:
				var sprig = garden._plants[i]
				var elapsed: float = garden.since_launch(i)
				synced = synced and sprig.visible==(elapsed>garden.FLIGHT)
				if sprig.visible and landed==i:
					landed += 1
					var target: Vector2 = game.eye.unproject_position(garden.soil(i))
					on_target = on_target and hud._seed_path(target,0.0,true)==hud.SEED_ICON \
							and hud._seed_path(target,1.0,true).distance_to(game.eye.unproject_position(sprig.global_position))<0.1
				if tick==69 and count==6 and i==0:
					var clock: float = game.finish
					var pose: Vector3 = sprig.scale
					paused = true
					await frames(14)
					check(game.finish==clock and garden.since_launch(i)==elapsed and sprig.scale==pose
							and hud._seed_count()==n,"pause freezes flight, counter and growth")
					paused = false
			if count==6 and tick in [3,37,68,99,130,232]:
				await snap("sowing_%03d"%tick)
		check(in_order and remaining==0 and synced and on_target and landed==count,
				"%d launches, exact arrivals and sprouts without spending progress"%count)
		var opened := 0
		for sprig in garden._plants:
			if sprig.flower.get_shader_parameter("opened")==1.0 and sprig.halo.visible:
				opened += 1
		check((game.dawn!=null)==(count==6) and opened==(6 if count==6 else 0),
				"only a full garden blooms (%d/6)"%count)
		if count==3:
			await snap("partial")

	await _reunion(6)
	await frames(35)
	var old = game.sowing
	key(KEY_R,true)
	await frames(5)
	key(KEY_R,false)
	game = current_scene
	check(not is_instance_valid(old) and not game.won and game.sowing==null
			and game.dawn==null and game.skills.found==0,"restart mid-flight discards the epilogue")
	await _finish()
