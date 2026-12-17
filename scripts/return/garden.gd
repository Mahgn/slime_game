extends Node3D

## All positions are local to the garden. Place the plants, then call finish().
## Each plant has its own seed, so editing one bed leaves its neighbours intact.

const GrassContacts = preload("res://scripts/return/grass_contacts.gd")
const BATCH_VERTICES := 12288

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var anchors := PackedVector2Array()
	var bends := PackedVector2Array()
	var anchor := Vector3.ZERO
	var mode := 0.0

	func full(next: Vector2) -> bool:
		# Bound spatial extent as well as upload cost. A distant terrace
		# must not keep a whole grove in the camera and shadow frusta.
		return points.size() >= BATCH_VERTICES or (not anchors.is_empty() \
			and anchors[0].distance_squared_to(next) > 14.0 * 14.0)

	func point(p: Vector3, n: Vector3, color: Color, flex: float = 0.0, axis_y: float = NAN) -> int:
		points.append(p)
		normals.append(n.normalized())
		colors.append(Color(color, flex))
		anchors.append(Vector2(anchor.x, anchor.z))
		# A stem ring and all petals at its tip follow the same point on the axis.
		bends.append(Vector2((p.y if is_nan(axis_y) else axis_y) - anchor.y, mode))
		return points.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		# Branches can be mirrored. Keep the winding consistent with their normals.
		var reverse := (points[b] - points[a]).cross(points[c] - points[a]).dot(normals[a] + normals[b] + normals[c]) > 0.0
		indices.append(a)
		indices.append(c if reverse else b)
		indices.append(b if reverse else c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c)
		tri(a, c, d)

	func build(parent: Node3D, label: String, material: Material, luminous: bool = false) -> void:
		if points.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = anchors
		arrays[Mesh.ARRAY_TEX_UV2] = bends
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		var instance := MeshInstance3D.new()
		instance.name = label
		instance.mesh = mesh
		instance.extra_cull_margin = 0.65
		if luminous:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)


var streaming := false
var _beds: Array[Batch] = []
var _blooms: Array[Batch] = []
var _plants := Batch.new()
var _light := Batch.new()
var _rng := RandomNumberGenerator.new()
var _sprays := RandomNumberGenerator.new()
var _tree_space := Transform3D.IDENTITY
var _shadow: Color
var _body: Color
var _sun: Color
var _edge: Color
var _breeze := ShaderMaterial.new()
var _glow := ShaderMaterial.new()
var _elapsed := 0.0
# Settled bridge sections have no trees or falling leaves. Keep their clock
# running without sampling distant tufts or touching the render server.
var distant_bridge := false
var leaves := preload("res://scripts/return/leaf_litter.gd").new()
var _focus := Vector3.ZERO
var _footprints: GrassContacts
var _roots := PackedVector3Array()
var _root_cells := {}
var _root_space: Transform3D
var _brushed := {}
var _pressure: Image
var _contact: ImageTexture


func _ready() -> void:
	# The same batch can live in the title scene, a moving bridge or an island.
	var parent := get_parent()
	while parent:
		if "footprints" in parent:
			_footprints = parent.footprints
			break
		parent = parent.get_parent()


func set_focus(point: Vector3) -> void:
	_focus = point
	var hero := to_global(point)
	_breeze.set_shader_parameter("hero", hero)
	_glow.set_shader_parameter("hero", hero)


func finish(pace: Callable = Callable()) -> void:
	if not _plants.points.is_empty():
		_beds.append(_plants)
	if not _light.points.is_empty():
		_blooms.append(_light)
	if _beds.is_empty() and _blooms.is_empty():
		set_process(false)
		return
	_plants = Batch.new()
	_light = Batch.new()
	_breeze.shader = preload("res://shaders/return/garden.gdshader")
	_glow.shader = preload("res://shaders/return/flower.gdshader")
	# One texel per clump, shared by stems and flowers. Static vertices never
	# have to be uploaded again when creatures brush past a bed.
	if not _roots.is_empty():
		_pressure = Image.create(_roots.size(), 1, false, Image.FORMAT_RGBAF)
		_contact = ImageTexture.create_from_image(_pressure)
		_breeze.set_shader_parameter("pressure_map", _contact)
		_glow.set_shader_parameter("pressure_map", _contact)
	await _upload(_beds, "Garden", _breeze, pace)
	await _upload(_blooms, "FlowerLight", _glow, pace, true)
	if pace.is_valid():
		await pace.call()
	leaves.finish(self)


