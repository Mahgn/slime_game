extends Node3D
## The flower is one mesh. Two poses of each blade share their folds and veins.

const UP := Vector3.UP
const ACROSS := [-1.0, -0.92, -0.65, -0.31, -0.07, 0.0, 0.07, 0.31, 0.65, 0.92, 1.0]
const STEPS := 18

var petal_mesh: ArrayMesh
var _petals := ShaderMaterial.new()
var _light := ShaderMaterial.new()
var _halo: MeshInstance3D
var _clock := 0.0
var _furled := PackedVector3Array()
var _spread_xz := PackedVector2Array()
var _height_phase := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func build(pace := Callable()) -> void:
	for layer in 3:
		var count: int = [8, 8, 6][layer]
		for i in count:
			if pace.is_valid():
				await pace.call()
			_blade(layer, i, count)
	if pace.is_valid():
		await pace.call()
	_receptacle()
	await _stamens(pace)
	if pace.is_valid():
		await pace.call()
	_seed(UP * 0.78, UP * 1.1, Vector3(0.5, 0.62, 0.5), true)
	if pace.is_valid():
		await pace.call()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _furled
	arrays[Mesh.ARRAY_TEX_UV] = _spread_xz
	arrays[Mesh.ARRAY_TEX_UV2] = _height_phase
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	petal_mesh = ArrayMesh.new()
	petal_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_petals.shader = preload("res://shaders/return/thunderflower.gdshader")
	var body := MeshInstance3D.new()
	body.mesh = petal_mesh
	body.material_override = _petals
	body.custom_aabb = AABB(Vector3(-2.6,-0.1,-2.6),Vector3(5.2,3.4,5.2))
	add_child(body)
	_light.shader = preload("res://shaders/return/halo.gdshader")
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * 3.45
	plane.material = _light
	_halo = MeshInstance3D.new()
	_halo.mesh = plane
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	pose(0.0,0.0,0.0,0.0,0.0)


func set_focus(hero: Vector3) -> void:
	_petals.set_shader_parameter("hero",hero)


func pose(dt: float, charge: float, opened: float, hit: float, healed: float, dew := 0.0) -> void:
	_clock += dt
	_petals.set_shader_parameter("clock",_clock)
	_petals.set_shader_parameter("charge",charge)
	_petals.set_shader_parameter("opened",opened)
	_petals.set_shader_parameter("hit",hit)
	_petals.set_shader_parameter("healed",healed)
	_petals.set_shader_parameter("nectar",dew)
	var brightness := 0.31 + sin(_clock*4.8)*0.07 + 0.29*opened + charge*0.51 + hit*0.51
	var hue := Color(1.0,0.46-0.24*charge,0.07).lerp(Color("8bf7c6"),healed)
	_light.set_shader_parameter("hue",Color(hue.lerp(Color("d2ff48"),dew),brightness*(1.0-0.44*healed)+dew*0.42))
	_halo.position = Vector3(0,lerpf(2.15,1.58,opened)-healed*0.18,lerpf(1.04,0.59,opened))


func _point(closed: Vector3, spread: Vector3, phase: float, color: Color, kind: float) -> void:
	_furled.append(closed)
	_spread_xz.append(Vector2(spread.x,spread.z))
	_height_phase.append(Vector2(spread.y,phase))
	_colors.append(Color(color,kind))


func _stitch(width: int, row := 0, last := -1) -> void:
	var k := _furled.size() - 1
	# Blades and seeds converge to points, so the end rows need only a fan.
	if row == 1:
		_indices.append_array(PackedInt32Array([k-width-1,k,k-1]))
	elif row == last:
		_indices.append_array(PackedInt32Array([k-width-1,k-width,k]))
	else:
		_indices.append_array(PackedInt32Array([k-width-1,k-width,k,k-width-1,k,k-1]))


func _out(angle: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))


