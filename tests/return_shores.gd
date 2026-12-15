extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_shores.gd
## Compare the authored banks with live terrain collisions, including inlets.

const START_HEIGHTS := [0.0, 0.0, 1.36, 2.90]
const BANK_COUNT := 48
const Crown = preload("res://scripts/return/crown.gd")
const EDGE_STEP := 0.20
const EDGE_OFFSET := 0.012
const EPS := 0.002

var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var failures := 0
var banks := 0
var edge_pairs := 0
var interiors := 0
var coves := 0
var total_area := 0.0
var label := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 10:
		await process_frame
	# Disabling the entire branch would also unregister collision objects.
	game.set_physics_process(false)
	game.set_process(false)
	var route = game.route
	var sun = route.SunPath.new()
	route.sun = sun
	sun.position = route.SUN
	route.add_child(sun)
	sun.build(game)
	for index in route.REGIONS.size():
		route.open_zone(game, index)
	for i in 3:
		await physics_frame
	space = game.get_world_3d().direct_space_state
	ray.collision_mask = 1
	ray.hit_back_faces = false
	var bodies: Array[Node] = game.find_children("*", "CollisionObject3D", true, false)
	for isle in [game.world] + route.gardens:
		_check_garden(isle, bodies, isle == game.world)
	if banks != BANK_COUNT or edge_pairs == 0 or interiors == 0 or coves == 0:
		label = "route"
		_fail("incomplete shore coverage")
	print("SHORES banks=%d area_m2=%.3f edge_pairs=%d interiors=%d cove_probes=%d" % [
		banks, total_area, edge_pairs, interiors, coves])
	print("FAILED CHECKS ", failures)
	space = null
	ray = null
	game._stop_effects()
	game.queue_free()
	for i in 8:
		await process_frame
	quit(0 if failures == 0 else 1)


func _check_garden(isle, bodies: Array[Node], start: bool) -> void:
	label = isle.get_script().resource_path.get_file()
	var floors: Array[CollisionShape3D] = []
	# Islands creates one triangle mesh per rim, in order. The three fixed
	# walkways have their own rims. Mobile decks belong to separate branches.
	for body in isle.get_children():
		if body is StaticBody3D and body.name.begins_with("Bank"):
			for child in body.get_children():
				if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:
					floors.append(child)
	if floors.size() != isle.bank_rims.size() or (start and floors.size() != START_HEIGHTS.size()):
		_fail("found %d floors for %d banks" % [floors.size(), isle.bank_rims.size()])
		return
	for i in floors.size():
		label = "%s bank %d" % [isle.get_script().resource_path.get_file(), i]
		# A ray just offshore may legitimately hit a neighbour, bridge or tree.
		# Only query this bank. Do not edit collision layers or remove props.
		var exclude: Array[RID] = []
		for body: CollisionObject3D in bodies:
			if body != floors[i].get_parent():
				exclude.append(body.get_rid())
		ray.exclude = exclude
		var y: float = START_HEIGHTS[i] if start else 0.0
		if isle is Crown and Geometry2D.is_point_in_polygon(Vector2(-54, -41), isle.bank_rims[i]):
			y = Crown.Lift.LOW.y
		_check_bank(isle, isle.bank_rims[i], floors[i], y)


func _check_bank(isle: Node3D, rim: PackedVector2Array, floor_shape: CollisionShape3D, y: float) -> void:
	if not _simple(rim):
		return
	var area := 0.0
	for i in rim.size():
		area += (rim[i - 1] - rim[0]).cross(rim[i] - rim[0]) * 0.5
	var triangles := Geometry2D.triangulate_polygon(rim)
	if area <= 1.0 or triangles.is_empty():
		_fail("invalid winding, area or triangulation: %.5f m2" % area)
		return
	var collision_area := 0.0
	var points: PackedVector3Array = floor_shape.shape.get_faces()
	var local := floor_shape.get_parent_node_3d().transform * floor_shape.transform
	for i in range(0, points.size(), 3):
		var a := local * points[i]
		var b := local * points[i + 1]
		var c := local * points[i + 2]
		if absf(a.y - y) < EPS and absf(b.y - y) < EPS and absf(c.y - y) < EPS:
			collision_area += absf((b - a).cross(c - a).y) * 0.5
	if absf(area - collision_area) > EPS:
		_fail("rim %.5f m2, collision %.5f m2" % [area, collision_area])
	banks += 1
	total_area += area
	for i in range(0, triangles.size(), 3):
		var center := (rim[triangles[i]] + rim[triangles[i + 1]] + rim[triangles[i + 2]]) / 3.0
		_probe(isle, center, y, true)
		interiors += 1
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		var c := rim[(i + 1) % rim.size()]
		var steps := ceili(a.distance_to(b) / EDGE_STEP)
		var outward := a.direction_to(b).orthogonal() * EDGE_OFFSET
		for j in steps:
			var q := a.lerp(b, (j + 0.5) / steps)
			_probe(isle, q - outward, y, true)
			_probe(isle, q + outward, y, false)
			edge_pairs += 1
		# A convex proxy would fill this triangle. Sample from the inside
		# corner towards the chord, staying out of any neighbouring cape.
		if (b - a).cross(c - b) < 0.0:
			for t: float in [0.25, 0.55, 0.85]:
				var q := b.lerp((a + c) * 0.5, t)
				if not Geometry2D.is_point_in_polygon(q, rim):
					_probe(isle, q, y, false)
					coves += 1


func _simple(rim: PackedVector2Array) -> bool:
	var n := rim.size()
	if n < 3:
		_fail("fewer than three vertices")
		return false
	for i in n:
		var a := rim[i - 1]
		var b := rim[i]
		if not b.is_finite() or a.distance_to(b) < EPS:
			_fail("invalid vertex %d" % i)
			return false
		for j in range(i + 2, n):
			if i == 0 and j == n - 1:
				continue
			var pair := Geometry2D.get_closest_points_between_segments(a, b, rim[j - 1], rim[j])
			if pair[0].distance_to(pair[1]) < EPS:
				_fail("edges ending at %d and %d cross or touch" % [i, j])
				return false
	return true


func _probe(isle: Node3D, q: Vector2, y: float, land: bool) -> void:
	var p := isle.to_global(Vector3(q.x, y, q.y))
	ray.from = p + Vector3.UP * 0.25
	ray.to = p - Vector3.UP * 0.25
	var hit := space.intersect_ray(ray)
	if land:
		if hit.is_empty() or absf(hit.position.y - p.y) > EPS or hit.normal.y < 0.99:
			_fail("missing or uneven ground at local %s, world %s" % [q, p])
	elif not hit.is_empty():
		_fail("invisible ground at local %s, world %s" % [q, hit.position])


func _fail(reason: String) -> void:
	failures += 1
	if failures <= 25:
		print("FAIL ", label, " ", reason)
