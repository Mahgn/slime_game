extends "res://scripts/return/beetle.gd"
## Local +Z points into the split. Each articulated cluster uses one surface.

var _crown: Array[Node3D] = []
var _crystal: ShaderMaterial
var _heart: Node3D
var _surface := SurfaceTool.new()


func build_beetle() -> void:
	_setup()
	_crystal = ShaderMaterial.new()
	_crystal.shader = preload("res://shaders/return/stone_bloom.gdshader")
	_materials.append(_crystal)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		# Keep the front clear so the mask can dip during a strike.
		var angle := (i+0.5)*TAU/7 + 0.14*sin(i*1.7)
		var out := Vector3(sin(angle),0,cos(angle))
		var across := out.cross(UP)
		var bend := across * (0.18*sin(i*3.6+1.7))
		_fin([UP*0.32, out*0.31+UP*0.22, out*0.49+UP*0.113-bend*0.22,
				out*0.67+UP*0.064, out*(0.89+0.07*cos(i*2.7))+UP*0.014+bend],
				[0.0,0.187,0.124,0.065,0.0], across, UP*0.84,
				[Color("11182d"),Color("26223c"),Color("405369"),Color("347271"),Color("659b86")])
		_fin([out*0.2+UP*0.15, out*0.39+UP*0.265, out*0.52+UP*0.234,
				out*(0.68+0.076*sin(i*3.1+1.3))+UP*0.17+bend*0.7],
				[0.0,0.16,0.108,0.0], across, UP*0.47,
				[Color("15203e"),Color("215462"),Color("3f8d7d"),Color("a0cd82")])
	_finish(_body)
	_face = _joint(_body, UP*0.49)
	_oval(_face, Vector3.ZERO, Vector3(0.512,0.39,0.485),
			_pigment(Color("11162e"),Color("252540"),Color("635683"),0.17))
	_oval(_face, Vector3(0,0.021,0.316), Vector3(0.448,0.251,0.223),
			_pigment(Color("080c20"),Color("151031"),Color("342550"),0.0))
	for side: float in SIDES:
		var x := Vector3.RIGHT*side
		_fin([Vector3(side*0.051,0.045,0.553),Vector3(side*0.16,0.068,0.539),
				Vector3(side*0.238,0.102,0.51),Vector3(side*0.315,0.173,0.446)],
				[0.0,0.056,0.047,0.0], UP, Vector3.BACK*0.46,
				[Color("ee6535"),Color("ff9d2a"),Color("ffe86a"),Color("fff4a8")],3.0)
		# Leaves wrap around the cheeks and tuck into the crystal sockets.
		_fin([Vector3(0,-0.202,0.433),Vector3(side*0.175,-0.156,0.45),
				Vector3(side*0.36,-0.092,0.372),Vector3(side*0.477,0.02,0.223),
				Vector3(side*0.63,0.187,0.14)], [0.0,0.092,0.117,0.131,0.0],
				UP, (Vector3.BACK+x)*0.46, [Color("314663"),Color("307075"),Color("235f71"),Color("418d82"),Color("b1db8a")])
		_fin([Vector3(0,0.112,0.528),Vector3(side*0.121,0.202,0.435),
				Vector3(side*0.26,0.251,0.331),Vector3(side*0.38,0.342,0.243)],
				[0.0,0.066,0.08,0.0],UP,Vector3.BACK*0.94,
				[Color("8763b1"),Color("765696"),Color("49376f"),Color("271e45")])
	_fin([Vector3(0,0.087,0.551),Vector3(0,0.205,0.5),Vector3(0,0.316,0.34)],
			[0.0,0.064,0.0], Vector3.RIGHT, Vector3.BACK*0.82, [Color("d07642"),Color("ffe492"),Color("ffba54")])
	_fin([Vector3(0,0.226,0.435),Vector3(0,0.311,0.35),Vector3(0,0.411,0.276),
			Vector3(0,0.546,0.227)], [0.0,0.143,0.084,0.0], Vector3.RIGHT, Vector3.BACK*0.58,
			[Color("242342"),Color("58447e"),Color("b1719c"),Color("ffcf87")])
	_finish(_face)
	_heart = _joint(_face, Vector3(0,0.34,-0.029))
	_gem(Vector3(0.271,0.471,0.27),0.041,2.0)
	_finish(_heart)
	# A broken arc of geodes, leaving a gap above the eyes.
	var heights := [0.379,0.607,0.67,0.93,0.763,0.512,0.41]
	for i in heights.size():
		var angle := PI + (i-3)*0.742 + 0.044*sin(i*4.2)
		var radial := Vector3(sin(angle),0.0,cos(angle))
		var base := _joint(_face, radial*0.344 + UP*(0.157 + 0.035*sin(1.7*i)))
		base.rotation.y = angle
		var hinge := _joint(base,Vector3.ZERO)
		_crown.append(hinge)
		var height: float = heights[i]
		var sway := sin(i*4.63+1.5)
		_gem(Vector3(0.172+height*0.053,height,0.155),sway*0.139,1.0)
		_fin([Vector3(0,-0.22,-0.085),Vector3(0,-0.032,0.092),
				Vector3(0,height*0.204,0.158), Vector3(0.086*sway,height*0.528,0.187)],
				[0.0,0.166,0.185,0.0],Vector3.RIGHT,Vector3.BACK*0.49,
				[Color("1c1738"),Color("343057"),Color("574686"),Color("a87abb")])
		_fin([Vector3(0,-0.196,-0.015),Vector3(-0.027,-0.033,0.149),
				Vector3(-0.084,height*0.104,0.244),Vector3(-0.142,height*0.29,0.398)],
				[0.0,0.147,0.122,0.0],Vector3.RIGHT,Vector3.BACK*0.5,
				[Color("171532"),Color("224455"),Color("327778"),Color("a9cc80")])
		_finish(hinge)
	pose(0.0, Vector3.BACK, 0.0, 0.0, 0.0)


