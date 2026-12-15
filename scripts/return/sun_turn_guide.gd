extends MeshInstance3D
## A short arc follows the dial clockwise. The dotted extension shows its
## next output, even on an unlit dial. Only real light can open a bud.
const INK := Color("103a55")
const MINT := Color("79ffed")
const PEARL := Color("effffc")
const RADIUS := 1.01
const UP := Vector3.UP
var mirror := -1
var direction := -1
var _surface := ImmediateMesh.new()
var _enamel := StandardMaterial3D.new()


func _init() -> void:
	mesh = _surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_enamel.vertex_color_use_as_albedo = true
	_enamel.vertex_color_is_srgb = true
	_enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	hide()


func draw_turn(index: int, next: int, end: StaticBody3D, split: bool, opposite: StaticBody3D) -> void:
	mirror = index
	direction = next
	_surface.clear_surfaces()
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_enamel)
	var axis := Vector3.FORWARD.rotated(UP,-PI*0.5*next)
	_path(axis,end)
	if split:
		_path(-axis,opposite)
	_surface.surface_end()


func _path(axis: Vector3,end: StaticBody3D) -> void:
	var center := UP*0.15
	var previous := axis.rotated(UP,1.56)
	for i in range(1,21):
		var t := i/20.0
		var radial := axis.rotated(UP,lerpf(1.56,0.31,t))
		var from := center+previous*RADIUS
		var to := center+radial*RADIUS
		for side: int in [-1,1]:
			var edge := previous*side*lerpf(0.018,0.083,t-0.05)
			var tip := radial*side*lerpf(0.018,0.083,t)
			_triangle(from,from+edge,to,MINT,INK,MINT)
			_triangle(to,from+edge,to+tip,MINT,INK,INK)
		previous = radial
	var shoulder := center+previous*RADIUS
	var point := center+axis*RADIUS
	for side: int in [-1,1]:
		_triangle(shoulder,shoulder+previous*0.21*side,point,PEARL,INK,MINT)

	var length := 2.85
	if end:
		length = (end.position-position).slide(UP).length()-0.63
	var n := maxi(2,roundi((length-RADIUS)/0.42))
	var flank := axis.cross(UP)
	for i in range(1,n+1):
		var t := i/float(n)
		var at := center+axis*lerpf(RADIUS,length,t)
		var size := 0.095 if end else lerpf(0.1,0.034,t)
		for side: int in [-1,1]:
			var edge := at+flank*side*size
			_triangle(at-axis*size,edge,at,INK,INK,PEARL)
			_triangle(at+axis*size*1.6,at,edge,MINT,PEARL,INK)


func _triangle(a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	_surface.surface_set_color(ca)
	_surface.surface_add_vertex(a)
	_surface.surface_set_color(cb)
	_surface.surface_add_vertex(b)
	_surface.surface_set_color(cc)
	_surface.surface_add_vertex(c)
