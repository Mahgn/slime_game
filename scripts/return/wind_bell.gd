extends Node3D
## A bronze flower suspended from a bent shoot. All motion follows the encounter clock.
const HINGE := Vector3(0, 2.43, 0)
const UP := Vector3.UP
const BRONZE := Color("db9a54")
const SUN := Color("fff1a7")
const INK := Color("243242")
const ENAMEL := [Color("28978a"), Color("618eba"), Color("9975af")]

var _shell := Node3D.new()
var _tongue := Node3D.new()
var _bloom := Node3D.new()
var _metal := StandardMaterial3D.new()
var _fire := StandardMaterial3D.new()
var _light := ShaderMaterial.new()
var _clock := 0.0
var _growth := 0.0
var _swing := 0.0
var _speed := 0.0
var _singing := false
var _dew := 0.0
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func build(index: int) -> void:
	_clock = 2.4 * index
	_shoot()
	_finish(self, StandardMaterial3D.new())
	for part in [_shell, _tongue]:
		add_child(part)
		part.position = HINGE
	_bronze(ENAMEL[index])
	_drop()
	_finish(_tongue, _fire)
	_light.shader = preload("res://shaders/return/halo.gdshader")
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * 2.76
	plane.material = _light
	var halo := MeshInstance3D.new()
	halo.mesh = plane
	halo.position = Vector3(0, -1.60, 0.32)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tongue.add_child(halo)
	add_child(_bloom)
	for i in 9:
		var angle := 0.31 + TAU * i / 9
		var out := Vector3(sin(angle), 0, cos(angle))
		var high := 0.68 - out.z * 0.36 + 0.10 * sin(i * 3.7)
		_leaf(UP * 0.07, out * (0.73 + high * 0.21) + UP * high,
				0.165, out.rotated(UP, 1.2) * 0.14 - UP * 0.10, Color("a6ffbf"))
	_finish(_bloom, StandardMaterial3D.new())
	pose(0.0, 0.0, 0.0, false)


func pose(dt: float, charge: float, opened: float, tuned: bool, receptive := false, aimed := false) -> void:
	_clock += dt
	if tuned and not _singing:
		_speed = 3.6
	_singing = tuned
	_growth = move_toward(_growth, 1.0 if tuned else 0.0, dt * 2.1)
	var bloom := smoothstep(0.0, 1.0, _growth)
	_bloom.visible = _growth > 0.0
	_bloom.scale = Vector3.ONE * maxf(0.01, bloom)
	var lift := 1.0 if tuned else smoothstep(0.0, 1.0, opened)
	var heat := smoothstep(0.0, 0.88, charge)
	# Pull to one side during the wind-up. The sound stroke frees the pendulum.
	var step := minf(dt, 0.04)
	_speed += (0.19 * charge - _swing) * 108.0 * step
	_speed *= exp(-4.3 * step)
	_swing += _speed * step
	var sway := sin(_clock * 2.45) * 0.039 + _swing
	_shell.rotation.z = sway
	_shell.scale = Vector3(1.0 + lift * 0.17, 1.0 - lift * 0.26, 1.0 + lift * 0.17)
	_tongue.rotation = Vector3(-0.12, 0, 0.053 * sin(_clock * 3.1) - 0.65 * sway)
	var hue := Color("ffac3a").lerp(Color("ff3521"), heat).lerp(Color("ffed82"), lift)
	hue = hue.lerp(Color("73ffdf"), bloom)
	var beat := 0.5+0.5*sin(_clock*3.8)
	_dew = move_toward(_dew,(1.0 if aimed else beat*0.58) if receptive else 0.0,dt*6.0)
	hue = hue.lerp(Color("d2ff48"),_dew)
	_tongue.scale = Vector3(1.0+_dew*0.32,1,1.0+_dew*0.32)
	_fire.albedo_color = hue
	_metal.albedo_color = Color.WHITE.lerp(Color("ff765a"), heat).lerp(Color("7dffed"), bloom * 0.72)
	var pulse := 0.08 * sin(_clock * 5.2) + 0.15 * heat * sin(_clock * 18.0)
	_light.set_shader_parameter("hue", Color(hue, 0.58 + pulse + heat + 0.82 * lift - 0.54 * bloom + 0.49*_dew))


