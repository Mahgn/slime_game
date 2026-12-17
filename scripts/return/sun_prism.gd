extends Node3D
## The encounter drives the clock so a paused beam and its optics stay in sync.
const UP := Vector3.UP
const CENTER := Vector3(0, 1.07, 0)
# Attachment radii at local y = 0, shared with the beam geometry.
const SUN_RADIUS := 0.235
const SOCKET_RADIUS := 0.625
const BUD_RADIUS := 0.115
const INK := Color("1d3043")
const PATINA := Color("215563")
const JADE := Color("31968b")
const BRONZE := Color("884828")
const BRASS := Color("d99047")
const GOLD := Color("ffdf76")
const PEARL := Color("fffbd3")
const ICE := Color("8afdea")

const TideMeshes := preload("res://scripts/return/tide_meshes.gd")

var _kind: String
var _crown := Node3D.new()
var _rewind: Node3D
var _glass := StandardMaterial3D.new()
var _light := ShaderMaterial.new()
var _clock := 0.0
var _power := 0.0
var _direction := -1
var _from := 0.0
var _to := 0.0
var _turn := 1.0
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func build(kind: String, split := false) -> void:
	_kind = kind
	add_child(_crown)
	_crown.position = CENTER
	match kind:
		"source":
			_stem()
			_flush(self)
			_sun()
			if split:
				_return_arc()
		"mirror":
			_stem()
			_compass(split)
		"target":
			_lotus()
	_light.shader = preload("res://shaders/return/halo.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (2.65 if kind == "source" else 1.95)
	quad.material = _light
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.position = CENTER + Vector3(0, 0.28, 0.36)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)


func _stem() -> void:
	# Rolled bronze edges around a glazed, waisted stem on a stone foot.
	_turn_profile([
		[0.44, -1.09, INK], [0.50, -1.035, Color("344361")],
		[0.505, -0.99, Color("526689")], [0.485, -0.95, Color("8797ac")],
		[0.44, -0.915, Color("a4b8bf")], [0.385, -0.91, Color("536581")],
		[0.36, -0.90, INK], [0.37, -0.875, BRONZE], [0.36, -0.835, BRASS],
		[0.335, -0.822, GOLD], [0.312, -0.82, PATINA],
		[0.275, -0.765, Color("387d86")], [0.22, -0.66, Color("36818b")],
		[0.203, -0.58, PATINA], [0.207, -0.52, INK],
		[0.225, -0.48, BRONZE], [0.263, -0.44, BRASS], [0.267, -0.415, GOLD],
		[0.25, -0.39, BRONZE], [0.252, -0.36, INK],
		[0.31, -0.315, PATINA], [0.368, -0.275, JADE], [0.39, -0.24, PATINA],
		[0.33, -0.21, INK], [0.12, -0.17, BRASS], [0.0, -0.06, GOLD]], 0.008)


func pose(dt: float, direction: int, powered: bool, locked: bool, can_reset := false) -> void:
	_clock += dt
	var lit := powered or locked or _kind == "source"
	if _direction == -1:
		_power = float(lit)
		_from = direction * PI * 0.5
		_to = _from
		_direction = direction
	_power = move_toward(_power, float(lit), dt * 2.35)
	var bloom := smoothstep(0.0, 1.0, _power)
	var pulse := sin(_clock * 3.4)
	var hue := ICE if locked else GOLD
	var intensity := 0.0
	match _kind:
		"source":
			_crown.basis = Basis(Vector3.RIGHT, 0.9) * Basis(UP, -_clock * 0.24)
			intensity = 0.41 + pulse * 0.08
			if _rewind:
				_rewind.visible = can_reset
		"mirror":
			# Keep the requested angle unwrapped, even through west -> north.
			if direction != _direction:
				_from = lerpf(_from, _to, smoothstep(0.0, 1.0, _turn))
				_to += posmod(direction - _direction, 4) * PI * 0.5
				_turn = 0.0
				_direction = direction
			_turn = minf(1.0, _turn + dt * 4.65)
			_crown.rotation.y = -lerpf(_from, _to, smoothstep(0.0, 1.0, _turn))
			_glass.albedo_color = Color("cdc3bd").lerp(ICE if locked else Color.WHITE, bloom)
			intensity = bloom * (0.075 + 0.025 * pulse) + 0.2 * sin(PI * _turn)
		"target":
			var spread := 0.53 + 0.47 * bloom
			_crown.scale = Vector3(spread, 1.0 - 0.64 * bloom, spread)
			_crown.rotation.y = 0.3 * bloom + sin(_clock * 1.7) * 0.036
			_glass.albedo_color = Color("72a6e0").lerp(Color.WHITE, bloom)
			hue = ICE
			intensity = 0.09 + bloom * (0.35 + 0.085 * pulse)
	_light.set_shader_parameter("hue", Color(hue, intensity))


