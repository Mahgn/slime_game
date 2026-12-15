extends "res://scripts/return/beetle.gd"
## A tidal crab. The foreclaws draw in under overlapping amber scutes,
## then sweep apart as the shell hits the ground.

var _pearl: Node3D
var _claws: Array[Node3D] = []
var _amber: ShaderMaterial


func build_beetle() -> void:
	_setup()
	var slate := _pigment("101628", "203143", "487578", 0.18)
	var sea := _pigment("0a1a2a", "1f515b", "60b397", 0.24)
	var bronze := _pigment("361c21", "974524", "e69a4c", 0.32)
	var gold := _pigment("6a2721", "d88332", "ffdc79", 0.44)
	var eye := _pigment("ed5d21", "ffcf60", "fffcca", 0.19)
	var opal := _pigment("146175", "67ddcc", "fcffcf", 0.7)
	_amber = ShaderMaterial.new()
	_amber.shader = preload("res://shaders/return/shellback.gdshader")
	_materials.append(_amber)
	_sac = _joint(_body, Vector3(0, 0.441, -0.114))
	_oval(_sac, Vector3(0, -0.042, 0), Vector3(0.674, 0.25, 0.647), slate)
	_oval(_sac, UP*0.133, Vector3(0.651, 0.413, 0.666), sea)
	for i in 5:
		var ridge := _joint(_sac, Vector3.ZERO)
		_covers.append(ridge)
		_shape(ridge, _scute(i), Vector3.ZERO, Vector3.ONE, _amber)
	_pearl = _joint(_sac, Vector3(0, 0.704, -0.025))
	_oval(_pearl, Vector3.ZERO, Vector3(0.153, 0.091, 0.201), slate)
	_oval(_pearl, UP*0.052, Vector3(0.117, 0.109, 0.153), opal)
	_face = _joint(_body, Vector3(0, 0.33, 0.419))
	_oval(_face, Vector3.ZERO, Vector3(0.357, 0.216, 0.269), sea)
	_oval(_face, Vector3(0, 0.037, 0.11), Vector3(0.321, 0.17, 0.166), slate)
	var thigh := _curve([
		Vector3.ZERO, UP*0.18, Vector3(0.05, 0.52, 0), UP*0.87, UP*1.1
	], [0.0, 0.101, 0.121, 0.081, 0.0])
	var shin := _curve([
		UP*(-0.19), UP*0.045, Vector3(0.012, 0.27, 0), Vector3(0.009, 0.61, 0),
		Vector3(0.003, 0.88, 0), UP
	], [0.0, 0.094, 0.077, 0.034, 0.014, 0.0])
	for s: float in SIDES:
		var stalk := Vector3(s*0.168, 0.133, 0.249)
		_oval(_face, stalk, Vector3(0.15, 0.118, 0.128), slate)
		var iris := _curve([
			Vector3(-0.119*s, 0.008, 0.072), Vector3(-0.045*s, 0.042, 0.118),
			Vector3(0.025*s, 0.069, 0.097), Vector3(0.103*s, 0.083, 0.03)
		], [0.0, 0.039, 0.038, 0.0])
		_shape(_face, iris, stalk, Vector3.ONE, eye)
		var brow := _curve([
			Vector3(-0.137*s, 0.034, 0.05), Vector3(-0.045*s, 0.087, 0.045),
			Vector3(0.077*s, 0.123, 0), Vector3(0.185*s, 0.17, -0.114)
		], [0.0, 0.041, 0.058, 0.0])
		_shape(_face, brow, stalk, Vector3.ONE, gold)
		var arm := _joint(_body, Vector3(s*0.383, 0.27, 0.25))
		_claws.append(arm)
		_stroke(arm, Vector3.ZERO, Vector3(s*0.182, 0.054, 0.325), 0.127, sea)
		var palm := _joint(arm, Vector3(s*0.187, 0.068, 0.348))
		palm.rotation.z = -s*0.34
		# A broad fused outer finger, opposed by a slim moving hook.
		var carpus := _curve([
			Vector3(-0.06*s, -0.02, -0.25), Vector3(-0.015*s, -0.01, -0.139),
			Vector3(0.03*s, 0.0, 0.005), Vector3(0.107*s, 0.0, 0.116),
			Vector3(0.151*s, 0.015, 0.229), Vector3(0.134*s, 0.036, 0.313),
			Vector3(0.043*s, 0.048, 0.405)
		], [0.0, 0.145, 0.198, 0.133, 0.089, 0.062, 0.0])
		_shape(palm, carpus, Vector3.ZERO, Vector3(1, 0.86, 1), gold)
		_oval(palm, Vector3(-0.079*s, 0.016, 0.074), Vector3(0.116, 0.119, 0.1), bronze)
		var jaw := _joint(palm, Vector3(-0.091*s, 0.033, 0.092))
		_jaws.append(jaw)
		var pincer := _curve([
			Vector3(0.027*s, 0, -0.095), Vector3(0, 0, 0.03),
			Vector3(-0.032*s, 0.004, 0.136), Vector3(0, 0.018, 0.232),
			Vector3(0.101*s, 0.019, 0.299)
		], [0.0, 0.089, 0.078, 0.046, 0.0])
		_shape(jaw, pincer, Vector3.ZERO, Vector3.ONE, eye)
		for i in 3:
			_thighs.append(_shape(_body, thigh, Vector3.ZERO, Vector3.ONE, sea))
			_shins.append(_shape(_body, shin, Vector3.ZERO, Vector3.ONE, bronze))
	_steps.resize(_shins.size())
	pose(0.0, Vector3.BACK, 0.0, 0.0, 0.0)


