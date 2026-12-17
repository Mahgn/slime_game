extends Node3D
## An edible berry seated in a flower. Only the berry travels with the pull.
const UP := Vector3.UP
const CENTER := Vector3(0,0.56,0)
const LEAF := [Color("142f48"),Color("197467"),Color("9ae88c")]
const PETAL := [Color("4a213f"),Color("d05263"),Color("fff1c1")]
const HONEY := Color("ffac39")
static var _rosette_mesh: ArrayMesh
static var _berry_mesh: ArrayMesh
static var _beads_mesh: ArrayMesh
static var _pool_mesh: ArrayMesh
var _cup: MeshInstance3D
var _fruit: MeshInstance3D
var _glow: ShaderMaterial
var _phase: float
var _clock := 0.0
var _burst := -INF
var _nectar: MeshInstance3D


func build(game) -> void:
	if not _rosette_mesh:
		_rosette_mesh = _rosette()
		_berry_mesh = _berry()
		_beads_mesh = _honey(false)
		_pool_mesh = _honey(true)
	_phase = position.x*2.7+position.z*1.41
	var shade: MeshInstance3D = game._shade(1.67)
	shade.reparent(self,false)
	shade.position = UP*0.024
	_cup = MeshInstance3D.new()
	_cup.mesh = _rosette_mesh
	_cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cup)
	_fruit = MeshInstance3D.new()
	_fruit.mesh = _berry_mesh
	_fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fruit)
	var halo: MeshInstance3D = game.world.halo(Vector3.ZERO,HONEY,1.94)
	halo.reparent(_fruit,false)
	_glow = halo.mesh.material
	tick(0.0,1.0,Vector3.ZERO)


func tick(clock: float, ripeness: float, pull: Vector3) -> void:
	_clock = clock
	var amount := clampf(ripeness,0.0,1.0)
	var sway := sin(2.42*clock+_phase)
	var pulse := sin(3.49*clock+_phase*0.7)
	_cup.rotation = Vector3(0.03*pulse,_phase,0.064*sway)
	_cup.scale.y = 0.72+0.28*amount
	_fruit.visible = amount>0.0
	if _nectar:
		if _fruit.visible:
			_burst = -INF
		var age := clock-_burst
		_nectar.visible = age<3.2
		if _nectar.visible:
			var fill := 1.0-smoothstep(1.35,3.2,age)
			var spread := (0.65+0.35*smoothstep(0.0,0.16,age))*sqrt(fill)
			_nectar.basis = _cup.basis.scaled_local(Vector3(spread,fill,spread))
			_nectar.position = UP*0.15*(1.0-fill)
	if not _fruit.visible:
		return
	var seated := 1.0-smoothstep(0.0,0.24,pull.length())
	_fruit.position = CENTER.lerp(_cup.basis*CENTER,seated)+pull
	_fruit.rotation = Vector3(0,0.11*sway,0)
	_fruit.scale = Vector3(1.0,1.0+0.027*pulse,1.0)*sqrt(amount)
	_glow.set_shader_parameter("hue",Color(HONEY,(0.47+0.084*pulse)*amount))


# Only a threatened or burst berry needs this extra draw. A picked flower
# stays empty. Both effects use the same clock as the wind in the leaves.
func _show_honey(mesh: ArrayMesh) -> void:
	if not _nectar:
		_nectar = MeshInstance3D.new()
		_nectar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_nectar)
	if _nectar.mesh!=mesh:
		_nectar.mesh = mesh
	_nectar.show()


func warn(direction: Vector3, strength: float) -> void:
	if not _fruit.visible or strength<=0.0 or direction.is_zero_approx():
		return
	direction = direction.normalized()
	var pressure := smoothstep(0.0,0.84,strength)
	var shake := sin(21.0*_clock+_phase)
	var lean := (0.15+0.17*shake)*pressure
	var axis := UP.cross(direction)
	_cup.rotate(axis,lean*0.65)
	_fruit.rotate(axis,lean)
	_fruit.position += direction*(0.52*lean)+UP*(0.055+0.048*shake)*pressure
	_fruit.scale *= Vector3(1.0+0.12*pressure,1.0-0.085*shake*pressure,1.0+0.12*pressure)
	_glow.set_shader_parameter("hue",Color(HONEY,0.47+pressure*(0.44+0.09*shake)))
	_show_honey(_beads_mesh)
	_nectar.position = _fruit.position
	_nectar.basis = _fruit.basis.scaled_local(Vector3.ONE*(0.61+pressure*(0.42+0.04*shake)))


func rupture() -> void:
	_burst = _clock
	_show_honey(_pool_mesh)


# Beads swell out of the skin. After a hit the nectar sits inside the
# collapsed corolla and runs along the folds of a few petals.
func _honey(pool: bool) -> ArrayMesh:
	var skin := PodMesh.new()
	if pool:
		_drop(skin,Vector3(0,0.32,0),Vector3(0.263,0.089,0.263))
		for i in [0,2,3,5]:
			var ray := Vector3.RIGHT.rotated(UP,0.33+TAU*i/6.0)
			var tip := ray*0.42+ray.cross(UP)*0.084+UP*(0.43+0.063*sin(i*3.4))
			_drop(skin,tip,Vector3(0.078,0.124,0.078))
			_drop(skin,tip*0.73+UP*0.076,Vector3(0.106,0.056,0.106))
	else:
		for i in 5:
			var ray := Vector3.RIGHT.rotated(UP,TAU*i/5.0)
			_drop(skin,ray*0.298+UP*(0.08+0.105*sin(i*2.7)),Vector3(0.067,0.107,0.067))
	return skin.finish()