func _sun() -> void:
	for i in 16:
		var reach := 0.72 if i % 2 == 0 else 0.53
		_petal(TAU * i / 16, -0.10, reach + 0.025 * sin(i * 3.7), 0.15,
				0.107, -0.075, INK, BRASS, GOLD)
	_turn_profile([
		[0.0, -0.24, INK], [0.37, -0.10, BRONZE], [0.405, 0.0, GOLD],
		[0.37, 0.045, BRASS], [0.35, 0.05, INK], [0.30, 0.03, PATINA],
		[0.285, 0.105, GOLD], [0.25, 0.11, BRONZE],
		[SUN_RADIUS, 0.13, Color("fd891c")], [0.19, 0.19, GOLD],
		[0.085, 0.23, PEARL], [0.0, 0.26, PEARL]], 0.012, 32)
	_flush(_crown)


func _return_arc() -> void:
	# Reveal a reverse turn in brass around the sun when a reset is possible.
	_rewind = Node3D.new()
	add_child(_rewind)
	_rewind.position.y = 0.026
	for row in 39:
		var t := row/38.0
		var axis := Vector3.BACK.rotated(UP,lerpf(-2.16,1.97,t))
		var width := lerpf(0.0,0.094,smoothstep(0.0,0.47,t))
		if row>=33:
			width = 0.238*(38-row)/5.0
		for col in 5:
			var radius := 0.84+width*(col-2)*0.5
			_point(axis*radius, [INK,BRASS,PEARL,GOLD,BRONZE][col],row,col,5)
	_flush(_rewind)


func _compass(split: bool) -> void:
	# Four fixed bronze sockets around a dark, recessed enamel dial.
	_turn_profile([
		[0.21, -0.30, INK], [0.48, -0.22, PATINA], [0.58, -0.13, JADE],
		[0.64, -0.09, INK], [0.65, -0.06, BRASS], [0.65, 0.015, BRONZE],
		[0.625, 0.055, GOLD], [0.575, 0.06, BRASS], [0.55, 0.025, INK],
		[0.50, 0.026, PATINA], [0.465, 0.028, Color("46797d")],
		[0.45, 0.027, INK], [0.0, 0.028, INK]], 0.012)
	for i in 4:
		var axis := Vector3.FORWARD.rotated(UP, i * PI * 0.5)
		var side := axis.cross(UP)
		for row in 3:
			var radius: float = [0.53, SOCKET_RADIUS + 0.04, 0.745][row]
			var height: float = [0.065, 0.095, -0.035][row]
			var width: float = [0.0, 0.105, 0.0][row]
			for col in 3:
				var p := axis * radius + side * width * (col - 1)
				p.y = height if col == 1 else height - width * 0.78
				_point(p, [GOLD, PEARL, BRASS][col], row, col, 3)
	_flush(self)
	# The gold tips reach past the rim so the output direction remains
	# legible even in shadow. Only the splitter has a second point.
	_needle(-0.95, -0.092, 0.345, PEARL, BRASS, GOLD)
	if split:
		_needle(0.95, 0.092, 0.345, PEARL, BRASS, GOLD)
	_turn_profile([
		[0.14, 0.025, INK], [0.14, 0.155, BRONZE], [0.124, 0.185, GOLD],
		[0.09, 0.185, INK], [0.071, 0.205, JADE], [0.0, 0.226, ICE]], 0.0, 24)
	_flush(_crown, _glass)


func _needle(tip: float, shoulder: float, width: float, light: Color,
		shade: Color, ridge: Color) -> void:
	for side in [-1.0, 1.0]:
		var tint := light if side < 0 else shade
		var edge := Vector3(side * width, 0.088, shoulder)
		var peak := Vector3(0, 0.153, shoulder * 0.8 + tip * 0.32)
		var point := Vector3(0, 0.085, tip)
		_point(edge, tint, 0, 0, 2)
		_point(point, light, 0, 1, 2)
		_point(Vector3(0, 0.095, -shoulder), tint.darkened(0.26), 1, 0, 2)
		_point(peak, ridge, 1, 1, 2)


