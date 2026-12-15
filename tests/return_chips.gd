extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_chips.gd
const Shore = preload("res://scripts/return/shoreline.gd")
var _polys: Array[PackedVector2Array] = []
var _bounds: Array[Rect2] = []
var _land := 0
var _stones := {}
var _bridge_stones := {}
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 10:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	var route = game.route
	var sun = route.SunPath.new()
	route.sun = sun
	sun.position = route.SUN
	route.add_child(sun)
	sun.build(game)
	var spans = route.bridges.duplicate()
	spans.append_array(sun.links)
	for index in route.REGIONS.size():
		spans.append_array(route.open_zone(game,index).paths)
		spans.append(route.bridges.back())
	for garden in [game.world]+route.gardens:
		for rim in garden.bank_rims:
			_rim(garden,rim)
		_capture(garden.get_node_or_null("CliffChips"),false)
	_land = _polys.size()
	for profile in [Shore.CAUSEWAY,Shore.FALLS,Shore.SPUR]:
		_rim(game.world,Shore.trace(profile))
	for link in spans:
		var batches: Array[Node] = link.find_children("CliffChips","MeshInstance3D",true,false)
		if batches.size() < (2 if link.span >= 10.0 else 1):
			_fail("missing bridge fragments",link.global_position)
		for batch in batches:
			if batch.is_visible_in_tree() or batch.get_parent() not in link._courses:
				_fail("revealed bridge fragments",link.global_position)
		link.activate()
		link.advance(0.65)
		for batch in batches:
			if not batch.visible or not batch.transform.is_equal_approx(Transform3D.IDENTITY):
				_fail("detached from rising bridge",link.global_position)
		link.advance(4.0)
		for course in link._courses:
			_rim(course,course.bank_rims[0])
		for batch in batches:
			if not batch.get_parent().visible:
				_fail("missing seated fragments",link.global_position)
			_capture(batch,true)
	_check()
	print("banks=",_land," spans=",spans.size()," chips=",_stones.size()," moving bridge chips=",_bridge_stones.size())
	print("FAILED CHECKS ",_failures)
	game._stop_effects()
	game.queue_free()
	for i in 5:
		await process_frame
	quit(0 if _failures == 0 else 1)


func _fail(reason: String, p: Variant) -> void:
	print("FAIL ",reason," at ",p)
	_failures += 1


func _rim(body: Node3D, rim: PackedVector2Array) -> void:
	var world := PackedVector2Array()
	for q in rim:
		var p := body.to_global(Vector3(q.x,0,q.y))
		world.append(Vector2(p.x,p.z))
	var box := Rect2(world[0],Vector2.ZERO)
	for p in world:
		box = box.expand(p)
	_bounds.append(box.grow(5.0))
	_polys.append(world)


func _capture(batch: MeshInstance3D, moving: bool) -> void:
	if not batch or batch.get_child_count() != 0:
		_fail("missing mesh or unexpected children",batch)
		return
	var data := batch.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var centers: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var sizes := {}
	for i in points.size():
		var p := points[i]
		if not p.is_finite() or (i%3 == 2 and (p-points[i-1]).cross(p-points[i-2]).length() < 0.000001):
			_fail("invalid triangle",batch.to_global(p))
		var anchor := centers[i]
		sizes[anchor] = maxf(sizes.get(anchor,0.0),Vector2(p.x,p.z).distance_to(anchor))
	for q in sizes:
		var world := batch.to_global(Vector3(q.x,0,q.y))
		if sizes[q] > (0.32 if moving else 0.6):
			_fail("oversized stone",world)
		var anchor := Vector2(world.x,world.z)
		if anchor in _stones:
			_fail("duplicate stone",world)
		_stones[anchor] = sizes[q]
		if moving:
			_bridge_stones[anchor] = true


func _check() -> void:
	var counts := PackedInt32Array()
	counts.resize(_land+3)
	var gap := INF
	for q in _stones:
		var best := INF
		var index := -1
		for i in _polys.size():
			if not _bounds[i].has_point(q):
				continue
			var distance := Shore.distance_to_edge(q,_polys[i])-float(_stones[q])
			if distance < 0.12 or Geometry2D.is_point_in_polygon(q,_polys[i]):
				_fail("touches a bank or a crossing "+str(i),q)
			gap = minf(gap,distance)
			if i < counts.size() and distance < best:
				best = distance
				index = i
		if index >= 0 and best < 3.2 and q not in _bridge_stones:
			counts[index] += 1
	for i in counts.size():
		if counts[i] == 0:
			_fail("bare bank or walkway "+str(i),_bounds[i].get_center())
	print("min ground gap=",gap," nearest per bank and walkway=",counts)