func _upload(parts: Array[Batch], label: String, material: Material, pace: Callable, luminous := false) -> void:
	for i in parts.size():
		if pace.is_valid():
			await pace.call()
		parts[i].build(self, label if i == 0 else label + str(i + 1), material, luminous)
		parts[i] = null
	parts.clear()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _breeze.shader:
		return
	_elapsed += delta
	if distant_bridge:
		return
	_breeze.set_shader_parameter("wind_clock", _elapsed)
	_glow.set_shader_parameter("wind_clock", _elapsed)
	if _pressure and _footprints:
		_brush(delta)
	if not leaves.items.is_empty():
		leaves.tick(delta, _elapsed, global_transform, _focus, _footprints)


func _index_roots(world: Transform3D) -> void:
	_root_space = world
	_root_cells.clear()
	for i in _roots.size():
		var key := _footprints.root_cell(world * _roots[i])
		if not _root_cells.has(key):
			_root_cells[key] = []
		_root_cells[key].append(i)


func _brush(delta: float) -> void:
	var world := global_transform
	# Tiny tufts on moving bridge stones cost less to sample directly.
	var indexed := _roots.size() >= 32
	if indexed:
		if world != _root_space or _root_cells.is_empty():
			_index_roots(world)
		_footprints.collect(_root_cells, _brushed)
		if _brushed.is_empty():
			return
	var changed := false
	for i: int in (_brushed.keys() if indexed else range(_roots.size())):
		var touch := _footprints.sample(world * _roots[i])
		var target := touch.z
		var previous := _pressure.get_pixel(i, 0)
		if is_equal_approx(target, previous.b):
			if indexed and target == 0.0:
				_brushed.erase(i)
			continue
		# Keep the original direction through the centre of the clump. Reversing
		# it as a creature passes would whip the stalks through its body.
		var push := Vector2(previous.r, previous.g)
		if previous.b < 0.05 and target > previous.b:
			var across := Vector2(touch.x, touch.y)
			push = across.normalized() if across.length_squared() > 0.001 else Vector2.from_angle(i * 2.4)
		var rate := 23.0 if target > previous.b else 4.6
		var press := lerpf(previous.b, target, 1.0 - exp(-delta * rate))
		if absf(press - target) < 0.001:
			press = target
		if indexed and press == 0.0:
			_brushed.erase(i)
		_pressure.set_pixel(i, 0, Color(push.x, push.y, press))
		changed = true
	if changed:
		_contact.update(_pressure)


# Positive modes select a pressure texel. Zero follows a trunk and negative
# modes hang from a branch at the encoded height above the tree's roots.
func sway(anchor: Vector3, mode: float = 0.0) -> void:
	# Switch batches only between complete plants. Triangle indices are local,
	# pressure texels and the wind clock are shared across the entire garden.
	var at := Vector2(anchor.x, anchor.z)
	if streaming and _plants.full(at):
		_beds.append(_plants)
		_plants = Batch.new()
	if streaming and _light.full(at):
		_blooms.append(_light)
		_light = Batch.new()
	_plants.anchor = anchor
	_light.anchor = anchor
	_plants.mode = mode
	_light.mode = mode


func hanging(start: Vector3) -> void:
	sway(_tree_space.origin, -1.0 - (start.y - _tree_space.origin.y))


