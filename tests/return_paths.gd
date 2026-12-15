extends "res://tests/return_play.gd"
## Stage each side of the west thicket, or walk the entire grove from landfall.
## Nursery and crown use return_echo with the normal walk scripts.

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	game.bridge_roots = null
	route.unlocked = 2
	route.landed = 2
	game.grove = route.Grove.new()
	game.grove.position = route.GLADE
	game.add_child(game.grove)
	game.grove.build(game)
	if "--walk" in OS.get_cmdline_user_args():
		game.checkpoint = route.GLADE+game.grove.ENTRY
		game.player.position = game.checkpoint
		game.target = game.checkpoint
		await play_grove()
		check(game.grove.complete() and route.landed==3 and game.falls==0,"crossed grove to sun")
	else:
		await _test_cover("--hero" in OS.get_cmdline_user_args())
	await _finish()


func _test_cover(hero_shoots: bool) -> void:
	var grove = game.grove
	grove.tuned[0] = true
	grove._open_forks(game)
	grove.lilies[0].bloom()
	grove.lilies[1].bloom()
	await frames(40)
	game.player.position = grove.position+Vector3(-17.18,0.04,0)
	game.target = game.player.position
	await frames(10)
	await snap("west_cover")
	check(grove.cover.collision_layer!=0 and game.player.is_on_floor(),"solid cover at landing")
	if hero_shoots:
		await shoot(grove.cover.global_position)
	for i in (18 if hero_shoots else 150):
		if not is_instance_valid(grove.cover) or grove.cover.collision_layer==0:
			break
		await frames(1)
	var who := "player" if hero_shoots else "sentry"
	check(not is_instance_valid(grove.cover) or grove.cover.collision_layer==0,who+" dissolved cover")
	check(game.health==4 and grove.guards[0].life==3 and grove.guards[1].life==3,
		"first shot stopped at roots")


func play_sun() -> void:
	pass
