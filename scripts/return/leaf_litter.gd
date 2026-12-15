extends RefCounted
## A small, reusable pool under each tree. The garden owns both the drawing
## and the clock. Only trees near the view need to simulate their litter.
const Contacts = preload("res://scripts/return/grass_contacts.gd")
const WIND := Vector3(0.91, 0, 0.41)
const AMBER := ["ad3b2e", "de5425", "f67b32", "f6aa45", "bf302a"]
const SAGE := ["307761", "55986b", "7caa63", "b6bc65", "408681"]

enum { REST, FALL, KICK, LOST }

class Bough:
	var root: Vector3
	var tips := PackedVector3Array()
	var leaves: Array[Leaf] = []
	var rng := RandomNumberGenerator.new()

class Leaf:
	var index: int
	var color: Color
	var pos: Vector3
	var state := REST
	var kicks := 0
	var velocity := Vector3.ZERO
	var yaw: float
	var spin: float
	var phase: float
	var width: float
	var rate: float
	var life: float
	var delay := 0.0
	var plane: float

class Bed:
	var rim: PackedVector2Array
	var height: float
	var center: Vector2

var items: Array[Leaf] = []
var trees: Array[Bough] = []
var _beds: Array[Bed] = []
var multimesh: MultiMesh


func bed(rim: PackedVector2Array, center: Vector2, height: float) -> void:
	var patch := Bed.new()
	patch.rim = rim
	patch.height = height
	patch.center = center
	_beds.append(patch)


func _ground(p: Vector3) -> Bed:
	for patch in _beds:
		if absf(p.y - patch.height) < 0.05 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), patch.rim):
			return patch
	return null


func tree(root: Vector3, tips: PackedVector3Array, warm: bool, size: float) -> void:
	var patch := _ground(root)
	if not patch:
		return
	var branch := Bough.new()
	trees.append(branch)
	branch.root = root
	branch.tips = tips
	var rng := branch.rng
	rng.seed = hash(root) ^ 9157
	var palette := AMBER if warm else SAGE
	var inward := (Vector3(patch.center.x, root.y, patch.center.y) - root).normalized()
	var pocket := root
	var count := clampi(roundi(size * 18), 14, 23)
	for i in count:
		var leaf := Leaf.new()
		leaf.index = items.size()
		leaf.plane = root.y + rng.randf_range(0.007, 0.012)
		leaf.width = rng.randf_range(0.15, 0.31)
		leaf.phase = rng.randf_range(0.0, TAU)
		leaf.yaw = rng.randf_range(0.0, TAU)
		leaf.rate = rng.randf_range(0.69, 1.16)
		leaf.life = (i + rng.randf_range(0.24, 0.98)) * 2.45
		# A few broken drifts in the lee of the tree, with strays between.
		if i % 4 == 0:
			pocket = root + inward.rotated(Vector3.UP, rng.randf_range(-1.35, 1.35)) * rng.randf_range(1.0, 2.74)
		for attempt in 14:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(0, TAU))
			leaf.pos = pocket + offset * rng.randf_range(0.09, 0.79)
			if attempt > 4:
				leaf.pos = root + offset * rng.randf_range(0.74, 2.9)
			if leaf.pos.distance_squared_to(root) > 0.49 and _ground(leaf.pos):
				break
		leaf.pos.y = leaf.plane
		if i == 0 or not _ground(leaf.pos):
			_drop(branch, leaf)
		items.append(leaf)
		branch.leaves.append(leaf)
	for leaf in branch.leaves:
		leaf.color = Color(palette[rng.randi_range(0, palette.size() - 1)])
	# Start at different stages of descent, even on adjacent trees.
	var first := branch.leaves[0]
	for step in rng.randi_range(0, 84):
		_float(first, WIND * 0.34, 1.0 / 60.0)


func finish(parent: Node3D) -> void:
	if items.is_empty():
		return
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _blade()
	multimesh.instance_count = items.size()
	for leaf in items:
		multimesh.set_instance_color(leaf.index, leaf.color)
		_pose(leaf)
	var batch := MultiMeshInstance3D.new()
	batch.name = "LeafFall"
	batch.multimesh = multimesh
	parent.add_child(batch)


func _drop(branch: Bough, leaf: Leaf) -> void:
	var rng := branch.rng
	leaf.state = FALL
	leaf.pos = branch.tips[rng.randi_range(0, branch.tips.size() - 1)]
	leaf.pos += Vector3(rng.randf_range(-0.3, 0.3), -0.07, rng.randf_range(0.06, 0.29))
	leaf.velocity = Vector3.ZERO
	leaf.spin = rng.randf_range(-2.2, 2.2)
	leaf.life = rng.randf_range(30, 50)