func tree(at: Vector3, size: float, warm: bool = true, pace: Callable = Callable(), yaw := 0.0) -> void:
	if size <= 0.0:
		return
	sway(at)
	_rng.seed = hash(at)
	_sprays.seed = hash(Vector3(at.z, at.x, at.y))
	var axes := Basis(Vector3.UP, yaw + _rng.randf_range(-0.38, 0.38))
	if _rng.randf() < 0.5:
		axes.x = -axes.x
	if warm and size > 1.0:
		size *= 1.12
	_tree_space = Transform3D(axes.scaled(Vector3.ONE * size), at)
	_shadow = Color("391931") if warm else Color("0d2832")
	_body = Color("822039").lerp(Color("9b3031"), _rng.randf()) if warm else Color("195057")
	_sun = Color("c74829") if warm else Color("40766a")
	_edge = Color("fbad4b") if warm else Color("81aa79")

	# Three habits of growth, independent of planting order. Leave windows of
	# sky around the fork even where several trees appear beside one another.
	var habit := posmod(roundi(at.x - at.z), 3)
	var swept := habit == 1
	var split := habit == 2
	var fork := Vector3(-0.29 if split else -0.42, 1.17, 0.03)
	var elbow := Vector3(0.51 if swept else 0.28, 2.26, -0.05)
	var leader := Vector3(0.74 if swept else 0.19, 2.87, -0.1)
	var crook := Vector3(0.48 if swept else -0.23, 3.45, -0.15)
	var top := Vector3(0.89 if swept else -0.65, 3.83 if split else 4.08, -0.28)
	top.x += _rng.randf_range(-0.17, 0.17)
	_bough([Vector3(0, -0.12, 0), Vector3(-0.09, 0.47, 0.09), fork,
		Vector3(0.04, 1.73, 0.13), elbow, leader, crook, top],
		[0.37, 0.29, 0.223, 0.18, 0.127, 0.088, 0.055, 0.015], 13)
	# Only the ground at the trunk's elevation can support a root. Account
	# for both the yaw and the mirrored, scaled basis of the tree.
	var bed := leaves._ground(at)
	var origin := Vector2(at.x, at.z)
	for i in 6:
		var d := _radial(i * TAU / 6.0 + _rng.randf_range(-0.28, 0.28))
		var bend := d.cross(Vector3.UP) * _rng.randf_range(-0.23, 0.23)
		var reach := _rng.randf_range(0.74, 1.12)
		if bed:
			var ray := _tree_space.basis * d
			var end := origin + Vector2(ray.x, ray.z) * (reach + 0.08)
			for j in bed.rim.size():
				var edge = Geometry2D.segment_intersects_segment(origin, end, bed.rim[j-1], bed.rim[j])
				if edge != null:
					reach = minf(reach, origin.distance_to(edge) / size - 0.08)
		_bough([Vector3(-0.12, 0.55, 0.08), d * 0.25 + Vector3.UP * 0.2,
			d * (0.53 * reach) + Vector3.UP * 0.046 + bend, d * (0.78 * reach) - bend * 0.3,
			d * reach - Vector3.UP * 0.04], [0.12, 0.125, 0.07, 0.036, 0.01], 5)
	# The second trunk spirals out of the root ball and rejoins the main fork.
	_bough([Vector3(-0.06,-0.05,0.28), Vector3(0.19,0.43,0.14),
		Vector3(0.09,0.83,-0.08), Vector3(-0.45,1.48,-0.13),
		Vector3(-0.74,2.1,0.08), Vector3(-0.91,2.4,-0.11)], [0.2,0.135,0.124,0.107,0.08,0.037])
	if pace.is_valid():
		await pace.call()

	var left := Vector3(-1.71, 2.69 if swept else 2.04, 0.28)
	var shoulder := Vector3(-1.07, left.y - 0.37, 0.19)
	var wrist := Vector3(-1.48, left.y - 0.13, 0.23)
	var left_high := Vector3(-1.5, 2.87 if split else 3.22, -0.44)
	var right := Vector3(1.56, 3.39 if split else 2.94, -0.15)
	var right_low := Vector3(1.53, 2.34 if split else 1.86, 0.4)
	var right_bend := Vector3(1.26, right.y - 0.28, -0.13)
	var front := Vector3(-0.33 if swept else 0.48, 2.96, 0.86)
	var back := Vector3(0.88 if split else 0.19, 4.08 if split else 3.53, -0.91)
	_bough([fork, Vector3(-0.65, 1.61, 0.13), shoulder, wrist, left],
		[0.16, 0.127, 0.093, 0.06, 0.018])
	_bough([shoulder, Vector3(-0.91, 2.4, -0.11), left_high], [0.087, 0.063, 0.016])
	_bough([elbow, Vector3(0.99, 2.41, -0.02), right_bend, right],
		[0.12, 0.089, 0.057, 0.015])
	_bough([leader, Vector3(back.x * 0.7, 3.22, -0.47), back], [0.089, 0.06, 0.01])
	if not swept:
		var knee := Vector3(1.24, right_low.y - 0.23, 0.42)
		_bough([Vector3(0.03, 1.69, 0.1), Vector3(0.55, 1.56, 0.37),
			Vector3(0.92, 1.79, 0.39), knee, right_low], [0.105, 0.068, 0.049, 0.032, 0.012])
		_twigs(knee, 1.0)
		await _crown(right_low, 0.6, 0.36, 0.18, pace)
	if not split:
		_bough([elbow, Vector3(0.15, 2.58, 0.68), front], [0.086, 0.05, 0.01])
		await _crown(front, 0.73 if swept else 0.57, 0.46, 0.25, pace)
	_twigs(wrist, -1.0)
	_twigs(right_bend, 1.0)
	_twigs(crook, -1.0 if swept else 1.0)
	await _crown(left, 0.53 if swept else 0.75, 0.47, 0.26, pace)
	await _crown(left_high, 0.93, 0.6, 0.37, pace)
	await _crown(right, 0.76 if split else 0.87, 0.65, 0.35, pace)
	await _crown(back, 0.97, 0.68, 0.35, pace)
	await _crown(top, 1.02, 0.74, 0.41, pace)
	leaves.tree(at, PackedVector3Array([_tree_space * left, _tree_space * left_high,
		_tree_space * right, _tree_space * back, _tree_space * top]), warm, size)
	for root in [left, right, left_high, top]:
		if pace.is_valid():
			await pace.call()
		var anchor: Vector3 = root
		var span := _rng.randf_range(0.68, 1.54)
		var start := anchor + Vector3(_rng.randf_range(-0.25, 0.25), 0.05, 0.16)
		for i in _rng.randi_range(1, 3):
			hanging(_tree_space * start)
			_trail(_tree_space * start, span * size, true)
			start.x += 0.085
			span *= _rng.randf_range(0.44, 0.78)
	sway(at)


