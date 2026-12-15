extends "res://tests/return_play.gd"
## Staged entry for repeatable landfall, combat, pause and secret checks.
## Uninterrupted input from the title garden is covered in return_play.

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var name_id := "nursery"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			name_id = arg.trim_prefix("--zone=")
	var index: int = game.route.REGIONS.find(name_id)
	var route = game.route
	game.acid = true
	game.battled = true
	if index>0:
		game.skills.core = true
		game.skills.known = index
		game.skills.active = index
	for i in index:
		route._link(route.ECHO.x,route.ECHO.z-i*100-84,route.ECHO.z-i*100-92)
	var zone = route.open_zone(game,index)
	route.unlocked = 4+index
	route.landed = route.unlocked
	game.checkpoint = zone.position+zone.ENTRY
	game.player.position = game.checkpoint
	game.target = game.checkpoint
	await frames(24)
	if name_id == "nursery":
		_check_geodes(zone)
	if check(game.player.is_on_floor(),"grounded at "+name_id):
		var walk = load("res://tests/return_"+name_id+"_walk.gd").new()
		await walk.play(self,zone)
		check(zone.complete and game.skills.found==2 and game.falls==0,"solved "+name_id+" with both seeds")
	print("elapsed=",game.time," checkpoints=",game.checkpoint," seeds=",game.skills.found)
	await _finish()


func _check_geodes(zone: Node3D) -> void:
	var stones := zone.get_node_or_null("Geodes") as MeshInstance3D
	var motes := zone.get_node_or_null("Glints") as MeshInstance3D
	if not check(stones and motes and stones.mesh.get_surface_count() == 1, "batched crystal garden"):
		return
	var stone := stones.get_active_material(0) as ShaderMaterial
	var glint := motes.get_active_material(0) as ShaderMaterial
	var clock: float = stone.get_shader_parameter("wind")
	check(clock > 0.0 and glint.get_shader_parameter("wind") == clock, "shared glint clock")
	check(stone.get_shader_parameter("hero") == game.player.position + game.OFFSET, "crystal focus follows slime")

	var data := stones.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var anchors: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var groups := {}
	for i in range(0, points.size(), 3):
		var normal := (points[i+1] - points[i]).cross(points[i+2] - points[i])
		var valid := normal.length_squared() > 0.0
		# Caps have constant U. On each side triangle the same-U edge rises.
		if uv[i].x == uv[i+1].x and uv[i].x == uv[i+2].x:
			valid = valid and normal.y > 0.0
		else:
			var start := i if uv[i].x == uv[i+2].x else i+1
			valid = valid and points[i+2].y > points[start].y
		if not valid:
			check(false, "inverted crystal facet at %s, vertex %d" % [anchors[i], i])
			return
		groups[anchors[i]] = true
	check(groups.size() == 20, "upright faces in all 20 clusters")
