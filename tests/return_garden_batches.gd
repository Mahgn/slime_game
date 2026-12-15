extends SceneTree
## Compare the actual streamed gardens to synchronous practice entry.
## Run with --headless --path . --script res://tests/return_garden_batches.gd

const Garden = preload("res://scripts/return/garden.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)


func _compare(original: Garden, streamed: Garden, label: String, material: ShaderMaterial) -> void:
	var reference := original.get_node(label) as MeshInstance3D
	var full := reference.mesh.surface_get_arrays(0)
	var vertices := 0
	var indices := 0
	var count := 0
	for part in streamed.get_children():
		if not part is MeshInstance3D or not str(part.name).begins_with(label):
			continue
		count += 1
		_check(part.get_active_material(0) == material and part.cast_shadow == reference.cast_shadow
			and part.extra_cull_margin == reference.extra_cull_margin, label + " rendering")
		var data: Array = part.mesh.surface_get_arrays(0)
		var size: int = data[Mesh.ARRAY_VERTEX].size()
		for slot in Mesh.ARRAY_MAX:
			if full[slot] == null or slot == Mesh.ARRAY_INDEX:
				continue
			var stride := 4 if slot == Mesh.ARRAY_TANGENT else 1
			_check(data[slot] == full[slot].slice(vertices * stride, (vertices + size) * stride),
				"%s attribute %d" % [part.name, slot])
		var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in triangles.size():
			triangles[i] += vertices
		_check(triangles == full[Mesh.ARRAY_INDEX].slice(indices, indices + triangles.size()), label + " winding")
		vertices += size
		indices += triangles.size()
	_check(count > 1 and vertices == full[Mesh.ARRAY_VERTEX].size()
		and indices == full[Mesh.ARRAY_INDEX].size(), label + " complete")
	print(label, " batches ", count, " vertices ", vertices)


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var route = game.route
	for index in route.REGION_SCRIPTS.size():
		print(route.REGIONS[index])
		var instant = route.REGION_SCRIPTS[index].new()
		var staged = route.REGION_SCRIPTS[index].new()
		staged.build_deadline = 1  # Force a yield at every budget boundary.
		for zone in [instant, staged]:
			zone.game = game
			zone.position = route.ECHO + Vector3.FORWARD * (100.0 * index)
			zone.process_mode = Node.PROCESS_MODE_DISABLED
			zone.hide()
			route.add_child(zone)
			zone.build(false, true)
		var garden: Garden = staged.garden
		while staged.continue_build.has_connections():
			var before := garden.get_child_count()
			staged.continue_build.emit()
			_check(garden.get_child_count() - before <= 1, "one upload per expired budget")
		_compare(instant.garden, garden, "Garden", garden._breeze)
		_compare(instant.garden, garden, "FlowerLight", garden._glow)
		_check(instant.garden._roots == garden._roots, "same wind anchors and contact indices")
		var last := garden._roots.size() - 1
		game.player.global_position = garden.to_global(garden._roots[last])
		game.footprints._add(game.player, 0.93, 0.0)
		for bed in [instant.garden, garden]:
			bed._brush(0.016)
		_check(garden._pressure.get_pixel(last, 0).b > 0.0
			and garden._pressure.get_data() == instant.garden._pressure.get_data(), "same footprint in final batch")
		# Compare the index with a full pressure scan after moving the garden,
		# including cells across the origin and recovery outside every footprint.
		garden.position += Vector3(137.0, 0.0, 17.0)
		game.footprints._cells.clear()
		game.player.global_position = garden.to_global(garden._roots[0])
		game.footprints._add(game.player, 0.93, 0.0)
		garden._brush(2.0)
		_check(garden._pressure.get_pixel(0, 0).b > 0.99, "moved bed responds to player")
		for i in garden._roots.size():
			var expected: float = game.footprints.sample(garden.to_global(garden._roots[i])).z
			_check(absf(garden._pressure.get_pixel(i, 0).b - expected) < 0.001, "same pressure as full scan")
		game.footprints._cells.clear()
		garden._brush(2.0)
		_check(garden._brushed.is_empty(), "recovered clumps leave the active set")
		instant.free()
		staged.free()
	game._stop_effects()
	game.queue_free()
	for i in 8:
		await process_frame
	print("FAILED CHECKS ", failures)
	quit(1 if failures else 0)