func _twigs(base: Vector3, side: float) -> void:
	var elbow := base + Vector3(0.37 * side, _rng.randf_range(-0.14, 0.07), 0.11)
	var tip := elbow + Vector3(_rng.randf_range(0.21, 0.42) * side, _rng.randf_range(-0.28, 0.21), 0.06)
	_bough([base, elbow, tip, tip + Vector3(0.16 * side,0.08,0.04)], [0.052,0.032,0.015,0.004], 5)
	_bough([elbow, elbow + Vector3(0.19 * side,0.18,-0.06), elbow + Vector3(0.3 * side,0.37,-0.1)], [0.028,0.018,0.006], 4)
	_bough([tip, tip + Vector3(0.04 * side,-0.1,0.07), tip + Vector3(0.23 * side,-0.17,0.1)], [0.016,0.011,0.003], 4)
	if _rng.randf() < 0.74:
		_fan(tip, _rng.randf_range(0.18, 0.33), 0.22, 0.12)


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


func _bough(knots: Array[Vector3], radii: Array[float], sides: int = 6) -> void:
	var points: Array[Vector3] = []
	var widths: Array[float] = []
	for i in knots.size() - 1:
		points.append(_tree_space * knots[i])
		widths.append(radii[i])
		points.append(_tree_space * knots[i].cubic_interpolate(knots[i + 1],
			knots[maxi(i - 1, 0)], knots[mini(i + 2, knots.size() - 1)], 0.5))
		widths.append((radii[i] + radii[i + 1]) * 0.5)
	points.append(_tree_space * knots[-1])
	widths.append(radii[-1])
	_tube(points, widths, _tree_space.basis.y.length(), sides, Color("181929"), Color("794e3a"))


func _tube(path: Array[Vector3], widths: Array[float], scale_factor: float, sides: int, dark: Color, light: Color) -> void:
	var u := Vector3.RIGHT
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(axis.dot(u)) > 0.97:
			u = Vector3.BACK
		var v := axis.cross(u).normalized()
		u = v.cross(axis).normalized()
		for j in sides:
			var a := TAU * j / sides
			var normal := u * cos(a) + v * sin(a)
			var tint := dark.lerp(light, clampf(0.47 + normal.y * 0.42 - normal.x * 0.23 + 0.09 * sin(j * 3.4), 0.0, 1.0))
			var radius := widths[i] * scale_factor
			if sides >= 6:
				# Gentle fluting follows the bark, strongest at the old roots.
				var flute := sin(3.0 * a + i * 0.27) * 0.7 + cos(5.0 * a) * 0.3
				radius *= 1.0 + flute * 0.12
				tint = tint.lerp(light if flute > 0.0 else dark, absf(flute) * 0.32)
			var p := _plants.point(path[i] + normal * radius, normal, tint, 0.0, path[i].y)
			if i:
				var q := p + 1 if j < sides - 1 else p + 1 - sides
				if j > 0:
					_plants.quad(p - sides - 1, p - sides, p, p - 1)
				if j == sides - 1:
					_plants.quad(p - sides, q - sides, q, p)


func _crown(center: Vector3, rx: float, rz: float, height: float, pace: Callable) -> void:
	# Two or three overlapping masses share a branch, with a bright shoulder
	# and a smaller, trailing edge. Their seams break up the big flat tops.
	if pace.is_valid():
		await pace.call()
	var angle := _rng.randf_range(-0.75, 0.75)
	var shoulder := _radial(angle) * rx
	if _rng.randf() < 0.5:
		shoulder = -shoulder
	_fan(center, rx * 0.86, rz * 0.94, height)
	if pace.is_valid():
		await pace.call()
	_fan(center + shoulder * 0.42 + Vector3.UP * height * 0.6,
		rx * 0.52, rz * 0.71, height * 0.67)
	if rx > 0.65:
		var low := center - shoulder * 0.67 + Vector3(0, -height * 0.23, rz * 0.31)
		_fan(low, rx * 0.45, rz * 0.58, height * 0.6)