func tick(delta: float, clock: float, world: Transform3D, focus: Vector3, contacts: Contacts) -> void:
	for branch in trees:
		if absf(branch.root.x - focus.x) > 24 or absf(branch.root.z - focus.z) > 19:
			continue
		var root := world * branch.root
		# Match the travelling gust in garden_wind.gdshaderinc. The positive
		# component carries loose leaves even as the branches spring back.
		var phase := root.x * 0.56 + root.z * 0.31
		var gust := 0.78 + 0.28 * sin(clock * 0.71 - root.x * 0.21 + root.z * 0.46)
		var sway := sin(clock * 1.39 - phase) + 0.36 * sin(clock * 2.63 - phase * 1.8)
		var drift := WIND * ((0.44 + 0.68 * sway) * gust)
		for leaf in branch.leaves:
			if leaf.state == REST:
				leaf.life -= delta
				leaf.delay -= delta
				if leaf.life <= 0.0:
					_drop(branch, leaf)
				elif leaf.life > 1.45:
					if not contacts or leaf.delay > 0:
						continue
					var push := contacts.sweep(world * leaf.pos)
					if push.z < 0.145:
						continue
					_kick(leaf, push, branch.rng)
			else:
				_float(leaf, drift, delta)
			_pose(leaf)


func _kick(leaf: Leaf, push: Vector3, rng: RandomNumberGenerator) -> void:
	leaf.kicks += 1
	leaf.state = KICK
	var dir := Vector3(push.x, 0, push.y).rotated(Vector3.UP, rng.randf_range(-0.83, 0.83))
	# The leading edge of a footprint usually touches the leaf before its
	# centre. Give that first brush enough lift for a single readable arc.
	var impulse := minf(1.0, 1.28 * sqrt(push.z))
	leaf.velocity = dir * (1.0 + impulse * rng.randf_range(2.2, 4.7))
	leaf.velocity.y = 1.54 + impulse * rng.randf_range(1.35, 3.1)
	leaf.spin = rng.randf_range(4.0, 10.0) * signf(dir.x)
	leaf.life = maxf(leaf.life, 5.0)


func _float(leaf: Leaf, drift: Vector3, dt: float) -> void:
	leaf.phase += dt * 4.7 * leaf.rate
	var swing := sin(leaf.phase)
	var flutter := Vector3(-0.36, 0, 0.82) * swing
	if leaf.state == KICK:
		leaf.velocity.y -= 9.5 * dt
		var drag := exp(-2.1 * dt)
		leaf.velocity.x *= drag
		leaf.velocity.z *= drag
		leaf.pos += (leaf.velocity + drift * 0.46 + flutter * 0.33) * dt
	else:
		var sink := leaf.rate * (0.67 + 0.49 * swing * swing)
		leaf.pos += (drift + flutter - Vector3.UP * sink) * dt
	leaf.yaw += dt * (leaf.spin + 1.4 * swing)
	if leaf.state == LOST:
		if leaf.pos.y < leaf.plane - 2.8:
			leaf.state = REST
			leaf.life = 0.0
	elif leaf.pos.y <= leaf.plane and leaf.velocity.y <= 0.0:
		leaf.pos.y = leaf.plane
		if _ground(leaf.pos):
			leaf.state = REST
			leaf.delay = 0.32
		else:
			leaf.state = LOST


func _pose(leaf: Leaf) -> void:
	var scale_factor := leaf.width
	var tilt := 0.0
	if leaf.state == REST:
		scale_factor *= smoothstep(0.0, 1.45, leaf.life)
	else:
		var height := leaf.pos.y - leaf.plane
		var roll := 1.25 if leaf.state == KICK else 0.81
		tilt = (0.32 + roll * cos(leaf.phase)) * smoothstep(0.0, 0.17, absf(height))
		scale_factor *= smoothstep(-2.8, -0.65, height)
	var basis := Basis(Vector3.UP, leaf.yaw) * Basis(Vector3.RIGHT, tilt)
	multimesh.set_instance_transform(leaf.index, Transform3D(basis.scaled(Vector3.ONE * maxf(0.0001, scale_factor)), leaf.pos))


# Folded blade with pointed lobes, a raised midrib and a narrow curled stem.
func _blade() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array([
		Vector3(0, 0.13, -0.56), Vector3(0.13, 0.02, -0.14), Vector3(0.36, 0.08, -0.27),
		Vector3(0.26, 0.01, 0.04), Vector3(0.47, 0.05, 0.08), Vector3(0.22, 0.0, 0.25),
		Vector3(0.05, 0.03, 0.29), Vector3(-0.24, 0.02, 0.27), Vector3(-0.4, 0.06, 0.12),
		Vector3(-0.25, 0, 0.07), Vector3(-0.39, 0.09, -0.21), Vector3(-0.13, 0.02, -0.16)])
	for i in rim.size():
		mesh.set_color(Color(1.0, 0.89, 0.77) if i > 0 and i < 7 else Color(0.86, 0.72, 0.62))
		mesh.add_vertex(rim[i-1])
		mesh.set_color(Color.WHITE)
		mesh.add_vertex(rim[i])
		mesh.set_color(Color(0.89, 0.61, 0.49))
		mesh.add_vertex(Vector3(0, 0.094, 0.09))
	mesh.add_vertex(Vector3(-0.035, 0.052, 0.24))
	mesh.add_vertex(Vector3(0.042, 0.054, 0.22))
	mesh.add_vertex(Vector3(0.08, 0.11, 0.54))
	mesh.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh.set_material(mat)
	return mesh.commit()
