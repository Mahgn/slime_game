extends "res://tests/return_play.gd"
## godot --headless --path . --fixed-fps 60 --script res://tests/return_spray.gd
## Validate the actual emitters and clock. Wind motion itself needs a rendered view.

const Springs = preload("res://scripts/return/springs.gd")

func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failed += 1


func _on_sheet(index: int, p: Vector3) -> bool:
	var t := sqrt(maxf(0.0, (0.046 - p.y) / 8.4))
	var width: float = Springs.SITES[index].w
	for course: Vector4 in Springs.CURRENTS[index]:
		var along := (p.x - course.z*t) / width
		if absf(p.z - 0.08 - course.w*t) < 0.001 and along > course.x and along < course.y:
			return true
	return false


func _stream(stream: MeshInstance3D, water: ShaderMaterial) -> void:
	var index := int(stream.name.trim_prefix("Spring"))
	_check(stream.mesh.get_surface_count() == 1 and stream.get_active_material(0) == water,
			"spray and sheet share a single surface")
	var data := stream.mesh.surface_get_arrays(0)
	var sources: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var rates: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var bounds := stream.custom_aabb
	var heavy := 0
	var fine := 0
	var mist := 0
	var heights := {}
	var phases := {}
	for i in range(0, sources.size(), 6):
		var p := sources[i]
		if rates[i].x >= 0.0:
			_check(colors[i] == Color.WHITE, "droplet attributes reset between currents")
			for j in 6:
				_check(bounds.has_point(sources[i+j]), "sheet inside bounds")
			continue
		for j in range(1, 6):
			_check(p == sources[i+j] and rates[i] == rates[i+j] and colors[i] == colors[i+j],
					"all corners of a droplet follow one arc")
		if rates[i].y > 0.0:
			heavy += 1
			_check(bounds.has_point(p + Vector3(1.6, -4.2, 1.8)) and
					bounds.has_point(p - Vector3(1.6, 0, 0)), "heavy splash inside bounds")
			continue
		_check(_on_sheet(index, p), "airborne spray starts on a current")
		_check(rates[i].y <= -0.68 and rates[i].y >= -1.08, "bounded lifetime")
		# Up to 1.48 s in the air. Include maximum initial impulse, gust
		# in either direction and the radius of a fully expanded mist quad.
		_check(bounds.has_point(p + Vector3(4.6, 1.6, 2.8)) and
				bounds.has_point(p - Vector3(2.9, 4.9, 1.1)), "airborne spray inside bounds")
		heights[floori(p.y*4)] = true
		phases[floori(fposmod(rates[i].x, 1.0)*10)] = true
		if rates[i].x < -2.0:
			mist += 1
		else:
			fine += 1
	_check(heavy > 0 and fine > heavy and mist > 0 and heights.size() >= 5 and phases.size() >= 8,
			"multiple release heights, phases and weights")
	print(stream.name, " heavy=", heavy, " fine=", fine, " mist=", mist)


func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game._stop_effects()
	for i in 6:
		await process_frame
	for area in [game.world, game.route.gardens[0]]:
		var streams: Array = area.find_children("Spring*", "MeshInstance3D", false, false)
		_check(streams.size() == (4 if area == game.world else 2), "all six waterfalls present")
		for stream: MeshInstance3D in streams:
			_stream(stream, area.water)
		var clock: float = area.water.get_shader_parameter("time")
		_check(clock > 0.0 and is_equal_approx(clock, area.garden._elapsed), "garden and water clocks")
		paused = true
		for i in 4:
			await process_frame
		_check(area.water.get_shader_parameter("time") == clock, "water freezes on pause")
		paused = false
		for i in 4:
			await process_frame
		_check(area.water.get_shader_parameter("time") > clock, "water resumes")
	await _finish()