func _fan(center: Vector3, rx: float, rz: float, height: float) -> void:
	var phase := _rng.randf_range(0, TAU)
	var slope := _rng.randf_range(-0.32, 0.32) * rx
	var shade := _body.lerp(_sun, clampf((center.y - 2.45) * 0.13, 0, 0.24))
	var peak := center + _radial(phase) * rx * 0.21 + Vector3.UP * height
	var top := _plants.point(_tree_space * peak, Vector3.UP, shade.lerp(_sun, 0.8))
	var bottom := _plants.point(_tree_space * (center - Vector3.UP * height * 0.67), Vector3.DOWN, _shadow)
	var spokes := 22 if rx > 0.48 else 12
	for i in spokes:
		var angle := TAU * (i + _rng.randf_range(-0.17, 0.17)) / spokes
		var d := _radial(angle)
		var fold := sin(3.0 * angle + phase)
		var ripple := fold * 0.18 + sin(5.0 * angle + phase * 2.0) * 0.11
		var bank := d.x * slope + 0.15 * rx * sin(angle * 2.0 + phase)
		var extent := Vector3(d.x * rx, 0, d.z * rz) * (1.0 + ripple)
		var rim := center + extent + Vector3.UP * (bank - ripple * 0.39 * rx)
		var ridge := peak.lerp(rim, 0.58 + 0.12 * fold) + Vector3.UP * height * (0.25 + 0.18 * fold)
		var normal := _tree_space.basis * d
		var light := clampf(0.39 - normal.normalized().x * 0.25 + 1.15 * ripple, 0.04, 0.91)
		var tint := shade.lerp(_sun, light)
		var a := _plants.point(_tree_space * ridge, normal * 0.62 + _tree_space.basis.y, tint)
		_plants.point(_tree_space * rim, normal + _tree_space.basis.y * 0.4,
			shade.lerp(_shadow, 0.31 - 0.26 * light))
		_plants.point(_tree_space * (rim - extent * 0.22 - Vector3.UP * height * 0.44),
			normal - _tree_space.basis.y, _shadow.lerp(shade, 0.19))
		if i > 0:
			_stitch_fan(top, bottom, a - 3, a)
		if i == spokes - 1:
			_stitch_fan(top, bottom, a, bottom + 1)

	# Attach each brush of leaves directly to the finished shell. Clusters of
	# highlights follow the large folds, leaving quiet areas in between.
	for i in spokes:
		var ridge := _plants.points[bottom + 1 + i * 3]
		var rim := _plants.points[bottom + 2 + i * 3]
		var d := (rim - _tree_space * center).normalized()
		if d.z > -0.36 and _sprays.randf() < 0.72:
			_overhang(ridge, rim, d, shade, minf(rx + 0.16, 0.86) * _tree_space.basis.y.length())
		if _rng.randf() < 0.39:
			continue
		var level := _rng.randf_range(-0.68, 0.93)
		var start := ridge.lerp(rim, maxf(0.0, level))
		if level < 0:
			start = ridge.lerp(_plants.points[top], -level)
		var length := _rng.randf_range(0.18, 0.34) * minf(rx + 0.1, 0.85) * _tree_space.basis.y.length()
		var facing := Vector3(d.x, 0, d.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.92, 0.92))
		var lit := clampf(0.47 - 0.28 * d.x - 0.31 * level, 0.06, 0.94)
		var color := shade.lerp(_sun, lit)
		if _rng.randf() < lit * 0.33:
			color = color.lerp(_edge, _rng.randf_range(0.45, 0.92))
		for j in _rng.randi_range(1, 3):
			var tangent := facing.cross(Vector3.UP)
			var curl := tangent * length * _rng.randf_range(-0.32, 0.32)
			var lift := _rng.randf_range(-0.2, 0.29) - level * 0.58
			var mid := start + (facing * 0.48 + Vector3.UP * (lift * 0.62 + 0.24)) * length
			var tip := start + (facing + Vector3.UP * lift) * length + curl
			_leaf(start, mid, tip, tangent * length * _rng.randf_range(0.18, 0.31), shade, color, true)
			facing = facing.rotated(Vector3.UP, _rng.randf_range(0.39, 0.84))
			length *= _rng.randf_range(0.62, 0.89)
			color = color.lerp(shade, 0.37)


