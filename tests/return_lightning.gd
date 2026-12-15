extends "res://tests/return_play.gd"
## godot --headless --path . --fixed-fps 60 --script res://tests/return_lightning.gd
var zone

func _pause_bolt() -> void:
	var bolt = zone.bolt
	var energy: float = bolt.light.light_energy
	var age: float = bolt.age
	var clock: float = zone.timer
	paused = true
	await frames(9)
	check(energy > 0 and bolt.light.light_energy == energy and bolt.age == age and zone.timer == clock
			and is_equal_approx(bolt.arc.get_shader_parameter("age"), age)
			and is_equal_approx(bolt.ripple.get_shader_parameter("age"), age), "paused channel, light, wave and socket")
	paused = false

func _position_at(index: int, shift: float) -> void:
	game.player.position = zone.position + zone.CUPS[index] + Vector3(shift, 0.02, 0)
	game.player.velocity = Vector3.ZERO
	game.target = game.player.position
	for i in 70:
		await physics_frame
		if zone.focus == index and zone.timer >= 0.61:
			break
	check(zone.focus == index and zone.timer < 0.64 and zone.bolt.visible and not zone.bolt.channel.visible,
			"ground warning before the leader")

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.acid = true
	game.battled = true
	game.skills.core = true
	game.skills.known = 2
	game.skills.equip(2)
	var route = game.route
	for i in 2:
		route._link(route.ECHO.x,route.ECHO.z-i*100-84,route.ECHO.z-i*100-92)
	zone = route.open_zone(game,2)
	route.unlocked = 6
	route.landed = 6
	var bolt = zone.bolt
	await _position_at(0,0.65)
	await frames(14)
	check(bolt.channel.is_visible_in_tree() and bolt.age < 0 and game.health == game.HEARTS,
			"leader is harmless before contact")
	await _pause_bolt()
	game.player.position.x += 1.12
	await frames(12)
	check(zone.focus == -1 and not bolt.visible and bolt.light.light_energy == 0
			and not zone.charged[0] and game.health == game.HEARTS, "leaving interrupts the warning")

	await _position_at(0,0.65)
	var mesh: ArrayMesh = bolt.channel.mesh
	var arrays := mesh.surface_get_arrays(0)
	var depths := {}
	for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
		depths[roundi(uv.x)] = true
	check(mesh.get_aabb().end.y > 14.0 and depths.has_all([0,1,2,3]), "channel above frame, two fork depths and flare")
	Input.action_press("garden_skill")
	await frames(2)
	Input.action_release("garden_skill")
	await frames(20)
	check(zone.timer > 0.97 and zone.timer < 1 and not zone.charged[0] and game.skills.guard > 0, "one second to guard")
	await frames(1)
	check(zone.charged[0] and game.skills.spent == 1 and game.health == game.HEARTS
			and bolt.age == 0 and bolt.ripple.get_shader_parameter("caught"), "guard consumes the strike once")
	check(bolt.channel.position.is_equal_approx(game.player.position - zone.position + bolt.HEAD)
			and is_equal_approx(bolt.pool.position.x, zone.CUPS[0].x), "arc touches the slime off centre, wave stays on socket")
	await _pause_bolt()
	await frames(7)
	check(bolt.visible and bolt.channel.mesh == mesh and bolt.age > 0.1 and game.skills.spent == 1,
			"echo follows the same channel without another hit")
	await frames(24)
	check(not bolt.visible and bolt.light.light_energy == 0, "afterglow fades")

	await _position_at(1,0.0)
	check(bolt.channel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != arrays[Mesh.ARRAY_VERTEX], "new path per strike")
	await frames(23)
	check(game.health == game.HEARTS-1 and not zone.charged[1] and bolt.visible and bolt.age == 0
			and not bolt.ripple.get_shader_parameter("caught"), "unguarded strike deals one hit")
	await frames(15)
	check(game.health == game.HEARTS-1 and bolt.age > 0.21, "next countdown does not cancel the previous glow")
	game._clear()
	check(not bolt.visible and bolt.light.light_energy == 0 and zone.timer == 0 and zone.focus == -1,
			"return clears residual charge and light")
	await _finish()
