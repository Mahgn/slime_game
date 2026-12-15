extends RefCounted
## Detached fragments of cliff. Work in the garden's coordinates so we can
## leave space for the next bank, including bridges that don't exist yet.
const Shore = preload("res://scripts/return/shoreline.gd")
var _rng := RandomNumberGenerator.new()
var _mesh := SurfaceTool.new()
var _banks: Array[PackedVector2Array] = []
var _bounds: Array[Rect2] = []
var _levels := PackedFloat32Array()
var _lanes: Array[Vector4] = []
var _stones := PackedVector3Array()
var _groups := PackedVector2Array()


func _init() -> void:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func fringe(anchor: Vector2, side: Vector2, height: float, key: int, palette: Array, short := false) -> void:
	_rng.seed = key
	var color := Color(palette[_rng.randi()%palette.size()])
	var size := _rng.randf_range(0.17,0.28)
	var drop := _rng.randf_range(0.52,1.05)
	_chip(anchor,height-drop,size,color)
	var drift := side.orthogonal()*(1.0 if _rng.randi()%2 else -1.0)
	for j in _rng.randi_range(1,3):
		var q := anchor+side*_rng.randf_range(0.22,0.71)
		q += drift*_rng.randf_range(-0.15,0.22 if short else 0.96)
		var r := size*_rng.randf_range(0.28,0.63)
		if _spaced(q,r):
			_chip(q,height-drop+_rng.randf_range(-0.57,0.19),r,color)


func bank(rim: PackedVector2Array, level: float) -> void:
	_banks.append(rim)
	_levels.append(level)
	var box := Rect2(rim[0],Vector2.ZERO)
	for p in rim:
		box = box.expand(p)
	_bounds.append(box.grow(1.6))
	# Joints have the same endpoints as an unbroken landing. Reserve the
	# whole approach, including a bridge's bend and the edges of leaf ferries.
	for i in rim.size():
		var line := rim[i]-rim[i-1]
		if is_equal_approx(rim[i].distance_to(rim[i-6]), Shore.HALF_WIDTH*2.0):
			line = rim[i]-rim[i-6]
		elif line.length() < 2.8:
			continue
		var start := rim[i]-line*0.5
		var end := start+line.normalized().orthogonal()*5.4
		_lanes.append(Vector4(start.x,start.y,end.x,end.y))


func channel(a: Vector3,b: Vector3) -> void:
	_lanes.append(Vector4(a.x,a.z,b.x,b.z))


func ridge(p: Vector2, side: Vector2, drop: float, size: float, color: Color) -> void:
	_rng.seed = hash(p)
	_cluster(p,side,0.0,drop,size,color)


func finish(parent: Node3D, palette: Array, clearings: Array[Vector4], pace := Callable()) -> void:
	# The diagonal crossing and the round court meet curved edges.
	for zone in clearings:
		if zone.w > 1.74:
			_lanes.append(Vector4(zone.x,zone.z,zone.x,zone.z))
	for i in _banks.size():
		if pace.is_valid():
			await pace.call()
		_rng.seed = hash(Vector2(parent.global_position.x,parent.global_position.z)+_banks[i][0])
		_scatter(_banks[i],_levels[i],palette)
	if _stones.is_empty():
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/return/chips.gdshader")
	_mesh.set_material(mat)
	var batch := MeshInstance3D.new()
	batch.name = "CliffChips"
	batch.mesh = _mesh.commit()
	batch.extra_cull_margin = 0.1
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)
	parent.masonry[&"chips"] = mat


func _scatter(rim: PackedVector2Array, level: float, palette: Array) -> void:
	var length := 0.0
	for i in rim.size():
		length += rim[i-1].distance_to(rim[i])
	var remaining := ceili(length/_rng.randf_range(8.0,11.0))
	for attempt in 62:
		if remaining <= 0:
			break
		var i := _rng.randi_range(0,rim.size()-1)
		var along := (rim[i]-rim[i-1]).normalized()
		var out := along.orthogonal()
		if attempt < 10 and absf(out.x) < 0.7:
			continue
		var r := _rng.randf_range(0.24,0.54)
		var lip := rim[i-1].lerp(rim[i],_rng.randf_range(0.12,0.88))
		var lead := lip+out*(_rng.randf_range(0.68,1.82)+r)
		var depth := _rng.randf_range(0.2,1.36)+r
		if not _fits(lead,r,depth,true):
			continue
		remaining -= 1
		var stone := Color(palette[_rng.randi()%palette.size()])
		_cluster(lead,out,level,depth,r,stone)