func _overhang(ridge: Vector3, rim: Vector3, out: Vector3, shade: Color, size: float) -> void:
	# Strokes start on the visible cheek of the crown and curl over its lip.
	# Separate randomness keeps the boughs and silhouette stable when tuning them.
	var axis := Vector3(out.x, 0, out.z).normalized()
	var sideways := axis.cross(Vector3.UP)
	var light := _sprays.randf_range(0.18, 0.75) - axis.x * 0.19
	var color := shade.lerp(_sun, light)
	if _sprays.randf() < 0.13 + 0.12 * light:
		color = color.lerp(_edge, _sprays.randf_range(0.52, 0.96))
	var base := shade.lerp(_shadow, 0.18)
	var height := _sprays.randf_range(0.05, 0.56)
	var length := _sprays.randf_range(0.23, 0.37) * size
	var tilt := _sprays.randf_range(-0.75, 0.18)
	for i in _sprays.randi_range(2, 3):
		var start := rim.lerp(ridge, height)
		var facing := (axis + sideways * tilt).normalized()
		var arc := facing * _sprays.randf_range(0.65, 0.98) - Vector3.UP * _sprays.randf_range(0.49, 0.89)
		var tip := start + arc * length
		var bend := start + (arc * 0.43 + facing * 0.19 + Vector3.UP * 0.19) * length
		var side := arc.cross(Vector3(0.0, 0.62, 0.79)).normalized() * length * _sprays.randf_range(0.2, 0.32)
		_leaf(start, bend, tip, side, base, color, true)
		tilt += _sprays.randf_range(0.4, 0.83)
		height *= _sprays.randf_range(0.31, 0.86)
		length *= _sprays.randf_range(0.73, 0.97)
		color = color.lerp(base, _sprays.randf_range(0.22, 0.62))


func _stitch_fan(top: int, bottom: int, a: int, b: int) -> void:
	_plants.tri(top, a, b)
	_plants.quad(a, b, b + 1, a + 1)
	_plants.quad(a + 1, b + 1, b + 2, a + 2)
	_plants.tri(bottom, b + 2, a + 2)


func _leaf(start: Vector3, bend: Vector3, tip: Vector3, side: Vector3, base: Color, color: Color, pointed: bool = false) -> void:
	var normal := side.cross(tip - start).normalized()
	if normal.dot(Vector3(0, 0.62, 0.79)) < 0:
		normal = -normal
	var ridge := normal * side.length() * 0.32
	var n := _plants.point(start, normal, base)
	var flex := minf(1.0, start.distance_to(tip) * 2.6)
	_plants.point(bend - side, normal - side.normalized() * 0.28, base.lerp(color, 0.55), flex * 0.46)
	_plants.point(bend + ridge, normal, base.lerp(color, 0.88), flex * 0.46)
	_plants.point(bend + side, normal + side.normalized() * 0.28, base.lerp(color, 0.63), flex * 0.46)
	_plants.quad(n, n + 1, n + 2, n + 3)
	var end := _plants.point(tip, normal, color, flex)
	if not pointed and side.length() > 0.047:
		var shoulder := bend.lerp(tip, 0.51) + (bend - start.lerp(tip, 0.5)) * 0.24 + ridge * 0.5
		var a := _plants.point(shoulder - side * 0.71, normal, color, flex * 0.76)
		var b := _plants.point(shoulder + side * 0.54, normal, color, flex * 0.76)
		_plants.quad(n + 2, n + 1, a, end)
		_plants.quad(n + 2, n + 3, b, end)
	else:
		_plants.quad(end, n + 3, n + 2, n + 1)


