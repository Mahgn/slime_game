extends SceneTree
## godot --headless --path . --script res://tests/return_ground.gd
## Independent probes of the live floor bodies and the generated stone mesh.

const SCENE := "res://scenes/return/ascent.tscn"
const STONE := "res://shaders/return/stone.gdshader"
const EDGE_LIMIT := 0.100
const HEIGHT_LIMIT := 0.050
const CELL := 0.4

var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var grid := {}
var faces := PackedVector3Array()
var failures := 0
var heights := 0
var edges := 0
var gaps := 0
var seams := 0
var max_height := 0.0
var max_edge := 0.0
var height_at := Vector3.ZERO
var edge_at := Vector3.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null:
		quit(1)
		return
	var game := packed.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	for frame in 4:
		await physics_frame
	var world := game.get("world") as Node3D
	if world == null or not _prepare(game, world):
		_fail("missing floor bodies or visible stone triangles")
	else:
		_crossings()
	grid.clear()
	faces.clear()
	var garden: Node3D = game.get("route").gardens[2]
	if not _prepare(game, garden, 7):
		_fail("missing Sun Gardens terrain")
	else:
		_sun_gaps(garden.global_position)
	space = null
	ray = null
	game.queue_free()
	# The long synchronous probe can consume a whole timer tick. Give the
	# separate audio mixer a real interval to retire the ambience playback.
	for frame in 8:
		await process_frame
	OS.delay_msec(210)
	for frame in 8:
		await process_frame
	if heights == 0 or edges == 0 or gaps == 0:
		_fail("incomplete sampling")
	print("GROUND %s heights=%d seams=%d edges=%d gap_probes=%d failures=%d" % [
		"PASS" if failures == 0 else "FAIL", heights, seams, edges, gaps, failures])
	print("max height delta %.4f m at %s, max edge delta %.4f m at %s" % [
		max_height, height_at, max_edge, edge_at])
	quit(0 if failures == 0 else 1)


func _fail(message: String) -> void:
	failures += 1
	if failures <= 40:
		print("FAIL ", message)


