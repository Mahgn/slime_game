extends Node3D
## Visual rig. The hunt owns the route, the clock and the shadow.

const MOUTH := Vector3(2.35, -0.22, 0.0) # Inside the lips at full gape.
const SIDES := [-1.0, 1.0]
const SKIN := preload("res://shaders/return/sky_maw.gdshader")
# Longitudinal stations. X, half breadth, crown height, chin depth.
const BODY := [
	Vector4(-4.83,0.01,0.01,0.01), Vector4(-4.67,0.17,0.12,0.13),
	Vector4(-4.32,0.21,0.18,0.17), Vector4(-3.98,0.23,0.22,0.21),
	Vector4(-3.50,0.32,0.31,0.29), Vector4(-3.08,0.46,0.45,0.39),
	Vector4(-2.66,0.64,0.62,0.52), Vector4(-2.25,0.83,0.81,0.65),
	Vector4(-1.80,1.02,1.01,0.78), Vector4(-1.36,1.18,1.19,0.91),
	Vector4(-0.88,1.31,1.34,1.00), Vector4(-0.42,1.40,1.43,1.06),
	Vector4( 0.00,1.45,1.48,1.08), Vector4( 0.45,1.46,1.49,1.08),
	Vector4( 0.87,1.44,1.46,1.05), Vector4( 1.18,1.42,1.42,1.00),
	Vector4( 1.52,1.38,1.36,0.95), Vector4( 1.82,1.33,1.28,0.88),
	Vector4( 2.10,1.26,1.17,0.79), Vector4( 2.35,1.16,1.01,0.67),
	Vector4( 2.57,1.02,0.83,0.53), Vector4( 2.74,0.84,0.62,0.40),
	Vector4( 2.88,0.60,0.41,0.28), Vector4( 2.96,0.35,0.24,0.18),
	Vector4( 2.99,0.16,0.13,0.08), Vector4( 3.00,0.00,0.00,0.00)
]

var _skin := ShaderMaterial.new()
var _vertex_count := 0


func build() -> void:
	if _vertex_count > 0:
		return
	# All moving parts share a single indexed surface. UV2 selects the
	# pigment and the paired jaw, without per-frame mesh uploads.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in SIDES:
		_half(surface, side)
		_fin(surface, side, false)
		_fin(surface, side, true)
		_feeler(surface, side)
	_crest(surface)
	surface.generate_normals()
	var beast := MeshInstance3D.new()
	beast.mesh = surface.commit()
	_skin.shader = SKIN
	beast.material_override = _skin
	beast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beast.extra_cull_margin = 2.0
	add_child(beast)
	pose(0.0, 0.0, 0.0)


func pose(clock: float, gape: float, swallowed: float) -> void:
	_skin.set_shader_parameter("flight", Vector3(clock, gape, swallowed))


func _vertex(st: SurfaceTool, pos: Vector3, uv: Vector2, part: float, side: float,
		row: int, col: int, width: int, flip := false) -> void:
	st.set_uv(uv)
	st.set_uv2(Vector2(part,side))
	st.add_vertex(pos)
	var i := _vertex_count
	_vertex_count += 1
	if row > 0 and col > 0:
		var a := i - (width if flip else 1)
		var b := i - (1 if flip else width)
		st.add_index(i-width-1)
		st.add_index(a)
		st.add_index(b)
		st.add_index(b)
		st.add_index(a)
		st.add_index(i)


func _seam(x: float) -> float:
	return -0.14 + 0.20*smoothstep(1.5, 4.4, -x) + 0.075*cos(3.2*x)*smoothstep(0.9,1.5,x)


func _station(at: float) -> Vector4:
	var k := floori(at)
	var section: Vector4 = BODY[k]
	if k == BODY.size()-1:
		return section
	return section.cubic_interpolate(BODY[k+1],BODY[maxi(k-1,0)],BODY[mini(k+2,BODY.size()-1)],at-k)