# A tapered ribbon. Its paired edges follow a common arc, so even the
# smallest leaflets keep a smooth light transition across the bend.
func _blade(start: Vector3, elbow: Vector3, tip: Vector3, side: Vector3, base: Color, color: Color, small := false) -> void:
	const BLADE_WIDTHS := [0.83, 1.0, 0.54]
	const FERN_WIDTHS := [0.72, 0.61]
	var axis := side.normalized()
	var shoulder := elbow - start
	var fall := tip - elbow
	var normal := axis.cross(tip - start).normalized()
	if normal.dot(Vector3(0, 0.62, 0.79)) < 0:
		axis = -axis
		normal = -normal
	var root := _plants.point(start, normal, base)
	var flex := minf(1.0, start.distance_to(tip) * 2.6)
	var widths := FERN_WIDTHS if small else BLADE_WIDTHS
	var spans := widths.size() + 1
	for i in range(1, spans):
		var t := float(i) / spans
		var p := start.lerp(elbow, t).lerp(elbow.lerp(tip, t), t)
		var n := axis.cross(shoulder.lerp(fall, t)).normalized()
		var width := side * float(widths[i - 1])
		var tint := base.lerp(color, t * (1.55 - 0.55 * t))
		var a := _plants.point(p - width, n - axis * 0.34, tint, flex * t)
		_plants.point(p + width, n + axis * 0.34, tint.lerp(color, 0.24), flex * t)
		if i == 1:
			_plants.tri(root, a, a + 1)
		else:
			_plants.quad(a - 2, a, a + 1, a - 1)
	var end := _plants.point(tip, axis.cross(fall), color, flex)
	_plants.tri(end - 2, end, end - 1)


func _bloom(center: Vector3, radius: float, color: Color) -> void:
	var phase := _rng.randf_range(0, TAU)
	var facing := Vector3(0.31 * sin(phase), 0.78 + 0.26 * cos(phase), 0.65).normalized()
	var axis := Vector3.UP.cross(facing).normalized()
	# The stem ends inside the cup, below the glowing pollen. Both the
	# underside and the corolla stay attached to the very last stem ring.
	var core := _light.point(center + facing * radius * 0.46, facing, Color("fff9ac"), 0, center.y)
	var base := _light.point(center - facing * radius * 0.19, -facing, color, 0, center.y)
	for i in 5:
		var d := axis.rotated(facing, phase + TAU * i / 5.0)
		var p := center + (d.rotated(facing, -PI / 5.0) * 0.35 + facing * 0.17) * radius
		_light.point(p, facing, color.lerp(Color("ffd779"), 0.63), 0, center.y)
	for i in 5:
		var d := axis.rotated(facing, phase + TAU * i / 5.0)
		var side := facing.cross(d)
		var reach := radius * (1.0 + 0.12 * sin(phase + i * 2.4))
		var mid := center + (d * 0.68 + facing * 0.32) * reach
		var a := _light.point(mid - side * radius * 0.21, facing, color, 0, center.y)
		_light.point(center + (d + facing * 0.57) * reach, facing, color.lerp(Color("fffce0"), 0.66), 0, center.y)
		_light.point(mid + side * radius * 0.23, facing, color.lerp(Color.WHITE, 0.22), 0, center.y)
		var left := base + 1 + i
		var right := base + 1 + (i + 1) % 5
		_light.tri(base, left, right)
		_light.tri(core, left, right)
		_light.quad(left, a, a + 2, right)
		_light.tri(a, a + 1, a + 2)


func patch(at: Vector3, size: float, flowers: bool = false, petal := Color.TRANSPARENT) -> void:
	if size <= 0.0:
		return
	_roots.append(at)
	sway(at, _roots.size())
	_rng.seed = hash(at)
	var phase := _rng.randf_range(0, TAU)
	var deep := Color("173a41")
	var mid := Color("21555a").lerp(Color("477f67"), _rng.randf())
	var high := Color("4c9d8b").lerp(Color("91ac63"), _rng.randf())
	if petal.a > 0.0:
		deep = Color("235254")
		mid = mid.lerp(Color("67a673"),0.36)
		high = high.lerp(Color("adc977"),0.34)
	# Blades grow in loose, leaning groups rather than radiating up a cone.
	var lean := _radial(phase) * _rng.randf_range(0.05, 0.16)
	var tall := _rng.randf_range(0.33, 0.51)
	for clump in 3:
		var angle := phase + clump * 2.1 + _rng.randf_range(-0.45, 0.45)
		var offset := _radial(angle) * _rng.randf_range(0.04, 0.13)
		var lift := tall * (1.0 - clump * 0.22)
		var count := _rng.randi_range(3, 5)
		for i in count:
			var d := _radial(angle + _rng.randf_range(-1.22, 1.22))
			var reach := _rng.randf_range(0.13, 0.35) + clump * 0.06
			var side := d.cross(Vector3.UP) * size * _rng.randf_range(0.024, 0.06)
			var root := at + (offset * 0.58 + d * 0.024 - Vector3.UP * 0.038) * size
			var bend := at + (offset + d * reach * 0.19 + lean * 0.26 + Vector3.UP * lift * 1.20) * size
			var drop := _rng.randf_range(-0.09, 0.078) + 0.052 * clump
			var tip := at + (offset + d * reach + lean + Vector3.UP * (lift - drop)) * size
			var tone := mid.lerp(high, _rng.randf_range(0.46, 0.96) - clump * 0.21)
			_blade(root, bend, tip, side, deep, tone)
	for i in _rng.randi_range(0, 2):
		var angle := phase + i * _rng.randf_range(1.71, 3.04)
		_fern(at, size * _rng.randf_range(0.72, 1.08), _radial(angle), mid, high)
	if flowers:
		var color := petal
		if not color.a:
			color = Color("79d6c3") if _rng.randf() < 0.58 else Color("e4a866")
		for i in _rng.randi_range(1, 3):
			var d := _radial(phase + i * 2.4)
			var end := at + (d * 0.23 + Vector3.UP * _rng.randf_range(0.32, 0.54)) * size
			var knee := at.lerp(end, 0.50) + (Vector3.UP * 0.038 - d * 0.058) * size
			_tube([at, knee, end], [0.014, 0.010, 0.005], size, 3, mid, high)
			_bloom(end, size * _rng.randf_range(0.039, 0.069) * (1.35 if petal.a > 0.0 else 1.0), color)