func _finish(parent: Node3D) -> void:
	_surface.generate_normals()
	_shape(parent,_surface.commit(),Vector3.ZERO,Vector3.ONE,_crystal)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


# Sweep diamond sections along a fold, tapering to a single vertex at either end.
func _fin(path: Array[Vector3], widths: Array[float], across: Vector3, ridge: Vector3,
		inks: Array[Color], kind := 0.0) -> void:
	var previous: Array[Vector3] = []
	for i in path.size():
		var ring: Array[Vector3] = []
		for axis: Vector3 in [across,ridge,-across,-ridge]:
			ring.append(path[i]+axis*widths[i])
		if i > 0:
			_strip(previous,ring,inks[i-1],inks[i],0.0,1.0,kind)
		previous = ring


# Unequal facets with a tilted table and a deep violet heel.
func _gem(size: Vector3, lean: float, kind: float) -> void:
	var heel: Array[Vector3] = []
	var waist: Array[Vector3] = []
	var shoulder: Array[Vector3] = []
	var tip: Array[Vector3] = []
	for v: Vector2 in [Vector2(0,1),Vector2(0.92,0.29),Vector2(0.67,-0.74),
			Vector2(-0.18,-0.97),Vector2(-1,-0.26),Vector2(-0.74,0.63)]:
		heel.append(Vector3(0,-0.15,0))
		waist.append(Vector3(v.x*0.86,0.196,v.y)*size)
		var cut := 0.65 if kind == 2.0 else 0.56+lean*0.21
		shoulder.append(Vector3(v.x+lean,cut+0.125*v.x-0.075*v.y,v.y*0.86+0.12)*size)
		tip.append(Vector3(lean,size.y,0.036))
	_strip(heel,waist,Color("201839"),Color("62408c"),-0.2,0.196,kind)
	_strip(waist,shoulder,Color("62408c"),Color("b77cde"),0.196,0.69,kind)
	_strip(shoulder,tip,Color("cb87ec"),Color("ffe5fa"),0.69,1.0,kind)


func _strip(a: Array[Vector3], b: Array[Vector3], low: Color, high: Color,
		start: float, end: float, kind: float) -> void:
	_surface.set_smooth_group(-1)
	for i in a.size():
		var j := (i+1)%a.size()
		var tone := 0.91 + 0.09*cos(i*3.87)
		var points := [a[i],a[j],b[i],b[i],a[j],b[j]]
		for k in range(3 if a[i] == a[j] else 0,3 if b[i] == b[j] else 6):
			var upper := k==2 or k==3 or k==5
			var tint := high if upper else low
			_surface.set_color(Color(tint.r*tone,tint.g*tone,tint.b*tone))
			_surface.set_uv(Vector2(end if upper else start,kind))
			_surface.add_vertex(points[k])


func pose(delta: float, facing: Vector3, charge: float, casting: float, hurt: float,
		_travel := Vector3.ZERO, locked := false) -> void:
	_advance(delta, 0.0, hurt)
	if delta > 0.0 and facing.length_squared() > 0.001:
		var aim := atan2(facing.x, facing.z)
		_turn = aim if locked else lerp_angle(_turn, aim, 1.0 - exp(-delta * 17.0))
	if offstage and delta > 0.0:
		return
	_body.rotation.y = _turn
	var spring := casting*casting
	var coil := smoothstep(0.0, 0.83, charge)
	var breath := 0.026*sin(_time*2.7)
	var unfurl := browse * smoothstep(-0.74, 0.93, sin(_time*1.95))
	_face.position = Vector3(breath, 0.49 + breath + coil*0.13, -coil*0.086 + spring*0.17 - hurt*0.13)
	_face.rotation = Vector3(0.05 - coil*0.31 + spring*0.42 - hurt*0.26, 0, breath*1.8)
	_face.rotation.z += unfurl*0.19
	_face.position.x -= unfurl*0.09
	_heart.scale = Vector3.ONE * (1.0 + breath + 0.134*coil)
	_crystal.set_shader_parameter("charge",coil)
	_crystal.set_shader_parameter("pulse",0.26+breath*8.0)
	for i in _crown.size():
		var rest := 0.195 + 0.16*absf(i-3)
		var wave := sin(_time*2.9 + i)*0.038
		_crown[i].rotation.x = rest + wave + unfurl*0.26 - coil*0.156 + spring*0.647 + hurt*0.23


func collapse(delta: float, sip: float) -> void:
	if hold > 0.0:
		hold = maxf(0.0, hold-delta)
		return
	var before := _fall
	_fall = minf(1.0, _fall + delta*3.75)
	_advance(delta, 0.0, 1.0-_fall)
	if offstage and before >= 1.0:
		return
	_body.scale = Vector3.ONE.lerp(Vector3(0.82, 0.56, 0.82), _fall) * (1.0 - 0.45*sip)
	_face.rotation.x = lerpf(_face.rotation.x, 0.06, _fall)
	_face.position = _face.position.lerp(UP*0.39, _fall)
	_heart.scale = Vector3.ONE * (1.27 + sin(_time*5.0)*0.12) * (1.0 - 0.79*sip)
	_crystal.set_shader_parameter("charge",0.0)
	_crystal.set_shader_parameter("fallen",_fall)
	_crystal.set_shader_parameter("pulse",0.44+0.38*sin(_time*5.0))
	for i in _crown.size():
		var rest := 1.16 + 0.114*sin(i*2.7)
		_crown[i].rotation.x = lerpf(_crown[i].rotation.x, rest, _fall)