func _lotus() -> void:
	var meshes := TideMeshes.lotus(_build_lotus_meshes)
	_mount(self, meshes[0])
	_mount(_crown, meshes[1], _glass)
	_mount(self, meshes[2], _glass)


func _build_lotus_meshes() -> Array[ArrayMesh]:
	var meshes: Array[ArrayMesh] = []
	_stem()
	_turn_profile([
		[0.22, -0.22, INK], [0.262, -0.172, PATINA], [0.271, -0.148, JADE],
		[0.252, -0.133, BRASS], [0.234, -0.121, GOLD], [0.20, -0.136, BRONZE],
		[0.0, -0.125, INK]], 0.018, 32)
	meshes.append(_surface())
	for i in 8:
		_petal(i * TAU / 8.0 + 0.31, -0.29, 0.745 + 0.025 * sin(i * 2.3),
				0.74 + 0.088 * sin(i * 4.1), 0.268, -0.116, INK, Color("438ed0"), ICE)
	for i in 5:
		_petal(i * TAU / 5.0, -0.21, 0.51, 0.86, 0.224, -0.055, JADE, ICE, PEARL)
	meshes.append(_surface())
	_turn_profile([
		[0.0, -0.22, INK], [0.18, -0.07, PATINA], [0.23, 0.025, JADE],
		[0.235, 0.12, Color("60dec9")], [0.204, 0.22, ICE],
		[BUD_RADIUS, 0.33, PEARL], [0.05, 0.41, Color("fff3ac")],
		[0.0, 0.48, Color("fff3ac")]], 0.024, 24)
	meshes.append(_surface())
	return meshes


func _petal(a: float, y: float, reach: float, height: float, width: float,
		curl: float, root: Color, middle: Color, tip: Color) -> void:
	var out := Vector3(sin(a), 0, cos(a))
	var side := UP.cross(out)
	var ridge := UP + out * 0.48 if _kind == "target" else UP
	for row in 11:
		var t := row / 10.0
		var bow := sin(t * PI)
		var center := UP * (y + height * t + curl * bow) + out * (reach * t)
		if _kind == "target":
			center += out * reach * 0.17 * bow
		center += side * width * bow * 0.42
		var tint := root.lerp(middle, minf(1.0, t * 1.85)).lerp(tip, smoothstep(0.48, 1.0, t))
		for col in 7:
			var u := (col - 3) / 3.0
			var p := center + side * (width * bow * u)
			p += ridge * (width * bow * 0.48 * (1.0 - u * u))
			var vein := tint.lerp(tip, 0.22 * bow if col == 3 else 0.0)
			_point(p, vein.darkened(0.10 * u + 0.16 * u * u), row, col, 7)


func _turn_profile(profile: Array, ripple: float, sides := 40) -> void:
	# Share positions and colour across each ring, including its closing seam.
	for row in profile.size():
		var r: float = profile[row][0]
		var y: float = profile[row][1]
		var c: Color = profile[row][2]
		for col in sides + 1:
			var a := TAU * (col % sides) / sides
			var rib := sin(a * 5 + y * 4)
			var p := Vector3(sin(a), 0, cos(a)) * r * (1.0 + ripple * rib)
			var shade := 0.12 + 0.12 * sin(a) - 0.048 * rib
			_point(p + UP * y, c.darkened(shade * minf(r * 4, 1.0)), row, col, sides + 1)


func _point(p: Vector3, c: Color, row: int, col: int, width: int) -> void:
	var k := _points.size()
	_points.append(p)
	_colors.append(c)
	if row and col:
		_indices.append_array(PackedInt32Array([k-width-1, k-width, k, k-width-1, k, k-1]))


func _flush(parent: Node3D, mat := StandardMaterial3D.new()) -> void:
	_mount(parent, _surface(), mat)


func _surface() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_points.clear()
	_colors.clear()
	_indices.clear()
	return mesh


func _mount(parent: Node3D, mesh: ArrayMesh, mat := StandardMaterial3D.new()) -> void:
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	if _kind == "target":
		# Each flower changes colour independently, including on the same dial.
		part.material_override = mat
	else:
		mesh.surface_set_material(0, mat)
	part.mesh = mesh
	if parent == self:
		part.position = CENTER
	parent.add_child(part)
