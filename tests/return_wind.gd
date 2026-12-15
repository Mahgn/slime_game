extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_wind.gd
## Check real batch attributes and contact data. The GPU motion needs a window.

const Garden = preload("res://scripts/return/garden.gd")
const Contacts = preload("res://scripts/return/grass_contacts.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _batch(garden: Garden) -> int:
	var stems := garden.get_node("Garden") as MeshInstance3D
	var flowers := garden.get_node("FlowerLight") as MeshInstance3D
	_check(stems.mesh.get_surface_count() == 1 and flowers.mesh.get_surface_count() == 1, "two surfaces")
	_check(garden._breeze.get_shader_parameter("pressure_map") == garden._contact
		and garden._glow.get_shader_parameter("pressure_map") == garden._contact, "shared contact map")
	var data := stems.mesh.surface_get_arrays(0)
	var bends: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var roots: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var trunks := {}
	var rooted := {}
	var hanging := false
	var vine := false
	for i in bends.size():
		var mode := bends[i].y
		if mode == 0.0 and bends[i].x > 1.0:
			trunks[roots[i]] = true
		elif mode < -1.0 and bends[i].x < -mode - 1.2:
			hanging = true
		elif mode == -1.0 and bends[i].x < -0.5:
			vine = true
		elif mode > 0.0 and bends[i].x <= 0.0:
			rooted[roundi(mode) - 1] = true
	_check(trunks.size() > 1 and hanging and vine, "different tree origins, branch and cliff attachments")
	_check(rooted.size() == garden._roots.size(), "all clumps have fixed bases")
	var bulbs: PackedVector2Array = flowers.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var nearest := -1
	var head := Vector2.ZERO
	var distance := INF
	for i in range(0, bulbs.size(), 11):
		var index := roundi(bulbs[i].y) - 1
		if index < 0:
			continue
		var d := garden._roots[index].distance_to(Vector3(-0.76, 0, 4.5))
		if d < distance:
			distance = d
			nearest = index
			head = bulbs[i]
		for j in range(1, 11):
			_check(bulbs[i + j] == bulbs[i], "petals move together")
	_check(nearest >= 0 and distance < 0.5 and bends.has(head), "flower and stem on the first path")
	return nearest


func _parallax(world) -> void:
	var far := world.find_child("DistantRidges", true, false) as MeshInstance2D
	var near := world.find_child("HangingGardens", true, false) as MeshInstance2D
	_check(far != null and near != null, "two skyline layers")
	if not far or not near:
		return
	var sky: ShaderMaterial = world.sky
	var initial: Vector2 = sky.get_shader_parameter("drift")
	var start := near.position
	sky.set_shader_parameter("drift", initial + Vector2(0.25, -0.5))
	await _frames(3)
	var far_shift := far.position
	var near_shift := near.position
	_check(near_shift.y > far_shift.y and far_shift.y > 0.0, "depth on ascent")
	_check(near_shift.x < far_shift.x and far_shift.x < 0.0, "depth on side paths")
	var time: float = far.material.get_shader_parameter("wind")
	_check(time > 0.0 and time == sky.get_shader_parameter("wind"), "mist and leaves share sky time")
	paused = true
	sky.set_shader_parameter("drift", initial)
	await _frames(4)
	_check(near.position == near_shift and far.material.get_shader_parameter("wind") == time, "sky freezes")
	paused = false
	await _frames(3)
	_check(near.position.is_equal_approx(start), "same landmarks on return")


func _sweeps(game, foot: Vector3) -> void:
	const DT := 1.0 / 60.0
	var contacts := Contacts.new()
	var player: CharacterBody3D = game.player
	var start := player.global_position
	player.global_position = foot - Vector3.RIGHT * 0.105
	contacts.capture(game, DT)
	_check(contacts.sweep(foot).is_zero_approx(), "no sweep on spawn")
	player.global_position += Vector3.RIGHT * 0.035
	contacts.capture(game, DT)
	var slow := contacts.sweep(foot)
	player.global_position = foot
	contacts.capture(game, DT)
	var fast := contacts.sweep(foot)
	var left := contacts.sweep(foot + Vector3.FORWARD * 0.48)
	var right := contacts.sweep(foot + Vector3.BACK * 0.48)
	_check(fast.x > 0.99 and fast.z > 0.99 and fast.z <= 1.0 and slow.z > 0.4 and slow.z < 0.6, "speed and direction")
	_check(left.y < -0.5 and right.y > 0.5 and right.z > 0 and right.z < fast.z, "sideways fan and falloff")
	_check(is_equal_approx(Vector2(left.x, left.y).length(), 1.0), "unit leaf direction")
	_check(contacts.sweep(foot + Vector3.RIGHT).is_zero_approx(), "no distant sweep")
	contacts.capture(game, DT)
	_check(contacts.sweep(foot).is_zero_approx() and contacts.sample(foot).z == 1.0, "stationary hero holds without kicking")
	player.global_position += Vector3.LEFT * 0.6
	contacts.capture(game, DT)
	_check(contacts.sweep(player.global_position).is_zero_approx(), "teleport")
	player.global_position += Vector3.LEFT * 0.07 + Vector3.UP * 0.5
	contacts.capture(game, DT)
	_check(contacts.sweep(player.global_position - Vector3.UP * 0.5).is_zero_approx(), "airborne hero")
	player.global_position = start
	var ally: Node3D = game.family[2]
	var home := ally.position
	var from := foot + Vector3.BACK * 2.0
	game.family_hop(2, from, foot, 0.46, DT)
	contacts.capture(game, DT)
	game.family_hop(2, from, foot, 0.5, DT)
	contacts.capture(game, DT)
	_check(contacts.sweep(foot + Vector3.BACK).is_zero_approx(), "moving family above flowers")
	game.family_hop(2, from, foot, 0.96, DT)
	contacts.capture(game, DT)
	game.family_hop(2, from, foot, 1.0, DT)
	contacts.capture(game, DT)
	var landing := contacts.sweep(foot)
	_check(landing.y < -0.99 and landing.z > 0.99, "family landing direction")
	ally.hide()
	contacts.capture(game, DT)
	_check(contacts.sweep(foot).is_zero_approx(), "hidden actor")
	ally.show()
	ally.position += Vector3.LEFT * 0.07
	contacts.capture(game, DT)
	_check(contacts.sweep(foot).is_zero_approx(), "no stale step after reappearance")
	ally.position = home
	print("sweep slow=", slow, " fast=", fast, " left=", left, " family=", landing)


func _actors(game, bed: Garden, index: int, foot: Vector3) -> void:
	var player_at: Vector3 = game.player.global_position
	var bug = game.bugs[0]
	var step := Vector3.RIGHT * 0.17
	game.player.global_position = foot - step
	bug.body.global_position = foot + step
	await _frames(18)
	var overlap := bed._pressure.get_pixel(index, 0)
	_check(overlap.b > 0.99 and overlap.r > 0.95, "hero has priority for equal pressure")
	game.player.global_position = player_at
	await _frames(16)
	_check(bed._pressure.get_pixel(index, 0).b == 1.0, "beetle holds after hero leaves")
	bug.model.hide()
	await _frames(15)
	_check(bed._pressure.get_pixel(index, 0).b < 0.4, "hidden model releases")
	bug.model.show()
	bug.body.global_position = foot - Vector3.RIGHT * 1.28
	bug.goal = foot - step
	var walking_force := 0.0
	for tick in 42:
		await physics_frame
		bug._walk(1.0 / 60.0, game.player)
		var kick: Vector3 = game.footprints.sweep(foot)
		if kick.x > 0.9:
			walking_force = maxf(walking_force, kick.z)
	await _frames(3)
	var landed := bed._pressure.get_pixel(index, 0).b
	_check(landed > 0.98 and bug.body.position.distance_to(foot) < 0.18, "walking beetle presses flowers")
	_check(walking_force > 0.3 and game.footprints.sweep(foot).is_zero_approx(), "beetle scatters leaves until it stops")
	bug.life = 0
	await _frames(4)
	_check(game.footprints.sample(foot).z == 0.0, "dead beetle")
	bug.life = 3
	bug.eaten = true
	await _frames(4)
	_check(game.footprints.sample(foot).z == 0.0, "absorbed beetle")
	bug.eaten = false
	bug.body.global_position = bug.post
	bug.goal = bug.post
	await _frames(90)

	var reach := PackedFloat32Array()
	for i in game.family.size():
		var ally = game.family[i]
		var start: Vector3 = ally.position
		game.family_hop(i, foot - Vector3.RIGHT, foot + Vector3.RIGHT, 0.5, 1.0 / 60.0)
		await _frames(4)
		_check(game.footprints.sample(foot).z == 0.0, "family jump " + str(i))
		game.family_hop(i, foot - Vector3.RIGHT, foot + step, 1.0, 1.0 / 60.0)
		await _frames(16)
		_check(bed._pressure.get_pixel(index, 0).b > 0.99, "family landing " + str(i))
		reach.append(game.footprints.sample(foot + step + Vector3.RIGHT * 0.56).z)
		ally.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(3)
		_check(game.footprints.sample(foot).z == 0.0, "disabled family " + str(i))
		ally.process_mode = Node.PROCESS_MODE_INHERIT
		ally.position = start
	_check(reach[0] > reach[1] and reach[1] > reach[2] and reach[2] > 0.0, "family contact follows size")
	print("overlap=", overlap, " walking=", landed, " beetle sweep=", walking_force, " family at 0.56m=", reach)

	for kind in [1, 2]:
		game._bug(foot + step, game.Bug.Role.TERRACE, kind)
		var special = game.bugs.back()
		await _frames(15)
		_check(bed._pressure.get_pixel(index, 0).b > 0.99, "special enemy " + str(kind))
		special.body.position.y += 1.0
		await _frames(3)
		_check(game.footprints.sample(foot).z == 0.0, "enemy on separate level")
		special.body.position.y -= 1.0
		special.body.queue_free()
		await _frames(4)
		_check(game.footprints.sample(foot).z == 0.0 and game.footprints.sweep(foot).is_zero_approx(), "freed enemy")
		game.bugs.pop_back()
		special.shade.queue_free()
		special.glint.queue_free()
	game.heart = game.Heart.new()
	game.heart.position = foot
	game.add_child(game.heart)
	game.heart.build(game)
	await _frames(12)
	_check(bed._pressure.get_pixel(index, 0).b > 0.98, "thunderflower")
	game.heart.life = 0
	await _frames(15)
	_check(bed._pressure.get_pixel(index, 0).b < 0.4, "thunderflower releases")
	game.heart.queue_free()
	game.heart = null


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	await _frames(3)
	await _parallax(game.world)
	var bed: Garden = game.world.garden
	var index := _batch(bed)
	if index < 0:
		quit(1)
		return
	var foot := bed.to_global(bed._roots[index])
	game.player.global_position = foot + Vector3.UP
	await _frames(18)
	_check(bed._pressure.get_pixel(index, 0).b == 0.0, "jump clears flowers")
	game.player.global_position = foot - Vector3.RIGHT * 0.17
	await _frames(4)
	var first := bed._pressure.get_pixel(index, 0)
	_check(first.b > 0.2 and first.b < 0.9 and first.r > 0.9, "progressive contact away from slime")
	await _frames(24)
	var held := bed._pressure.get_pixel(index, 0)
	var clock := bed._elapsed
	_check(held.b > 0.98 and bed._pressure.get_pixel(0, 0).b == 0.0, "hold only nearby grass down")
	_check(bed._glow.get_shader_parameter("wind_clock") == bed._breeze.get_shader_parameter("wind_clock")
		and clock > 0.0, "shared wind clock")
	paused = true
	game.player.global_position = foot + Vector3.RIGHT * 3.0
	await _frames(10)
	_check(bed._elapsed == clock and bed._pressure.get_pixel(index, 0) == held, "pause freezes contact and wind")
	bed.hide()
	paused = false
	await _frames(10)
	_check(bed._elapsed == clock and bed._pressure.get_pixel(index, 0) == held, "hidden garden freezes")
	bed.show()
	await _frames(15)
	var recovering := bed._pressure.get_pixel(index, 0).b
	_check(recovering > 0.15 and recovering < 0.6, "soft recovery")
	await _frames(90)
	_check(bed._pressure.get_pixel(index, 0).b == 0.0, "complete recovery")
	print("path=", foot, " first=", first.b, " hold=", held.b, " recovery=", recovering)
	_sweeps(game, foot)
	await _actors(game, bed, index, foot)
	var route = game.route
	var across: Garden
	for region in route.REGIONS.size():
		var zone = route.open_zone(game, region)
		for link in zone.paths:
			if across or absf(link.global_basis.z.x) < 0.75:
				continue
			link.activate()
			link.advance(4.0)
			for course in link._courses:
				if not course.garden._roots.is_empty():
					across = course.garden
					break
	for island in route.gardens:
		var grove: Garden = island.garden
		var point := grove.to_global(grove._roots[0])
		game.player.global_position = point
		island.set_focus(point + game.OFFSET)
		await _frames(12)
		_check(grove._pressure.get_pixel(0, 0).b > 0.9, "world contact at " + str(point))
		var hero: Vector3 = grove._breeze.get_shader_parameter("hero")
		_check(hero.distance_to(point + game.OFFSET) < 0.001, "world-space hero cutout")
	_check(across != null, "planted east-west bridge")
	if across:
		game.player.global_position = across.to_global(across._roots[0]) + Vector3.LEFT * 0.2
		await _frames(12)
		var contact := across._pressure.get_pixel(0, 0)
		_check(contact.b > 0.9 and contact.r > 0.95, "world direction on rotated bridge")
		print("gardens=", route.gardens.size() + 1, " bridge=", contact)
	game._stop_effects()
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await _frames(5)
	OS.delay_msec(210)
	await _frames(8)
	print("FAILED CHECKS ", failures)
	quit(0 if failures == 0 else 1)