func _half(st: SurfaceTool, jaw: float) -> void:
	const N := 36
	const HINGE := 14
	const STEPS := 3
	# Skin and palate share the same interpolated stations along the lip.
	# At the pivot the two linings meet, sealing the throat from every angle.
	for row in (BODY.size()-1)*STEPS+1:
		var section := _station(float(row)/STEPS)
		var x := section.x
		var height := section.z if jaw > 0 else section.w
		for i in N+1:
			var a := (float(i)/N - 0.5)*PI
			var p := Vector3(x, _seam(x) + jaw*height*cos(a), section.y*sin(a))
			_vertex(st, p, Vector2(x, a), 0, jaw, row, i, N+1, jaw < 0)
	for row in range(HINGE*STEPS, (BODY.size()-1)*STEPS+1):
		var section := _station(float(row)/STEPS)
		var x := section.x
		for i in N+1:
			var t := sin((float(i)/N - 0.5)*PI)
			var groove := (1.0 - t*t)*section.y*0.17*smoothstep(BODY[HINGE].x,1.52,x)
			var p := Vector3(x, _seam(x) + jaw*groove, section.y*t)
			_vertex(st, p, Vector2(x, t), 1, jaw, row-HINGE*STEPS, i, N+1, jaw > 0)
	for k in range(16, 25):
		var section: Vector4 = BODY[k]
		var next: Vector4 = BODY[k+1]
		var at := section.lerp(next, 0.09 if jaw > 0 else 0.53)
		var size := (0.235 if k == 19 or k == 22 else 0.151) * minf(1.1, at.y+0.33)
		for side: float in SIDES:
			_tooth(st, Vector3(at.x-0.085, _seam(at.x)+jaw*0.09, side*at.y*0.88), jaw, size)


func _tooth(st: SurfaceTool, base: Vector3, jaw: float, size: float) -> void:
	for row in 6:
		var t := row/5.0
		var radius := size * pow(1.0-t, 0.68) * 0.42
		for i in 11:
			var a := i*TAU/10
			var p := base + Vector3(cos(a)*radius-size*t*t*0.5, jaw*size*(0.17-t)-jaw*0.067*t, sin(a)*radius)
			_vertex(st, p, Vector2(t, 0.0), 2, jaw, row, i, 11, jaw < 0)


func _fin(st: SurfaceTool, side: float, fluke: bool) -> void:
	# Crescent leading edge, scalloped trailing edge, cambered cross section.
	const N := 36
	const SPAN := 48
	for row in SPAN+1:
		var v := float(row)/SPAN
		var sweep := pow(v, 2.45)
		var front := 0.77 - 0.92*v - 2.46*sweep
		var back := -1.54 - 1.07*v - 0.18*sin(v*PI)
		var extent := 0.75 + 3.72*v
		var elevation := -0.17 - 0.27*sin(v*PI) + 0.31*sweep
		if fluke:
			front = -3.91 - 0.85*v - 1.27*sweep
			back = -4.76 - 1.27*v - 0.43*sin(PI*v)
			extent = 1.80*v
			elevation = 0.054 + 0.35*sweep
		var dip := sin(PI*v)*(0.025 + 0.061*v)*(1.0-cos(10.0*PI*v))
		back += dip
		for i in N+1:
			var a := i*TAU/N
			var u := 0.5 - cos(a)*0.5
			var depth := (front-back)*0.084
			var h := depth*(sin(a)*(0.64+u) + 0.48*sin(PI*u))
			var p := Vector3(lerpf(back, front, u), elevation+h, side*extent)
			_vertex(st, p, Vector2(u,v), 4 if fluke else 3, side, row, i, N+1, side > 0)


func _crest(st: SurfaceTool) -> void:
	for row in 23:
		var t := row/22.0
		var front := 0.36 - 0.88*t - 1.18*t*t
		var back := -1.7 + 0.37*sin(PI*t) - 0.11*t*t + 0.11*t
		for i in 19:
			var a := i*TAU/18
			var u := 0.5 - 0.5*cos(a)
			var p := Vector3(lerpf(back,front,u), 0.68 + 1.4*t, (front-back)*sin(a)*0.12)
			_vertex(st, p, Vector2(u,t), 5, 0, row, i, 19)


func _feeler(st: SurfaceTool, side: float) -> void:
	# A long trailing filament expands into a luminous seed.
	for row in 49:
		var t := row/48.0
		var radius := 0.019 + 0.115*pow(1.0-t,5.0) + 0.073*exp(-340.0*(t-0.914)*(t-0.914))
		radius *= 1.0-smoothstep(0.957, 1.0, t)
		for i in 11:
			var a := i*TAU/10
			var p := Vector3(1.19-4.7*t, 0.94+1.03*sin(PI*t)+0.63*t, side*(0.46+0.97*t))
			p += Vector3(0,cos(a),sin(a))*radius
			_vertex(st, p, Vector2(t,0.0), 6, side, row, i, 11, true)