func _cluster(lead: Vector2, out: Vector2, level: float, depth: float, r: float, stone: Color) -> void:
	_groups.append(lead)
	_chip(lead,level-depth,r,stone)
	var drift := out.orthogonal()*(1.0 if _rng.randi()%2 else -1.0)
	for j in _rng.randi_range(3,7):
		var q := lead+drift*_rng.randf_range(-0.88,1.53)+out*_rng.randf_range(-0.56,1.35)
		var size := r*_rng.randf_range(0.19,0.67)
		var drop := maxf(size+0.29,depth+_rng.randf_range(-0.59,1.12))
		if _fits(q,size,drop,false):
			_chip(q,level-drop,size,stone.lerp(Color("638077"),_rng.randf()*0.43))


func _spaced(q: Vector2, r: float) -> bool:
	for other in _stones:
		if q.distance_squared_to(Vector2(other.x,other.y)) < (other.z+r+0.095)**2:
			return false
	return true


func _fits(q: Vector2, r: float, drop: float, first: bool) -> bool:
	if first:
		for other in _groups:
			if other.distance_squared_to(q) < 12.25:
				return false
	if not _spaced(q,r):
		return false
	# Check the footprint and its projection in the gameplay camera.
	var screen := q+Vector2.DOWN*drop*1.28
	for lane in _lanes:
		var a := Vector2(lane.x,lane.y)
		var b := Vector2(lane.z,lane.w)
		if Geometry2D.get_closest_point_to_segment(q,a,b).distance_to(q) < 3.65+r:
			return false
		if Geometry2D.get_closest_point_to_segment(screen,a,b).distance_to(screen) < 3.3+r:
			return false
	for i in _banks.size():
		var rim := _banks[i]
		if _bounds[i].has_point(q):
			if Geometry2D.is_point_in_polygon(q,rim) or Shore.distance_to_edge(q,rim) < 0.62+r:
				return false
		if _bounds[i].has_point(screen) and Geometry2D.is_point_in_polygon(screen,rim):
			return false
	return true


func _chip(q: Vector2, y: float, r: float, stone: Color) -> void:
	_stones.append(Vector3(q.x,q.y,r))
	_mesh.set_uv2(q)
	_mesh.set_uv(Vector2(_rng.randf()*TAU,_rng.randf_range(0.56,1.18)))
	var center := Vector3(q.x,y,q.y)
	var direction := _rng.randf()*TAU
	var axis := Vector3(cos(direction),0,sin(direction))
	var width := _rng.randf_range(0.52,0.94)
	var h := r*_rng.randf_range(1.02,2.1)
	var top := center+axis*r*0.28+Vector3.UP*r*0.63
	var toe := center-axis*r*0.39-Vector3.UP*h
	var rim := PackedVector3Array()
	var heel := PackedVector3Array()
	var count := _rng.randi_range(4,6)
	for i in count:
		var t := TAU*(i+_rng.randf_range(-0.18,0.18))/count
		var offset := (axis*cos(t)+axis.cross(Vector3.UP)*sin(t)*width)*r*_rng.randf_range(0.7,1.0)
		rim.append(center+offset+Vector3.UP*r*(cos(t)*0.34+_rng.randf_range(-0.09,0.18)))
		heel.append(center.lerp(toe,0.58)+offset*_rng.randf_range(0.46,0.87))
	for i in count:
		var face := stone.darkened(_rng.randf()*0.14)
		_tri(top,rim[i-1],rim[i],face.lerp(Color("75938d"),_rng.randf_range(0.22,0.62)))
		_tri(rim[i-1],heel[i-1],heel[i],face.darkened(0.11))
		_tri(rim[i-1],heel[i],rim[i],face)
		_tri(heel[i-1],toe,heel[i],face.darkened(0.27))


func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	_mesh.set_normal((c-a).cross(b-a).normalized())
	_mesh.set_color(color)
	_mesh.add_vertex(a)
	_mesh.add_vertex(b)
	_mesh.add_vertex(c)