func _point(p: Vector3, c: Color, row: int, column: int, width: int) -> void:
	var k := _points.size()
	_points.append(p)
	_colors.append(c)
	if row > 0 and column > 0:
		_indices.append_array(PackedInt32Array([k-width-1, k-width, k, k-width-1, k, k-1]))


func _finish(parent: Node3D, mat: StandardMaterial3D) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	_points.clear()
	_colors.clear()
	_indices.clear()


func _bronze(patina: Color) -> void:
	# Radius, height, enamel and half-width of the gold channel in radians.
	# Each pair of adjoining strips shares its border all the way to the lip.
	var profile := [
		[0.045,2.46,INK,0.0], [0.105,2.415,BRONZE,0.0], [0.118,2.39,SUN,0.0],
		[0.116,2.35,BRONZE,0.0], [0.084,2.31,INK,0.0], [0.15,2.29,patina,0.0],
		[0.245,2.255,patina.lightened(0.27),0.0], [0.343,2.20,patina,0.0],
		[0.414,2.11,patina.darkened(0.21),0.0], [0.437,2.055,INK,0.0],
		[0.453,2.04,BRONZE,0.0], [0.464,2.012,SUN,0.0], [0.46,1.987,BRONZE,0.0],
		[0.424,1.966,INK,0.0], [0.411,1.93,patina.darkened(0.44),0.0],
		[0.406,1.86,patina.darkened(0.28),0.038], [0.407,1.765,patina,0.080],
		[0.423,1.68,patina.lightened(0.07),0.115], [0.45,1.595,patina.lightened(0.13),0.119],
		[0.481,1.526,patina,0.082], [0.524,1.455,patina.darkened(0.17),0.0],
		[0.591,1.389,patina.darkened(0.32),0.0], [0.642,1.354,INK,0.0],
		[0.66,1.335,BRONZE,0.0], [0.701,1.305,Color("b26a38"),0.0],
		[0.729,1.26,BRONZE,0.0], [0.739,1.224,SUN,0.0], [0.733,1.19,BRONZE,0.0],
		[0.69,1.173,Color("743d32"),0.0], [0.58,1.28,INK,0.0], [0.37,1.54,INK,0.0],
		[0.0,1.63,INK,0.0]]
	for inlay in [false,true]:
		var steps := 4 if inlay else 8
		for sector in 7:
			var row := 0
			for band in profile:
				var radius: float = band[0]
				var y: float = band[1]
				var color: Color = band[2]
				var width: float = band[3]
				if inlay and (y > 1.93 or y < 1.455):
					continue
				var center := TAU*sector/7.0 - (y-1.8)*0.12
				var start := -width if inlay else width
				var end := width if inlay else TAU/7.0-width
				for i in steps+1:
					var t := float(i)/steps
					var offset := lerpf(start,end,t)
					var a := center+offset
					var rib := cos(offset*7.0)
					var rim := 1.0-smoothstep(1.32,1.97,y)
					var h := y+rim*(0.039*rib+0.091*cos(a))
					var r := radius*(1.0+0.032*rib)
					var p := Vector3(sin(a)*r,h,cos(a)*r)-HINGE
					var shine := pow(maxf(0.0,cos(a+0.55+rim*0.34)),20.0)
					var c := color.darkened(0.13+0.13*sin(a)-0.07*rib).lerp(SUN,shine*0.36)
					if inlay:
						var relief := sin(PI*t)*width
						p += Vector3(sin(a),0,cos(a))*relief*0.13
						c = Color("a47246").lerp(Color.WHITE,clampf(relief*10.0,0.0,1.0))
					_point(p,c,row,i,steps+1)
				row += 1
		_finish(_shell,_fire if inlay else _metal)