func _prepare(game: Node3D, world: Node3D, expected_floors := 7) -> bool:
	# Only the terrain of this garden. Don't hit thickets, characters or
	# scenery blockers, and don't alter their layers.
	var exclude: Array[RID] = []
	var floors := 0
	for obj: CollisionObject3D in game.find_children("*", "CollisionObject3D", true, false):
		var floor_body := false
		if obj is StaticBody3D and obj.get_parent() == world:
			for child in obj.get_children():
				if child is CollisionShape3D and not child.disabled and (
						child.shape is ConvexPolygonShape3D or child.shape is ConcavePolygonShape3D):
					floor_body = true
		if floor_body:
			floors += 1
		else:
			exclude.append(obj.get_rid())
	space = world.get_world_3d().direct_space_state
	ray.collision_mask = 1
	ray.exclude = exclude
	# The procedural terrain is a direct child. Nested stone meshes on
	# columns and gateways share the shader but are not walkable paving.
	for node in world.get_children():
		var piece := node as MeshInstance3D
		if not piece or not piece.mesh or not piece.is_visible_in_tree() or piece.layers == 0:
			continue
		for i in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(i) as ShaderMaterial
			if not mat or not mat.shader or mat.shader.resource_path != STONE:
				continue
			var arrays := piece.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = piece.global_transform * arrays[Mesh.ARRAY_VERTEX]
			var idx := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				idx = arrays[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				for t in range(0, points.size(), 3):
					_index(points[t], points[t+1], points[t+2])
			else:
				for t in range(0, idx.size(), 3):
					_index(points[idx[t]], points[idx[t+1]], points[idx[t+2]])
	print("terrain bodies=", floors, " projected stone triangles=", faces.size() / 3.0)
	return floors == expected_floors and not faces.is_empty()


func _index(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b-a).cross(c-a)
	# Two-sided shader. Ignore vertical walls, grass blades and degenerate faces.
	if absf(n.y) < 0.0000001 or absf(n.y) < 0.5 * n.length():
		return
	var i := faces.size()
	faces.append(a)
	faces.append(b)
	faces.append(c)
	var lo := a.min(b).min(c) / CELL
	var hi := a.max(b).max(c) / CELL
	for x in range(floori(lo.x), floori(hi.x) + 1):
		for z in range(floori(lo.z), floori(hi.z) + 1):
			var key := Vector2i(x, z)
			if not grid.has(key):
				grid[key] = []
			grid[key].append(i)


func _stone(p: Vector3) -> float:
	# Barycentric interpolation in world XZ. Restrict to the walking course,
	# avoiding unrelated deep foundations and overhead decorations.
	var best := -INF
	var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for i: int in grid.get(key, []):
		var a := faces[i]
		var b := faces[i+1] - a
		var c := faces[i+2] - a
		var d := p - a
		var det := b.x*c.z - b.z*c.x
		var u := (d.x*c.z - d.z*c.x) / det
		var v := (b.x*d.z - b.z*d.x) / det
		if u < -0.00001 or v < -0.00001 or u + v > 1.00001:
			continue
		var y := a.y + u*b.y + v*c.y
		if absf(y-p.y) < 0.30:
			best = maxf(best, y)
	return best


func _ground(p: Vector3) -> float:
	ray.from = Vector3(p.x, maxf(4.2,p.y+1.0), p.z)
	ray.to = Vector3(p.x, -0.5, p.z)
	var hit := space.intersect_ray(ray)
	return -INF if hit.is_empty() else hit.position.y


func _walk(a: Vector3, b: Vector3, side: Vector3) -> void:
	var steps := ceili(a.distance_to(b) / 0.06)
	for lane in range(-4, 5):
		for i in steps + 1:
			var p := a.lerp(b, float(i)/steps) + side*(lane/4.0)
			heights += 1
			var y := _ground(p)
			if absf(y - p.y) > 0.025:
				_fail("missing or displaced floor at %s, physics y=%s" % [p, y])
				continue
			var top := _stone(p)
			var delta := absf(top - y)
			# Allow shallow mortar grooves only when both banks are within
			# 3 cm and agree with the floor. Never smooth away raised stones.
			if delta > HEIGHT_LIMIT and top < y and top >= y - 0.09:
				for offset in [Vector3.RIGHT*0.03, Vector3.BACK*0.03]:
					var bank := maxf(absf(_stone(p+offset)-y), absf(_stone(p-offset)-y))
					if bank <= HEIGHT_LIMIT:
						seams += 1
						delta = bank
						break
			if delta > max_height:
				max_height = delta
				height_at = p
			if delta > HEIGHT_LIMIT + 0.00001:
				_fail("surface at %s, physics y=%.4f visual y=%.4f" % [p, y, top])


func _rim(a: Vector3, b: Vector3, outward: Vector3) -> void:
	var steps := ceili(a.distance_to(b) / 0.09)
	for i in steps + 1:
		var p := a.lerp(b, float(i)/steps)
		var physical := -INF
		var visual := -INF
		edges += 1
		# Enter from the void in 5 mm increments. Include the top bevel but
		# disregard the lower cornice and side walls below the walking course.
		for tick in range(44, -45, -1):
			var d := tick * 0.005
			var q := p + outward*d
			if physical == -INF and absf(_ground(q)-p.y) <= 0.08:
				physical = d
			if visual == -INF and absf(_stone(q)-p.y) <= 0.08:
				visual = d
			if physical != -INF and visual != -INF:
				break
		if absf(physical) > 0.045 or visual == -INF:
			_fail("missing rim or moved collider at %s, physics=%s stone=%s" % [p, physical, visual])
			continue
		var delta := absf(physical - visual)
		if delta > max_edge:
			max_edge = delta
			edge_at = p
		if delta > EDGE_LIMIT + 0.00001:
			_fail("rim at %s, physics=%.3f stone=%.3f" % [p, physical, visual])


func _landing(center: Vector3, normal: Vector3) -> void:
	var line := preload("res://scripts/return/shoreline.gd").joint(Vector2(center.x,center.z))
	var tangent := Vector3(-normal.z,0,normal.x)
	for i in range(1,line.size()):
		_rim(center+tangent*line[i-1].x+normal*line[i-1].y,
			center+tangent*line[i].x+normal*line[i].y,normal)


func _jump(takeoff: Vector3, landing: Vector3, side: Vector3, forward: Vector3, bridge := false) -> void:
	if bridge:
		_landing(takeoff,forward)
		_landing(landing,-forward)
	else:
		_rim(takeoff - side, takeoff + side, forward)
		_rim(landing - side, landing + side, -forward)
	_walk(landing + forward*(0.43 if bridge else 0.12), landing + forward*0.90, side)
	for lane in range(-4, 5):
		for i in range(1, 10):
			var p := takeoff.lerp(landing, i/10.0) + side*(lane/4.0)
			gaps += 1
			var low := _stone(Vector3(p.x, takeoff.y, p.z))
			var high := _stone(Vector3(p.x, landing.y, p.z))
			if _ground(p) != -INF or low >= takeoff.y-0.08 or high >= landing.y-0.08:
				_fail("unexpected support inside gap at %s" % p)


func _sun_gaps(origin: Vector3) -> void:
	# The five bridges, ferry and northern lily are all dormant at spawn.
	# Verify both banks and the void between them against the visible stone.
	var before := heights
	for lane in [Vector3(8,16,0), Vector3(8,15,-48), Vector3(6,18,-24)]:
		_jump(origin+Vector3(lane.x,0,lane.z), origin+Vector3(lane.y,0,lane.z),
				Vector3.BACK*1.14, Vector3.RIGHT, true)
	for lane in [Vector3(0,-8,-17), Vector3(0,-31,-40), Vector3(25,-9,-18), Vector3(25,-32,-39)]:
		_jump(origin+Vector3(lane.x,0,lane.y), origin+Vector3(lane.x,0,lane.z),
				Vector3.RIGHT*1.14, Vector3.FORWARD, lane.x == 0)
	for lane in [Vector3(0,7,-7), Vector3(25,8,-8), Vector3(25,-19,-31),
			Vector3(25,-40,-56), Vector3(0,-41,-55), Vector3(0,-18,-30)]:
		_walk(origin+Vector3(lane.x,0,lane.y), origin+Vector3(lane.x,0,lane.z), Vector3.RIGHT*1.16)
	_walk(origin+Vector3(19.6,0,-0.5),origin+Vector3(19.6,0,-5.2),Vector3.RIGHT*0.42)
	_walk(origin+Vector3(19.6,0,-5.2),origin+Vector3(23.61,0,-5.2),Vector3.BACK*0.36)
	# Both approaches to the moth must meet the same chipped edge. The
	# unbroken family path above is deliberately tested at the lower height.
	_walk(origin+Vector3(-1.16,0,-24),origin+Vector3(5.2,0,-24),Vector3.BACK*0.52)
	_walk(origin+Vector3(-2.01,1.42,-24),origin+Vector3(-4.42,1.42,-24),Vector3.BACK*0.53)
	_rim(origin+Vector3(-1.73,1.42,-24.42),origin+Vector3(-1.68,1.42,-23.56),Vector3.RIGHT)
	_rim(origin+Vector3(-2.83,1.42,-22.96),origin+Vector3(-3.76,1.42,-22.39),Vector3.BACK)
	print("Sun Gardens height samples=", heights-before, " cumulative failures=", failures)


# Probe the outside of each break in the stone. The old straight ruler
# across these edges would miss both a filled notch and a floating lip.
func _profile(points: Array, outward: Vector3, y := 0.0) -> void:
	for i in range(1,points.size()):
		var a: Vector2 = points[i-1]
		var b: Vector2 = points[i]
		_rim(Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),outward)