func _drop(skin: PodMesh, center: Vector3, radii: Vector3) -> void:
	for row in 9:
		var v := PI*(row/8.0-0.5)
		for col in 13:
			var a := TAU*col/12.0
			var n := Vector3(cos(a)*cos(v),sin(v),sin(a)*cos(v))
			var sun := n.dot(Vector3(-0.43,0.88,0.2))
			var tint := Color("bd4815").lerp(Color("ffbf16"),smoothstep(-0.72,0.13,sun))
			tint = tint.lerp(Color("fffee0"),smoothstep(0.48,0.91,sun))
			skin.point(center+n*radii,tint,row,col,13)


# The hollow socket and its stem remain visible after picking.
func _rosette() -> ArrayMesh:
	var skin := PodMesh.new()
	const STEM := [Vector2(0.095,0),Vector2(0.064,0.17),Vector2(0.15,0.27),
			Vector2(0.115,0.29),Vector2(0.0,0.245)]
	const TINT := [Color("17354a"),Color("449661"),Color("ce6258"),Color("882649"),Color("361d3b")]
	for row in STEM.size():
		for col in 13:
			var ray := Vector3.RIGHT.rotated(UP,TAU*col/12)
			skin.point(ray*STEM[row].x+UP*STEM[row].y,TINT[row],row,col,13)
	for i in 7:
		_blade(skin,TAU*i/7,0.68+0.105*cos(2.8*i),0.17,0.082,0.127+0.042*sin(i*2.4),0.073,LEAF)
	for i in 6:
		_blade(skin,TAU*i/6+0.33,0.449,0.165,0.232,0.44+0.063*sin(i*3.4),-0.045,PETAL)
	return skin.finish()


func _blade(skin: PodMesh, angle: float, reach: float, width: float, base: float,
		height: float, arch: float, colors: Array) -> void:
	const CROSS := [-1.0,-0.83,-0.1,0.0,0.1,0.83,1.0]
	const LIGHT := [0.09,-0.08,-0.02,0.28,-0.15,-0.25,0.03]
	var ray := Vector3.RIGHT.rotated(UP,angle)
	var side := ray.cross(UP)
	for row in 9:
		var t := row/8.0
		var bow := sin(PI*t)
		var spine := ray*reach*t+UP*(lerpf(base,height,t)+arch*bow)+side*0.094*t*t
		var hue: Color = colors[0].lerp(colors[1],smoothstep(0.18,0.67,t))
		hue = hue.lerp(colors[2],smoothstep(0.58,1.0,t))
		for col in CROSS.size():
			var u: float = CROSS[col]
			var p := spine+(side*u+UP*(0.39*u*u-0.14*absf(u)))*width*bow
			skin.point(p,hue.lightened(LIGHT[col]*bow),row,col,CROSS.size())


# A broad shoulder and a dimple at the crown. Seeds follow the same skin.
func _peel(a: float, v: float) -> Vector3:
	var y := sin(v)
	var radius := 0.293*cos(v)*(1.0+0.20*y+0.028*cos(5.0*a))
	return Vector3(sin(a)*radius,0.29*y-0.046*pow(maxf(y,0.0),14),cos(a)*radius)


func _berry() -> ArrayMesh:
	var skin := PodMesh.new()
	var key := Vector3(-0.4,0.88,0.24).normalized()
	for row in 19:
		var v := PI*(row/18.0-0.5)
		for col in 33:
			var a := TAU*col/32
			var p := _peel(a,v)
			var n := p.normalized()
			var sun := n.dot(key)
			var tint := Color("951d42").lerp(Color("ff641c"),smoothstep(-0.55,0.43,sun))
			tint = tint.lerp(Color("ffcf39"),smoothstep(0.31,0.89,sun))
			tint = tint.lerp(Color("fffbd3"),pow(maxf(sun,0.0),52))
			skin.point(p,tint,row,col,33)
	for i in 9:
		_seed(skin,TAU*i/9.0,0.22+0.045*sin(i*2.4))
	for i in 6:
		_seed(skin,TAU*(i+0.39)/6.0,0.79+0.042*sin(i*2.6))
	return skin.finish()


func _seed(skin: PodMesh, a: float, v: float) -> void:
	const SIZE := [0.0,0.67,1.0]
	const PIP := [Color("fffed1"),Color("ffe678"),Color("b3351d")]
	for row in SIZE.size():
		for col in 11:
			var theta := TAU*col/10
			var u := cos(theta)*0.087*(1.0-0.4*sin(theta))
			var p := _peel(a+u*SIZE[row],v+0.136*sin(theta)*SIZE[row])
			skin.point(p*(1.036-0.014*row),PIP[row],row,col,11)


class PodMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func point(p: Vector3, color: Color, row: int, col: int, width: int) -> void:
		var k := points.size()
		points.append(p)
		colors.append(color)
		if row and col:
			indices.append_array([k-width-1,k-width,k,k-width-1,k,k-1])

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,mat)
		return mesh
