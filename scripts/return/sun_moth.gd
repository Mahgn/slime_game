extends Node3D
## A small blue swallowtail. Its head points along +Z, like the other companions.
const INK := Color("162449")
const SKY := Color("37befc")
const ICE := Color("b0fbff")
const PEARL := Color("fff7cf")
const AMBER := Color("ffbe53")

var _body := Node3D.new()
var _wings: Array[Node3D] = []
var _light := ShaderMaterial.new()
var _clock := 0.0
var _beat := 0.0
var _flight := 0.0
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func build() -> void:
	add_child(_body)
	_oval(Vector3(0, -0.02, -0.12), Vector3(0.078, 0.082, 0.205), SKY)
	_oval(Vector3.ZERO, Vector3(0.119, 0.12, 0.107), PEARL)
	_oval(Vector3(0, 0.017, 0.14), Vector3(0.112, 0.109, 0.107), ICE)
	for side in [-1, 1]:
		var eye := Vector3(0.061 * side, 0.065, 0.21)
		_oval(eye, Vector3(0.029, 0.039, 0.027), INK)
		_oval(eye + Vector3(0, 0.022, 0.015), Vector3.ONE * 0.011, Color.WHITE)
		for row in 11:
			var t := row / 10.0
			var p := Vector3(side * (0.046 + t * t * 0.138), 0.091 + 0.143 * t, 0.14 + 0.113 * t)
			for i in 6:
				var a := TAU * i / 5.0
				_point(p + Vector3(cos(a), 0, sin(a)) * 0.011, INK, row, i, 6)
			if row == 10:
				_oval(p, Vector3.ONE * 0.031, AMBER)
	_finish(_body)
	for hind in [false, true]:
		for side in [-1, 1]:
			var hinge := Node3D.new()
			_body.add_child(hinge)
			hinge.position = Vector3(0.041 * side, -0.026 if hind else 0.0, 0)
			_wings.append(hinge)
			_wing(side, hind)
			_finish(hinge)
	_light.shader = preload("res://shaders/return/halo.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.94
	quad.material = _light
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.position.y = -0.065
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(halo)
	pose(0.0, false)


func pose(dt: float, traveling: bool) -> void:
	_clock += dt
	_flight = move_toward(_flight, float(traveling), dt * 3.5)
	var breath := sin(_clock * 2.85)
	_beat += dt * (13.5 + 2.6 * breath + 12.5 * _flight)
	_body.position.y = 0.081 * breath + 0.024 * cos(_beat)
	_body.rotation.x = 0.23 + 0.074 * sin(_clock * 2.2) + 0.055 * cos(_beat)
	_body.rotation.z = 0.083 * cos(_clock * 3.07)
	# The trailing lobes follow the stroke a fraction later.
	for i in _wings.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var phase := _beat - (0.52 if i >= 2 else 0.0)
		var flap := sin(phase) * (0.44 + 0.18 * _flight) + 0.069 * sin(phase * 2)
		_wings[i].rotation.z = side * (0.25 + flap)
		_wings[i].rotation.x = 0.16 * cos(phase)
	_light.set_shader_parameter("hue", Color(SKY, (0.72 + 0.1 * breath) * (1.0 - 0.51 * _flight)))


func _wing(side: int, hind: bool) -> void:
	# Two swept edges meet at the tip. A narrow extension on the rear lobe
	# keeps the forked tail recognisable against pale stone.
	for row in 33:
		var t := row / 32.0
		var bow := pow(maxf(0.0, sin(PI * t)), 0.62)
		var x := t * (0.397 if hind else 0.579)
		var front := 0.084 + t * 0.236 + 0.17 * bow
		var back := 0.012 + t * 0.308 - 0.226 * bow
		if hind:
			front = 0.05 - t * 0.23 + 0.061 * bow
			back = 0.01 - t * 0.19 - 0.221 * bow - 0.162 * exp(-pow((t - 0.68) * 10.0, 2))
		for col in 19:
			var u := col / 18.0
			var z := lerpf(back, front, u)
			var arch := bow * (0.05 * sin(PI * u) - 0.06 * u) + 0.053 * t * t
			var c := Color("24559d").lerp(SKY, bow).lerp(ICE, u * 0.6)
			var edge := minf(minf(1.0 - u, u), 1.0 - t)
			c = INK.lerp(c, smoothstep(0.02, 0.12, edge))
			var spot := Vector2((t - 0.68) * 10, (u - 0.47) * 6).length()
			c = INK.lerp(c, smoothstep(1.0, 1.4, spot))
			c = c.lerp(ICE if hind else PEARL, 1.0 - smoothstep(0.51, 0.91, spot))
			if col == 17 or (hind and col == 1):
				c = ICE
			_point(Vector3(side * x, arch, z), c, row, col, 19)


func _oval(center: Vector3, radii: Vector3, color: Color) -> void:
	for row in 9:
		var b := PI * row / 8.0
		for i in 13:
			var a := TAU * i / 12.0
			var v := Vector3(cos(a) * sin(b), sin(a) * sin(b), cos(b))
			var c := INK.lerp(color, smoothstep(-0.74, 0.51, v.y + 0.23 * v.z - 0.17 * v.x))
			_point(center + v * radii, c, row, i, 13)


func _point(p: Vector3, c: Color, row: int, col: int, width: int) -> void:
	var k := _points.size()
	_points.append(p)
	_colors.append(c)
	if row and col:
		_indices.append_array(PackedInt32Array([k-width-1, k-width, k, k-width-1, k, k-1]))


func _finish(parent: Node3D) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	_points.clear()
	_colors.clear()
	_indices.clear()