# Round the central ridge and fold each scalloped edge down over the next.
func _scute(index: int) -> ArrayMesh:
	const WIDTH := 25
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 9:
		var v := row/8.0
		for col in WIDTH:
			var u := col/12.0 - 1.0
			var phi := u*(1.46 + 0.148*v + 0.095*sin(index*2.7)) + 0.023*sin(v*PI + index)
			var theta := (index-2)*0.508 + (v-0.5)*0.65 - 0.289*absf(u)
			var lobe := cos(9.0*u + 0.15*index)
			theta += 0.047*lobe + 0.109*absf(u)*sin(1.7*index)
			var bevel := smoothstep(0.0, 0.48, v)*(1.0-smoothstep(0.84, 1.0, v))
			var size := 0.646 + 0.09*bevel + 0.013*sin(PI*v)
			size += 0.021*lobe + 0.072*smoothstep(0.58, 0.97, absf(u))*bevel
			var point := Vector3(sin(phi)*cos(theta)*1.047, cos(phi)*cos(theta)*0.91, sin(theta)*1.06)
			st.set_uv(Vector2(u, v))
			st.set_uv2(Vector2(index, 0))
			st.add_vertex(point*size)
			if row and col:
				var k := row*WIDTH+col
				for n: int in [k-WIDTH-1, k-WIDTH, k-1, k-1, k-WIDTH, k]:
					st.add_index(n)
	st.generate_normals()
	return st.commit()


func _rest(i: int) -> Vector3:
	var s := -1.0 if i < 3 else 1.0
	var fore := float(i%3 - 1)
	return Vector3((0.955 - 0.126*absf(fore))*s, 0.009, 0.5*fore - 0.165)


func pose(delta: float, facing: Vector3, charge: float, casting: float, hurt: float,
		travel := Vector3.ZERO, locked := false) -> void:
	_advance(delta, 0.0, hurt)
	var previous := _turn
	if delta > 0.0 and facing.length_squared() > 0.001:
		var aim := atan2(facing.x, facing.z)
		_turn = aim if locked else lerp_angle(_turn, aim, 1.0 - exp(-delta * 12.0))
	_body.rotation.y = _turn
	_gait(delta, travel, previous)
	var wind := smoothstep(0, 0.88, charge)
	var slam := casting*casting
	var breath := sin(_time*2.7)*0.022
	var shift := 0.034*sin(PI*_phase)*_walk
	_sac.position = Vector3(shift, 0.441 + breath + wind*0.172 - slam*0.111 + hurt*0.087, -0.114 - hurt*0.083)
	_sac.rotation = Vector3(-wind*0.24 + slam*0.145, 0.0, -shift*2.7 + hurt*0.19)
	_face.position = Vector3(0, 0.33 + breath - slam*0.083, 0.419 - wind*0.212 - hurt*0.17)
	_pearl.scale = Vector3.ONE * (1.0 + 0.54*wind + breath)
	_amber.set_shader_parameter("wind", wind)
	for i in _covers.size():
		_covers[i].rotation.x = (i-2)*(0.026*slam - 0.074*wind)
	for i in 2:
		var s := float(i*2 - 1)
		var wave := sin(_time*3.1 + i*2.7)*(1.0-wind)*(1.0-slam)
		var sift := browse * smoothstep(0.02, 0.94, sin(_time*2.85 + PI*i))
		_claws[i].rotation = Vector3(-wind*0.60 + slam*0.21 + 0.056*wave,
				s*(0.11 - wind*0.55 + slam*0.53), s*(0.16 + 0.22*wind))
		_claws[i].rotation += Vector3(0.17, s*0.31, -s*0.24)*sift
		_jaws[i].rotation.y = s*(-0.41 - 0.135*wave + 0.44*wind - 0.27*slam)
	_legs(shift, slam, wind)


func collapse(delta: float, sip: float) -> void:
	if hold > 0.0:
		hold = maxf(0.0, hold-delta)
		return
	var before := _fall
	_fall = minf(1.0, _fall + delta*3.75)
	var blend := (_fall-before) / maxf(0.0001, 1.0-before)
	_advance(delta, 0.0, 1.0-_fall)
	_body.scale = Vector3.ONE.lerp(Vector3(0.83, 0.52, 0.83), _fall) * (1.0 - 0.45*sip)
	_face.position = _face.position.lerp(Vector3(0, 0.25, 0.35), blend)
	_sac.rotation = _sac.rotation.lerp(Vector3(0.16, 0, -0.24), blend)
	_sac.position = _sac.position.lerp(Vector3(0, 0.36, -0.1), blend)
	_amber.set_shader_parameter("wind", 0.0)
	for i in _covers.size():
		_covers[i].rotation.x = lerpf(_covers[i].rotation.x, (2-i)*0.103, blend)
	_pearl.scale = Vector3.ONE * (1.61 + 0.16*sin(_time*5)) * (1.0 - 0.78*sip)
	for i in 2:
		var s := float(i*2 - 1)
		_claws[i].rotation = _claws[i].rotation.lerp(Vector3(0.19, s*0.61, 0), blend)
		_jaws[i].rotation.y = lerpf(_jaws[i].rotation.y, -s*0.84, blend)
	_legs(0, 0, 0)
