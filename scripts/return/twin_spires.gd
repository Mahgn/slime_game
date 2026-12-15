extends MeshInstance3D
## A pair of veins cut into each landing. UV.x follows the current and UV.y
## runs across the cut. UV2 identifies its wing and the part of the circuit.
const FORK := 0
const RIM := 1
const RETURN := 2
const FEED := 3
const UPPER := 5
const STEPS := 14
const WIDTH := 0.39
const CURRENT := preload("res://shaders/return/twin_current.gdshader")
var _stone := SurfaceTool.new()
var _vertices := 0
var _flow := ShaderMaterial.new()
var _light := Vector2.ZERO
var _gems: Array[MeshInstance3D] = []
var _glows: Array[MeshInstance3D] = []
var _roots: Array[Vector3] = []


func _init() -> void:
	name = "TwinSpires"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flow.shader = CURRENT
	_flow.set_shader_parameter("sources",Vector4.ZERO)
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stone.set_material(_flow)


func lantern(garden, crown: Vector3, hue: Color) -> void:
	var gem: MeshInstance3D = garden._gem(self,crown,Vector3.ONE,hue)
	_gems.append(gem)
	_roots.append(crown)
	# A closed bud sits inside the prongs. Its two side facets rise with it.
	for side in [-1,1]:
		var ray := Vector3(side*0.42,-0.18,0)
		var petal: MeshInstance3D = garden._gem(gem,ray,Vector3(0.135,0.28,0.15),hue)
		petal.rotation.z = -side*0.78
	var glow: MeshInstance3D = garden.halo(crown,Color(hue,0),4.6)
	_glows.append(glow)


func carve(side: int, fork: Vector3, hub: Vector3, targets: Array[Vector3]) -> void:
	for foot: Vector3 in [fork,hub]:
		var part := FORK if foot==fork else UPPER
		var edge := Vector3(side*8.95,0,foot.z+(4.36 if part==FORK else 5.0))
		_curve(side,part,edge,edge+Vector3(-3.9*side,0,0),
			foot+Vector3(2.8*side,0,1.1),foot,0,0.5)
		if part==FORK:
			_curve(side,part,foot,foot+Vector3(-2.2*side,0,-0.3),
				Vector3(side*1.15,0,-30.6),Vector3(side*0.03,0,-33.67),0.5,1.0)
		else:
			_curve(side,part,foot,foot+Vector3(-2.8*side,0,0.95),
				Vector3(side*4.76,0,-52),Vector3(side*1.65,0,-52),0.5,1.0)
	# The two coloured halves sit outside the shell that catches lightning.
	for i in STEPS+1:
		var t := float(i)/STEPS
		var angle := lerpf(-1.48,1.48,t)
		var radial := Vector3(cos(angle)*side,0,sin(angle))
		_section(side,RIM,t,Vector3(0,0,-52)+radial*1.65,radial,i==0)
	# With just one wing, the only way to the other is back down the spine.
	_curve(side,RETURN,Vector3(side*0.15,0,-50.35),Vector3(side*1.26,0,-48.3),
		Vector3(side*0.32,0,-45.5),Vector3(side*0.29,0,-43.65))
	for i in 2:
		var start := targets[i]
		var end := Vector3(side*17.67,0,-52)
		_curve(side,FEED+i,start,start+Vector3(-side*2.7,0,0),
			end+Vector3(side*2.1,0,0),end)


func _curve(side: int, part: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		from := 0.0, to := 1.0) -> void:
	for i in STEPS+1:
		var t := float(i)/STEPS
		var point := a.bezier_interpolate(b,c,d,t)
		var cross := a.bezier_derivative(b,c,d,t).cross(Vector3.UP).normalized()
		_section(side,part,lerpf(from,to,t),point,cross,i==0)


func _section(side: int, part: int, t: float, point: Vector3, cross: Vector3, first: bool) -> void:
	var start := _vertices
	_vertices += 2
	_stone.set_uv2(Vector2(side,part))
	for edge in [-1,1]:
		_stone.set_uv(Vector2(t,edge))
		_stone.add_vertex(point+Vector3.UP*0.048+cross*(edge*WIDTH))
	if first:
		return
	for index in [-2,-1,0,0,-1,1]:
		_stone.add_index(start+index)


func finish() -> void:
	mesh = _stone.commit()
	_stone = null
	_pose(0.0)


func set_sources(west_a: bool, west_b: bool, east_a: bool, east_b: bool) -> void:
	_flow.set_shader_parameter("sources",Vector4(float(west_a),float(west_b),float(east_a),float(east_b)))


func advance(dt: float, clock: float, p: Vector3, powered: Array) -> void:
	for wing in 2:
		if powered[wing]:
			_light[wing] = minf(1.0,_light[wing]+dt*1.6)
	_flow.set_shader_parameter("charge",_light)
	_flow.set_shader_parameter("phase",clock)
	# Standing by a sleeping socket or an unfinished crossing wakes the trail.
	var distance := minf(p.distance_to(Vector3(0,0,-52)),p.distance_to(Vector3(0,0,-32)))
	_flow.set_shader_parameter("call",1.0-smoothstep(1.8,5.6,distance))
	_pose(clock)


func _pose(clock: float) -> void:
	for i in _gems.size():
		var gem := _gems[i]
		var glow := _glows[i]
		var strength := smoothstep(0,1,_light[i/2])
		var beat := sin(clock*2.7+i*0.8)
		gem.position = _roots[i]+Vector3.UP*(0.2+strength*(0.78+beat*0.06))
		gem.scale = Vector3(0.54,0.72,0.54).lerp(Vector3(0.95,1.31,0.95),strength)
		gem.rotation.y = 0.35*sin(clock*1.4+i)
		glow.visible = strength>0
		if glow.visible:
			glow.position = gem.position
			var hue := Color("ffac36") if i<2 else Color("b580ff")
			glow.get_active_material(0).set_shader_parameter("hue",Color(hue,strength*(1.0+beat*0.17)))