func _crossings() -> void:
	# Reference locations are independent of the drawing code. The first
	# crossing is flush with both islands, the next two end in open jumps.
	_walk(Vector3(1.40,0,4.30), Vector3(6.40,0,4.30), Vector3.BACK*0.98)
	_profile([Vector2(2.4,2.898),Vector2(2.7,2.82),Vector2(3.05,2.49),Vector2(3.47,2.43),
		Vector2(3.58,2.68),Vector2(3.9,2.51),Vector2(4.72,2.7),Vector2(5.18,3.04),Vector2(5.4,2.998)], Vector3.FORWARD)
	_profile([Vector2(2.4,5.673),Vector2(2.68,5.79),Vector2(3.21,5.63),Vector2(3.46,5.37),
		Vector2(3.69,5.32),Vector2(4.13,5.55),Vector2(4.74,5.64),Vector2(4.93,5.51),Vector2(5.4,5.678)],Vector3.BACK)
	print("south crossing cumulative failures=", failures)

	_walk(Vector3(10.60,0,0.40), Vector3(10.60,0,-3.23), Vector3.RIGHT*1.25)
	_profile([Vector2(8.748,-0.65),Vector2(8.67,-0.89),Vector2(8.85,-1.24),Vector2(9.17,-1.36),
		Vector2(9.09,-1.72),Vector2(8.78,-1.96),Vector2(8.63,-2.63),Vector2(8.88,-2.75),
		Vector2(8.8,-3.04),Vector2(8.96,-3.18)],Vector3.LEFT)
	_profile([Vector2(12.394,-0.65),Vector2(12.71,-1.2),Vector2(12.62,-1.86),Vector2(12.36,-2.13),
		Vector2(12.51,-2.29),Vector2(12.18,-2.62),Vector2(12.22,-3.16),Vector2(12.19,-3.18)],Vector3.RIGHT)
	_jump(Vector3(10.60,0,-3.35), Vector3(10.60,1.36,-4.70), Vector3.RIGHT*1.25, Vector3.FORWARD)
	print("north jump cumulative failures=", failures)

	# Approach on the diagonal island corner narrows before the last bridge.
	_walk(Vector3(7.10,1.36,-6.68), Vector3(6.15,1.36,-6.68), Vector3.BACK*0.65)
	_walk(Vector3(6.15,1.36,-6.68), Vector3(5.40,1.36,-6.68), Vector3.BACK*1.0)
	# Check both lips of the intentional wedge at the chamfered approach,
	# where the deck stops at x=6.38 and the island starts at x=12.17+z.
	_rim(Vector3(6.38,1.36,-5.45), Vector3(6.38,1.36,-5.34), Vector3.RIGHT)
	_rim(Vector3(6.72,1.36,-5.45), Vector3(6.83,1.36,-5.34), Vector3.LEFT)
	_profile([Vector2(5.45,-8.07),Vector2(5.5,-8.12),Vector2(5.68,-7.98),
		Vector2(6.03,-8.25),Vector2(6.05,-8.245)],Vector3.FORWARD,1.36)
	_profile([Vector2(5.45,-5.347),Vector2(5.57,-5.21),Vector2(5.79,-5.36),
		Vector2(6.03,-5.16),Vector2(6.05,-5.167)],Vector3.BACK,1.36)
	_jump(Vector3(5.28,1.36,-6.68), Vector3(4.00,2.90,-6.68), Vector3.BACK, Vector3.LEFT)
	print("west jump cumulative failures=", failures)
