extends SceneTree
## Compare the complete, ordered paving mesh against the original full scan.
const Shore = preload("res://scripts/return/shoreline.gd")
const Sun = preload("res://scripts/return/sun_garden.gd")
const Bell = preload("res://scripts/return/bell_garden.gd")

class FullSun extends Sun:
	func _paving_rows(pins: Array[Vector2], _first: int, _cols: int, _pitch: float) -> Array[Vector2]:
		return pins

class FullBell extends Bell:
	func _paving_rows(pins: Array[Vector2], _first: int, _cols: int, _pitch: float) -> Array[Vector2]:
		return pins


func _mesh(island) -> Array:
	island.add_child(island.garden)
	island.add_child(island.motes)
	island.rng.seed = 1917
	island.cut.seed = 5773
	island.geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	if island is Sun:
		var center := Vector2(25, -48)
		var half := Vector2(10, 9)
		var rim := Shore.bank(center, half, "sW", Vector4i(9, 6, 1, 7), "", Vector3.ZERO)
		await island._paving(rim, center, half, Color("c48c6a"))
	else:
		island._bell_paving(Shore.trace(Shore.CHIME), 0, 9, Color("41897f"))
	var arrays: Array = island.geo.commit_to_arrays()
	island.free()
	return arrays


func _initialize() -> void:
	for pair in [[Sun, FullSun], [Bell, FullBell]]:
		var local := await _mesh(pair[0].new())
		var full := await _mesh(pair[1].new())
		if local != full or local[Mesh.ARRAY_VERTEX] == null:
			push_error("Paving mesh mismatch in " + pair[0].resource_path)
			quit(1)
			return
		print("Identical paving vertices: ", local[Mesh.ARRAY_VERTEX].size(), " in ", pair[0].resource_path)
	quit()
