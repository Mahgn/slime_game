extends Node3D
## Live geometry uses the same pausable clock as the jaws. Two small
## surfaces for the whole shot, no persistent emitter over the chapter.
const UP := Vector3.UP
const SIDE := Vector3.RIGHT
const NEAR := Vector3.BACK
var _gel := ImmediateMesh.new()
var _air := ImmediateMesh.new()
var _bead := MeshInstance3D.new()

func build() -> void:
	var gel := ShaderMaterial.new()
	gel.shader = preload("res://shaders/return/whale_bead.gdshader")
	var air := StandardMaterial3D.new()
	air.vertex_color_use_as_albedo = true
	air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	air.cull_mode = BaseMaterial3D.CULL_DISABLED
	air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mesh in [_gel,_air]:
		var surface := MeshInstance3D.new()
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.mesh = mesh
		surface.material_override = gel if mesh==_gel else air
		add_child(surface)
	var ball := SphereMesh.new()
	ball.radius = 0.34
	ball.height = 0.68
	ball.radial_segments = 24
	ball.rings = 12
	_bead.mesh = ball
	_bead.material_override = gel
	_bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bead)

func advance(t: float,start: Vector3,body: Vector3,drop: Vector3,maw: Node3D) -> void:
	_gel.clear_surfaces()
	_air.clear_surfaces()
	_bead.visible = t>6.04 and t<10.35
	if _bead.visible:
		_bead.position = drop
		var amount := smoothstep(6.04,6.38,t)*(1.0-smoothstep(9.73,10.35,t))
		var pull := 0.23*sin(4.0*t)+0.4*exp(-absf(t-6.64)*5.0)
		_bead.scale = Vector3(1.0-pull*0.39,1.0+pull,1.0-pull*0.39)*maxf(0.01,amount)
		_bead.rotation.z = 0.58*cos(3.43*t)
		if t<6.78:
			_thread(body,drop,t)
	if t<=3.35 or t>=14.24:
		return
	_air.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_leaves(t,start,drop)
	if t>6.5 and t<13.96:
		_spray(t,drop)
	if t>4.0 and t<10.82:
		_slipstream(t,maw)
	_air.surface_end()

func _thread(body: Vector3,drop: Vector3,t: float) -> void:
	var axis := (drop-body).normalized()
	var across := axis.cross(NEAR).normalized()
	var back := axis.cross(across)
	var snap := smoothstep(6.38,6.78,t)
	var width := lerpf(0.23,0.015,snap)
	_gel.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for segment in 9:
		for j in 10:
			var a := TAU*j/9.0
			var n := across*cos(a)+back*sin(a)
			for k in 2:
				var s := (segment+k)/9.0
				var radius := width*(1.0+1.93*pow(absf(2.0*s-1.0),3))
				_gel.surface_set_normal(n)
				_gel.surface_add_vertex(body.lerp(drop,s)+n*radius-UP*0.12*sin(PI*s))
	_gel.surface_end()

func _kite(a: Vector3,b: Vector3,w: Vector3,c: Color) -> void:
	var mid := a.lerp(b,0.57)
	_air.surface_set_color(c)
	_air.surface_add_vertex(a)
	_air.surface_add_vertex(mid+w)
	_air.surface_add_vertex(b)
	_air.surface_set_color(c.lightened(0.22))
	_air.surface_add_vertex(b)
	_air.surface_add_vertex(mid-w)
	_air.surface_add_vertex(a)

func _leaves(t: float,start: Vector3,drop: Vector3) -> void:
	var lift := smoothstep(3.35,6.94,t)
	var spin := smoothstep(6.7,9.78,t)
	var fall := smoothstep(10.47,14.24,t)
	var center := (start+UP*2.83*lift).lerp(drop,spin)
	for i in 44:
		var id := float(i)
		var a := id*2.40+t*(1.18+0.38*cos(id))
		var r := 4.0+2.67*sin(id*2.2)+fall*3.6
		var at := center+Vector3(cos(a)*r,(3.0*sin(id*0.69)+1.2*sin(a*2.0))*lift,r*sin(a))
		var span := 0.17+0.073*sin(id)
		var blade := Vector3(-sin(a),0.72*cos(a*3.0),cos(a))*span
		var wing := Vector3(cos(a),sin(6*t+id),sin(a))*span*0.47
		var c := Color("ffaf48") if i%3==0 else Color("59c4a4")
		c.a = 0.91*lift*(1.0-fall)
		_kite(at-blade,at+blade,wing,c)

func _spray(t: float,drop: Vector3) -> void:
	for i in 17:
		var s := fmod((t-6.5)*1.58+i*0.381,1.0)
		var a := 2.4*i+1.83*t
		var rising := smoothstep(7.5,8.52,t)*(1.0-smoothstep(9.49,10.96,t))
		var dir := Vector3(cos(a),1.0-2.0*rising,sin(a))
		var p := drop+dir*s*Vector3(0.96,1.77,0.6)
		var width := 0.074*(1.0-s)
		var alpha := smoothstep(6.5,6.83,t)*(1.0-smoothstep(13.45,13.96,t))
		_kite(p-UP*width*1.6,p+UP*width*1.6,SIDE*width,Color(0.67,1,0.84,alpha))

func _slipstream(t: float,maw: Node3D) -> void:
	for i in 18:
		var angle := 2.4*i
		var s := fmod(t*1.26+0.382*i,1.0)
		var fade := smoothstep(4.0,5.6,t)*(1.0-smoothstep(9.63,10.82,t))
		var edge := Vector3(0.0,1.62*cos(angle),2.32*sin(angle))
		var p := maw.transform*(edge*(1.0+0.18*sin(PI*s))+SIDE*(3.52-9.0*s))
		var streak := maw.basis.x*(0.62+0.44*sin(PI*s))
		_kite(p-streak,p+streak,UP*0.021,Color(0.78,1,1,0.45*sin(PI*s)*fade))