func _blade(layer: int, index: int, count: int) -> void:
	var phase := index * 2.4 + layer * 1.56
	var axis := TAU*index/count + layer*0.39 + 0.04*sin(phase)
	var green := layer == 0
	var inner := layer == 2
	var shadow := Color("102b3c") if green else Color("461834")
	var warm := Color("277471") if green else (Color("f46036") if inner else Color("d53255"))
	var rim := Color("b8da77") if green else (Color("fff0a2") if inner else Color("ffb053"))
	var size := 1.0 + 0.067*sin(phase*1.6)
	var high := 0.88 if green else (2.44 if inner else 1.95)
	var reach := 1.92 if green else (1.51 if inner else 2.12)
	var front := smoothstep(-0.58,0.88,cos(axis+0.19))
	# Stagger the three whorls vertically, folding the front low to frame the target.
	var seat := 0.055 if green else (0.32 if inner else 0.17)
	var lift := 0.07 if green else (0.37 if inner else 0.16)
	if not green:
		lift += (1.03 if inner else 0.84)*(1.0-front) + 0.095*sin(phase)
	for row in STEPS+1:
		var t := float(row)/STEPS
		var swell := maxf(sin(PI*t),0.0)
		var end := smoothstep(0.64,1.0,t)
		var turn := axis + (0.28 if green else 0.64)*t*t - 0.08*swell
		var radius := 0.13 + (0.62 if inner else 0.92)*pow(swell,0.79)
		radius += end * (0.12 if inner else 0.5+0.15*sin(phase))
		var y := 0.11 + (high-0.13)*t*size + 0.08*end
		if green:
			radius = 0.15 + 1.08*t + 0.39*swell + 0.1*end*sin(phase)
			y = 0.04 + (high+0.19*sin(phase))*t*t
		var base := shadow.lerp(warm,smoothstep(0.09,0.61,t))
		base = base.lerp(rim,smoothstep(0.59 if inner else 0.68,1.0,t))
		var gap := TAU/count*(0.62+0.04*swell)*pow(swell,0.48)
		var open_gap := gap*(0.69 if green else (0.76 if inner else 0.78))
		for j in ACROSS.size():
			var s: float = ACROSS[j]
			var fold := s*s
			var keel := maxf(0.0,1.0-absf(s)*3.2)
			var roll := (0.17*s - 0.18*fold + 0.033*keel)*swell
			var angle := turn + s*gap
			var closed := _out(angle)*(radius+roll) + UP*(y-0.056*fold*swell)
			var open_angle := axis + t*0.19 + s*open_gap + 0.1*sin(phase)*t*t
			var span := reach*size*t + 0.08 + (0.07*s - 0.08*fold)*swell
			var cup := (0.17*fold - 0.08*s + 0.04*keel)*swell
			var rise := seat + lift*t*t + cup*(0.28 if green else 1.0)
			if not green:
				rise += 0.10*sin(TAU*(t-0.34))*t + 0.052*sin(phase)*end
			var spread := _out(open_angle)*span + UP*rise
			var c := base.darkened((0.3*fold+0.055*sin(phase)-0.1*s)*swell)
			if j == 0 or j == ACROSS.size()-1:
				c = c.lerp(rim,0.74*smoothstep(0.19,0.81,t))
			elif s == 0.0:
				c = c.lerp(rim,0.47*swell)
			elif absf(s) < 0.1:
				c = c.lerp(shadow,0.24*swell)
			_point(closed,spread,phase,c,layer*0.3)
			if j>0 and row>0:
				_stitch(ACROSS.size(),row,STEPS)


func _receptacle() -> void:
	# A fluted socket joins the seed to the flower through both poses.
	const PROFILE := [
		Vector2(0.23,0.02), Vector2(0.41,0.27), Vector2(0.52,0.43),
		Vector2(0.42,0.58), Vector2(0.28,0.74), Vector2(0.06,0.82)
	]
	for row in PROFILE.size():
		var p: Vector2 = PROFILE[row]
		for i in 21:
			var ridge := float(i%2)
			var r := p.x*(1.0-0.09*ridge)
			var point := _out(TAU*i/20.0)*r
			var amber := smoothstep(0.34,0.83,p.y)*(1.0-0.41*ridge)
			var color := Color("5b1b38").lerp(Color("ff9933"),amber)
			_point(point*0.8 + UP*p.y*0.76,point + UP*p.y,0,color,0.85)
			if i>0 and row>0:
				_stitch(21)


func _stamens(pace: Callable) -> void:
	for i in 10:
		if pace.is_valid():
			await pace.call()
		var angle := (i+0.5)*TAU/10 + 0.076*sin(i*3.6)
		var d := _out(angle)
		var across := _out(angle+PI*0.5)
		var height := 1.25 - 0.42*d.z + 0.13*cos(3.8*i)
		var tip := d*(0.78+0.09*sin(2.4*i)) + UP*height
		var bud := d*0.48 + UP*1.23
		var root := d*0.2 + UP*0.19
		# Rounded, flared bases hold the heart. Tubular filaments keep their
		# width at the sides of the flower, even when viewed edge-on.
		for j in 9:
			var t := j/8.0
			var bend := sin(t*PI)
			var spread := root.lerp(tip,t) + bend*(across*0.11 + d*0.08)
			var c := Color("701539").lerp(Color("ffb336"),smoothstep(0.3,0.76,t))
			var radius := 0.018 + 0.11*(1.0-smoothstep(0.21,0.61,t))
			for side in 6:
				var a := TAU*side/5.0
				var offset := (across*cos(a)+d*sin(a))*radius
				_point(root.lerp(bud,t)+offset,spread+offset,0,c,0.85)
				if j>0 and side>0:
					_stitch(6)
		_seed(bud,tip,Vector3(0.071,0.114,0.071),false)


func _seed(closed: Vector3, spread: Vector3, size: Vector3, core: bool) -> void:
	var segments := 24 if core else 6
	var rows := 14 if core else 4
	for row in rows+1:
		var t := float(row)/rows
		var c := Color("812143").lerp(Color("ff9c15"),smoothstep(0.1,0.52,t))
		c = c.lerp(Color("fffcd1"),smoothstep(0.56,0.91,t))
		var swell := maxf(sin(t*PI),0.0)
		for i in segments+1:
			var angle := i*TAU/segments + 0.53*t
			var rib := 0.5+0.5*cos(i*PI*0.5) if core else 0.0
			var width := pow(swell,0.71)*(1.0-0.42*t*t+0.11*rib)
			var p := size*(_out(angle)*width + UP*(2.0*t-1.0))
			var shine := 0.53*rib*rib*swell
			_point(closed+p,spread+p,0,c.lerp(Color("fffcd1"),shine),1.0 if core else 0.85)
			if i>0 and row>0:
				_stitch(segments+1,row,rows)