func _fern(at: Vector3, size: float, d: Vector3, mid: Color, high: Color) -> void:
	var side := d.cross(Vector3.UP)
	var curve := _rng.randf_range(-0.16, 0.16)
	var arc := _rng.randf_range(1.86, 2.86)
	var spine: Array[Vector3] = [at]
	var widths: Array[float] = [0.018]
	for i in 6:
		var t := 0.25 + i * 0.15
		var p := at + (d * 0.51 * t + Vector3.UP * 0.45 * sin(arc * t) + side * curve * t * t) * size
		spine.append(p)
		widths.append(0.015 - 0.011 * t)
		for s in [-1.0, 1.0]:
			var delta := (side * float(s) + d * (0.3 + 0.56 * t) + Vector3.UP * (0.44 - t * 0.53))
			delta *= size * (0.21 - 0.15 * t) * _rng.randf_range(0.78, 1.16)
			_blade(p, p + delta * 0.53 + Vector3.UP * 0.049 * size, p + delta,
				d * (0.042 - 0.02 * t) * size, mid, high, true)
	_tube(spine, widths, size, 3, mid, high)


func vine(at: Vector3, length: float) -> void:
	if length <= 0.0:
		return
	sway(at, -1.0)
	_rng.seed = hash(at)
	_trail(at, length, false)
	if _rng.randf() < 0.44:
		_trail(at + Vector3(0.09,0,0.02), length * _rng.randf_range(0.4,0.84), true)


func _trail(at: Vector3, length: float, narrow: bool) -> void:
	var phase := _rng.randf_range(0.0, TAU)
	var count := maxi(3, ceili(length / 0.132))
	var scale_factor := minf(1.0, length * 1.7) * (0.68 if narrow else 1.0)
	var drift := _rng.randf_range(-0.27, 0.27) * minf(length, 1.0)
	var arc := _rng.randf_range(0.05, 0.22) * minf(length, 1.0)
	var turns := _rng.randf_range(2.2, 5.2)
	var path: Array[Vector3] = [at]
	var widths: Array[float] = [0.024]
	for i in range(1, count + 1):
		var t := float(i) / count
		var turn := phase + turns * t
		var p := at + Vector3(arc * (sin(turn) - sin(phase)) + drift * t, -length * t,
			0.07 * (cos(turn) - cos(phase)) + 0.1 * sin(PI * t))
		path.append(p)
		widths.append(0.024 - 0.016 * t)
		if _rng.randf() < 0.14 + 0.13 * cos(2.0 * turn):
			continue
		var size := (1.2 - 0.56 * t) * scale_factor * _rng.randf_range(0.72, 1.15)
		var side := Vector3.RIGHT if i % 2 else Vector3.LEFT
		side = side.rotated(Vector3.UP, 0.67 * sin(turn))
		var leaf_tip := p + (side * _rng.randf_range(0.06, 0.21) + Vector3(0, -0.26, 0.075)) * size
		var bend := p + (side * 0.107 + Vector3(0, -0.085, 0.065)) * size
		var tint := Color("76a975").lerp(Color("317a65"), 0.17 + t * 0.68 + 0.12 * sin(turn))
		_leaf(p, bend, leaf_tip, (side * 0.84 + Vector3.UP * 0.49) * 0.076 * size, Color("173840"), tint)
		if _rng.randf() < 0.072:
			_bloom(p + Vector3.BACK * 0.04, 0.044 * size, Color("7ddaba"))
	_tube(path, widths, scale_factor, 4, Color("122d32"), Color("35705a"))
