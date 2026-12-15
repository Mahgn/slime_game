extends "res://tests/return_play.gd"
## Staged at the western shore. Harvest, drop, bloom, board and leave by game input.
func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	for i in 2:
		route._link(route.ECHO.x,route.ECHO.z-i*100-84,route.ECHO.z-i*100-92)
	var garden = route.open_zone(game,2)
	route.unlocked = 6
	route.landed = 6
	var walk = preload("res://tests/return_crown_walk.gd").new()
	walk.t = self
	walk.zone = garden
	walk.game = game
	walk.start = garden.position
	var refuge: Vector3 = garden.position+Vector3(-52,0.04,-52)
	game.player.position = refuge+Vector3.RIGHT*4.65
	game.target = game.player.position
	await frames(42)
	await snap("willow_arrival")
	check(game.skills.found==0 and garden.seeds[0].visible,"seed visible at arrival")
	if not await walk._go(-52,-52):
		await _finish()
		return
	await frames(42)
	await snap("willow_top")
	check(game.skills.found==1 and game.player.is_on_floor(),"seed collected before descent")
	var flower: MeshInstance3D = garden.rose
	check(flower.get_parent()==garden and not game.eye.is_position_in_frustum(flower.global_position)
			and not game.eye.is_position_in_frustum(route.lift.deck.global_position),"reward and lift outside normal view")
	for charged in [false,true]:
		if not await walk.hollow(charged):
			await _finish()
			return
		check(game.skills.found==1 and game.falls==0 and garden.rose==flower
				and game.slime.is_ancestor_of(flower),"one rose and one seed with charged jump=%s"%charged)
		await frames(116)
		check(route.lift.deck.position.is_equal_approx(route.lift.LOW),"empty pad returns")
	Input.action_press("garden_down")
	for i in 330:
		if game.falls: break
		await frames(1)
	Input.action_release("garden_down")
	await frames(20)
	check(game.falls==1 and game.player.is_on_floor() and game.player.position.distance_to(refuge)<0.32,
			"missed lower edge returns to upper garden at %s, falls %s"%[game.player.position-refuge,game.falls])
	check(game.skills.found==1 and flower.global_position.distance_to(game.slime.flower_point())<0.01,
			"rose and seed survive respawn")
	await _finish()
