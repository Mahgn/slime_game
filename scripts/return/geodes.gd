extends RefCounted
## A single opaque mesh per bank. Each growth has a fixed foot, an
## oblique fracture and a small terminal plane cut across the long facets.
const QUARTZ := preload("res://shaders/return/geode.gdshader")
const UP := Vector3.UP
var _faces := SurfaceTool.new()
var _motes := SurfaceTool.new()
var _cut := RandomNumberGenerator.new()
var _origin: Vector2
var _foot: Vector3
var _height: float


func _init() -> void:
	_faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_motes.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish(parent: Node3D, materials: Dictionary, bank: int) -> void:
	# The whole garden still updates just one pair of wind and focus uniforms.
	if not materials.has(&"geodes"):
		var stone := ShaderMaterial.new()
		stone.shader = QUARTZ
		materials[&"geodes"] = stone
		var glint := ShaderMaterial.new()
		glint.shader = preload("res://shaders/return/geode_motes.gdshader")
		materials[&"glints"] = glint
	_batch(parent, "Geodes%d" % bank, _faces, materials[&"geodes"])
	_batch(parent, "Glints%d" % bank, _motes, materials[&"glints"])


func _batch(parent: Node3D, label: String, st: SurfaceTool, mat: ShaderMaterial) -> void:
	st.set_material(mat)
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = st.commit()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if st == _motes:
		mesh.extra_cull_margin = 1.8
	parent.add_child(mesh)


func cluster(p: Vector3, height: float, layout: RandomNumberGenerator, narrow: bool) -> void:
	_origin = Vector2(p.x,p.z)
	_cut.seed = hash(_origin)
	var tint := _cut.randf_range(0.18,0.82)
	var span := 0.56 if narrow else 1.0
	# Keep layout draws independent of fracture detail and small inclusions.
	var azimuth := layout.randf()*TAU
	var width := minf(0.61,height*0.234)*layout.randf_range(0.87,1.14)
	var lead := Vector3.RIGHT.rotated(UP,azimuth)
	_shard(p,lead*span*height*0.115,height,width,tint)
	for i in 6:
		var angle := azimuth+2.55+i*2.4+layout.randf_range(-0.37,0.37)
		var ray := Vector3.RIGHT.rotated(UP,angle)
		var distance := layout.randf_range(0.23,0.40)
		var h := height*layout.randf_range(0.39,0.78)*(1.0-i*0.097)
		var w := minf(width*0.78,h*0.29)*layout.randf_range(0.68,1.12)
		var reach := minf(1.05,h*_cut.randf_range(0.24,0.6))
		if narrow:
			reach = minf(reach,0.34)
			w *= 0.78
		_shard(p+ray*distance*span,ray*reach*span,h,w,_mix(tint))

	# Uneven ribbons of small druzy crystals along two sides of the matrix.
	for side in 2:
		var angle := azimuth+side*2.83
		for i in _cut.randi_range(4,8):
			angle += _cut.randf_range(0.13,0.44)
			var ray := Vector3.RIGHT.rotated(UP,angle)
			var base := p+ray*span*_cut.randf_range(0.49,0.8)
			var h := _cut.randf_range(0.15,0.52)
			_shard(base,ray*h*0.51*span,h,h*_cut.randf_range(0.26,0.49),_mix(tint))

	_motes.set_uv2(_origin)
	for i in ceili(2.4*height):
		var angle := azimuth+i*2.4
		var offset := Vector3.RIGHT.rotated(UP,angle)*_cut.randf_range(0.42,1.26)
		var pos := p+offset+UP*_cut.randf_range(0.12,height*0.91)
		_motes.set_color(Color(_cut.randf(),tint,_cut.randf(),_cut.randf()))
		for uv in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
			_motes.set_uv(uv)
			_motes.add_vertex(pos)


func _mix(tint: float) -> float:
	return clampf(tint+_cut.randf_range(-0.41,0.41),0.0,1.0)


func _shard(base: Vector3, lean: Vector3, h: float, w: float, tint: float) -> void:
	_foot = base-UP*0.064
	_height = h+0.064
	var sides := _cut.randi_range(5,7)
	var phase := _cut.randf()*TAU
	var seed := _cut.randf()
	var split := Vector3.RIGHT.rotated(UP,phase)
	var axis := lean+UP*_height
	var crown := _foot+axis
	var end_width := _cut.randf_range(0.08,0.68)
	var bevel := _cut.randf_range(0.22,0.69)*(1.0-end_width)
	var waist := _cut.randf_range(0.21,0.38)
	var shoulder := 1.0-minf(0.45,w/h*(1.68-end_width))
	var taper := _cut.randf_range(0.62,1.07)
	var rings := [PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	for i in sides:
		var a := phase+TAU*(i+_cut.randf_range(-0.15,0.15))/sides
		var ray := Vector3.RIGHT.rotated(UP,a)*w*_cut.randf_range(0.87,1.14)
		var slant := ray.dot(split)
		rings[0].append(_foot+ray*0.76)
		rings[1].append(_foot+axis*waist+ray+UP*slant*0.25)
		rings[2].append(_foot+axis*shoulder+ray*taper+UP*slant*0.46)
		rings[3].append(crown+split*bevel*w*taper+(ray+UP*slant*0.73)*end_width*taper)
	_faces.set_uv2(_origin)
	for i in sides:
		for level in 3:
			var bottom: PackedVector3Array = rings[level]
			var top: PackedVector3Array = rings[level+1]
			var a := bottom[i-1]
			var b := bottom[i]
			var c := top[i]
			var d := top[i-1]
			var facet := _color(a,b,c,tint,seed)
			_faces.set_color(facet)
			_point(a,0.0)
			_point(b,1.0)
			_point(c,1.0)
			_faces.set_color(facet.lerp(_color(a,c,d,tint,seed),0.62))
			_point(a,0.0)
			_point(c,1.0)
			_point(d,0.0)
	var cap: PackedVector3Array = rings[3]
	_faces.set_color(_color(cap[0],cap[1],cap[2],tint,seed))
	for i in range(2,sides):
		_point(cap[0],0.5)
		_point(cap[i-1],0.5)
		_point(cap[i],0.5)


func _color(a: Vector3, b: Vector3, c: Vector3, tint: float, seed: float) -> Color:
	var normal := (b-a).cross(c-a).normalized()
	var light := 0.5+0.5*normal.dot(Vector3(-0.77,0.58,0.25))
	return Color(light,tint,seed,minf(1.0,_height*0.39))


func _point(p: Vector3, u: float) -> void:
	_faces.set_uv(Vector2(u,(p.y-_foot.y)/_height))
	_faces.add_vertex(p)