func _drop() -> void:
	for row in 17:
		var t := row / 16.0
		var r := 0.24 * pow(maxf(0.0, sin(PI * pow(t, 1.45))), 0.78)
		var y := 0.99 - 0.69 * t
		for i in 25:
			var a := TAU * i / 24 + 0.58 * t
			var p := Vector3(sin(a) * r, y, cos(a) * r)
			var c := Color.WHITE.darkened(0.15 + 0.15 * sin(a) + 0.28 * t * t)
			_point(p - HINGE, c, row, i, 25)
	_stem(Vector3.ZERO, UP * 1.67 - HINGE, UP * 1.34 - HINGE, UP * 0.83 - HINGE, 0.052, Color.WHITE)


func _shoot() -> void:
	var root := Vector3(-0.22, -0.02, -0.32)
	var elbow := Vector3(-0.78, 1.82, -0.38)
	var crest := Vector3(-0.26, 2.63, -0.15)
	_stem(root, Vector3(-0.67, 0.48, -0.32), Vector3(-0.97, 1.19, -0.45), elbow, 0.18, BRONZE)
	_stem(elbow, Vector3(-0.654, 2.238, -0.33333), Vector3(-0.493333, 2.58, -0.275), crest, 0.112, BRONZE)
	_stem(crest, Vector3(0.02, 2.69, 0), Vector3(0.10, 2.54, 0), HINGE, 0.07, BRONZE)
	_leaf(crest, Vector3(-0.52, 0.24, -0.13), 0.12, UP * 0.072, Color("c4e86c"))
	_leaf(crest, Vector3(0.38, 0.25, -0.15), 0.095, UP * 0.044, SUN)
	_leaf(elbow, Vector3(-0.34, 0.53, 0.06), 0.13, Vector3(-0.14, 0, 0.08), Color("9dda79"))
	for i in 12:
		var angle := TAU * i / 12 + 0.26
		var out := Vector3(sin(angle), 0, cos(angle))
		var height := 0.31 - 0.23 * out.z + 0.07 * sin(i * 3.4)
		_leaf(UP * 0.035, out * (0.73 + 0.07 * sin(_clock + i * 1.6)) + UP * height,
				0.22, UP * 0.10 + out.rotated(UP, 1.57) * 0.11, Color("7ac181"))


func _stem(a: Vector3, b: Vector3, c: Vector3, d: Vector3, width: float, hue: Color) -> void:
	for row in 13:
		var t := row / 12.0
		var center := a.bezier_interpolate(b, c, d, t)
		var tangent := a.bezier_derivative(b, c, d, t).normalized()
		var side := tangent.cross(Vector3.BACK).normalized()
		for i in 13:
			var angle := TAU * i / 12
			var dir := side.rotated(tangent, angle)
			var r := width * (1.0 - 0.38 * t)
			var highlight := clampf(0.38 + 0.51 * dir.dot(Vector3(-0.52, 0.74, 0.4)), 0.0, 1.0)
			_point(center + dir * r, INK.lerp(hue, highlight), row, i, 13)


func _leaf(root: Vector3, reach: Vector3, width: float, bow: Vector3, tip: Color) -> void:
	var side := reach.cross(bow).normalized()
	var ridge := side.cross(reach).normalized()
	for row in 11:
		var t := row / 10.0
		var swell := sin(PI * pow(t, 0.84))
		var p := root + t * reach + swell * bow
		var c := Color("153441").lerp(Color("288178"), t).lerp(tip, t * t)
		for i in 5:
			var s := (i - 2) * 0.5
			var offset := side * s + ridge * (0.22 * (1.0 - s * s) + s * (t - 0.4))
			var color := c.lerp(tip, 0.6) if i == 2 else c.darkened(0.21 * s + 0.11)
			_point(p + offset * width * swell, color, row, i, 5)
