extends Node3D
## Flat, clipped stone terraces. Collision and paving share the same perimeter.
const Shore = preload("res://scripts/return/shoreline.gd")
const Chips = preload("res://scripts/return/chips.gd")
const UP := Vector3.UP
const Garden = preload("res://scripts/return/garden.gd")
const Springs = preload("res://scripts/return/springs.gd")
const SKY = preload("res://shaders/return/sky.gdshader")
const WATER = preload("res://shaders/return/water.gdshader")
const HALO = preload("res://shaders/return/halo.gdshader")
const MOSS = ["3c6656","4f7455","365d54","526947"]
const ROCK = ["334557","415268","435969","304356","375767"]
const STONE = ["948e7d","a69e8f","788382","948d83","999782"]
const LIGHT_ORIGIN := Vector2(-9,-12)
const LIGHT_SIZE := 26.0
const LIGHT_RES := 312

var rng := RandomNumberGenerator.new()
var cut := RandomNumberGenerator.new()
# Fill the final buffers during the paced build. SurfaceTool.commit used to
# repack every vertex of a whole bank on the frame that finished it.
class StoneBatch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func vertex(point: Vector3, normal: Vector3, color: Color) -> void:
		points.append(point)
		normals.append(normal)
		colors.append(color)

	func arrays() -> Array:
		var result := []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = points
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_COLOR] = colors
		return result

	func upload() -> ArrayMesh:
		var surface := ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		points = PackedVector3Array()
		normals = PackedVector3Array()
		colors = PackedColorArray()
		return surface

var geo := StoneBatch.new()
var _edge_cells: Dictionary[Vector2i,StoneBatch] = {}
var _group_edges := false
var glow := StoneBatch.new()
var garden := Garden.new()
var water := ShaderMaterial.new()
var sky := ShaderMaterial.new()
var sunheart: Node3D
var arch_glow: MeshInstance3D
var motes := MultiMeshInstance3D.new()
var clock := 0.0
var sky_source: Node3D
var stone := ShaderMaterial.new()
var veil := ShaderMaterial.new()
var resin := ShaderMaterial.new()
var masonry := {}
var contact_map: Image
var light_corner := LIGHT_ORIGIN
var light_span := LIGHT_SIZE
var shared_sky := false

var spring_sites := Springs.SITES
var tapered := false
var bank_rims: Array[PackedVector2Array] = []
var _chips: Chips
var scatter_grass := true
var _clearings: Array[Vector4] = []
var _edging: Array[Callable] = []

# A deadline of zero builds synchronously (title, first gardens, isolated tests).
# Only the next region adopts the route's frame budget. Pausing or removing the
# route stops the pump without leaving a timer or a thread behind.
signal continue_build
var build_deadline := 0

func _pace() -> void:
	if build_deadline and Time.get_ticks_usec() >= build_deadline:
		await continue_build

func build(crossing := false, shared := false) -> void:
	contact_map = Image.create(LIGHT_RES,LIGHT_RES,false,Image.FORMAT_RG8)
	garden.streaming = build_deadline != 0
	_chips = Chips.new()
	rng.seed = 1917
	cut.seed = 5773
	resin.shader = preload("res://shaders/return/resin.gdshader")
	add_child(garden)
	add_child(motes)
	tapered = crossing
	shared_sky = shared
	if shared_sky:
		water.shader = WATER
	else:
		add_to_group(&"garden_sky")
		_lighting()
	if crossing:
		spring_sites = Springs.SITES.slice(2)
		if not shared_sky:
			sky.set_shader_parameter("evening",1.0)
		_lily_garden()
	else:
		await _first_garden()
	# Plants come last, once the entrances and all prop footprints are known.
	# One region-wide mesh keeps every distant moss cushion in the camera
	# and shadow passes. Partition only deferred stonework, in generation order.
	var main_geo := geo
	_group_edges = bank_rims.size() > 3
	for place in _edging:
		await _pace()
		await place.call()
	_edging.clear()
	_group_edges = false
	geo = main_geo
	for batch in _edge_cells.values():
		if batch != main_geo:
			await _pace()
			_finish(batch, false)
	_edge_cells.clear()
	await _pace()
	await _chips.finish(self,ROCK,_clearings,_pace)
	_chips = null
	_clearings.clear()
	await _pace()
	_finish(geo, false)
	await _pace()
	_finish(glow, true)
	stone.set_shader_parameter("light_origin",light_corner)
	stone.set_shader_parameter("light_size",light_span)
	stone.set_shader_parameter("contacts",ImageTexture.create_from_image(contact_map))
	contact_map = null
	await _pace()
	await garden.finish(_pace)
	await _pace()
	_seeds()
	await _pace()

func _lily_garden() -> void:
	# Two clear takeoffs, a clearing for the beetle and a tucked-away arch.
	_island(-3.4,4.35,0,7.3,6.6, Shore.REEDS)
	_island(10.6,3.9,0,10.0,8.6, Shore.REEF)
	_island(11.45,-12.5,0,9.3,6.2, Shore.SANCTUARY)
	_arch(Vector3(11.45,0,-13.7))
	_tree(Vector3(-5.65,0,2.1),1.08,false)
	_tree(Vector3(-5.98,0,6.2),0.64)
	_tree(Vector3(6.83,0,1.85),0.77)
	_tree(Vector3(14.86,0,5.25),1.08,false)
	# Turn the long branches towards the banks, away from the sun in the arch.
	_tree(Vector3(7.82,0,-13.9),1.14,false,1.27)
	_tree(Vector3(14.9,0,-14.2),1.08,true,-1.1)
	_tower(Vector3(-1.65,0,1.68),1.66)
	_tower(Vector3(7.76,0,7.13),1.11)
	_tower(Vector3(13.68,0,0.42),2.18)
	_tower(Vector3(8.47,0,-10.51),1.18)
	# Follow the reeds around the pool, leaving the two takeoffs open.
	_lamp(Vector3(-0.61,0,5.98))
	_lamp(Vector3(8.24,0,2.64))
	_lamp(Vector3(12.22,0,0.58))
	_lamp(Vector3(13.91,0,-10.36))
	_lamp(Vector3(14.98,0,-11.23))
	_arrow(Vector3(-0.87,0.036,4.3),Vector3.RIGHT)
	_arrow(Vector3(10.15,0.036,0.74),Vector3.FORWARD)
	# Reeds in the turn before the jump, out of the landing lane.
	_tuft(Vector3(9.69,0,2.91),0.57,false)
	_tuft(Vector3(9.57,0,2.52),0.92,true)
	_tuft(Vector3(9.27,0,2.12),0.68,false)
	_spring(2)
	_spring(3)

func _first_garden() -> void:
	# Southwest lookout, southern crossing and the beetle's clearing.
	_reserve(Vector3(-2,2.9,-9.7),1.81)
	_reserve(Vector3(6.08,0,4.3),1.95)
	_reserve(Vector3(10.6,0,-0.75),1.92)
	_island(-2.2, 4.35, 0, 8.8, 6.6, Shore.LOOKOUT)
	_bridge(3.95, 4.3, 0, 3.4, Vector2.RIGHT)
	_island(10.6, 3.9, 0, 10.0, 8.6, Shore.CLEARING)
	_bridge(10.6, -1.85, 0, 2.95, Vector2.UP)
	# Across two clear ledges back to the place seen at the start.
	_island(10.6, -7.65, 1.36, 8.7, 5.9, Shore.LEDGE)
	_bridge(5.83, -6.68, 1.36, 1.1, Vector2.LEFT)
	_island(-1.0, -5.0, 2.90, 10.0, 9.40, Shore.ARCH)
	# Fragments just below the projecting roots of the two red maples.
	_chips.ridge(Vector2(-8.49,3.54),Vector2.LEFT,0.63,0.53,Color(ROCK[2]))
	_chips.ridge(Vector2(-7.73,6.12),Vector2.LEFT,0.98,0.42,Color(ROCK[1]))
	_chips.ridge(Vector2(17.91,2.52),Vector2.RIGHT,0.79,0.5,Color(ROCK[3]))
	_chips.ridge(Vector2(17.18,5.87),Vector2.RIGHT,0.61,0.57,Color(ROCK[4]))
	_arch(Vector3(-2,2.9,-4.75))
	_tower(Vector3(-5.1,2.9,-4.45),1.75,false,0.74)
	_tower(Vector3(2.6,2.90,-2.62), 1.15)
	_tower(Vector3(14.55,0,2.12), 1.75)
	_tower(Vector3(7.92,0,0.42), 1.15)
	_tower(Vector3(13.45,1.36,-9.54), 2.05)
	_tree(Vector3(-5.48,0,3.2),1.04)
	_tree(Vector3(-4.46,2.9,-6.84),1.19,false)
	_tree(Vector3(2.26,2.9,-7.82),0.97)
	_tree(Vector3(13.88,0,0.98),0.96,false)
	_tree(Vector3(14.7,0,6.42),0.76)
	_tree(Vector3(8.13,1.36,-10.04),0.82)
	# A lone guide by the first step, then pockets of light by the maple,
	# the broken column and the lip of the waterfall.
	_lamp(Vector3(1.82,0,5.63))
	_lamp(Vector3(-5.96,0,4.76))
	_lamp(Vector3(7.18,0,2.41))
	_lamp(Vector3(12.63,0,0.96))
	_lamp(Vector3(9.34,1.36,-5.33))
	_lamp(Vector3(3.28,2.9,-5.15))
	_arrow(Vector3(0.92,0.026,4.3),Vector3.RIGHT)
	# Keep the mark on the shaded slab, clear of the main approach.
	_arrow(Vector3(9.63,0.039,-2.87),Vector3.FORWARD)
	_arrow(Vector3(5.69,1.399,-6.68),Vector3.LEFT)
	# Follow cracks in the flags from the damp bank up to the first steps.
	_tuft(Vector3(-0.76,0,4.57),1.03,true)
	_tuft(Vector3(-0.28,0,4.37),0.52,false)
	_tuft(Vector3(-0.25,0,4.88),0.79,false)
	_tuft(Vector3(-0.70,0,5.40),0.72,false)
	_tuft(Vector3(0.05,0,5.53),0.94,true)
	# Short grass behind the thorn gate, and a flowering pocket on the ledge.
	_tuft(Vector3(8.26,0,3.93),0.66,false)
	_tuft(Vector3(8.28,0,3.55),0.92,true)
	_tuft(Vector3(8.08,0,2.97),0.73,false)
	_tuft(Vector3(7.68,1.36,-6.25),0.73,false)
	_tuft(Vector3(7.58,1.36,-5.68),1.01,true)
	_tuft(Vector3(8.36,1.36,-5.80),0.54,false)
	for index in Springs.SITES.size():
		_spring(index)

func _lighting() -> void:
	sky.shader = SKY
	sky.set_shader_parameter("drift",Vector2.ZERO)
	sky.set_shader_parameter("wind",0.0)
	sky.set_shader_parameter("weather",Vector3.ZERO)
	sky.set_shader_parameter("evening",0.0)
	var horizon := preload("res://scripts/return/horizon.gd").new()
	horizon.setup(sky)
	add_child(horizon)
	water.shader = WATER
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var shafts := ColorRect.new()
	overlay.add_child(shafts)
	shafts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shafts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.shader = preload("res://shaders/return/veil.gdshader")
	shafts.material = veil
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8baaff")
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 29 if tapered else 28
	env.fog_depth_end = 45 if tapered else 40
	env.fog_depth_curve = 1.12
	env.fog_light_color = Color("806f90") if tapered else Color("648fa6")
	env.fog_density = 1.0
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-43,-135,0)
	sun.light_energy = 0.95
	sun.light_color = Color("ffe0ad")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.62
	sun.directional_shadow_max_distance = 56
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 0.83
	var fill := DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees = Vector3(-20,25,0)
	fill.light_color = Color("b0e8ff")
	fill.light_energy = 0.17

func _finish(st: StoneBatch, lit: bool) -> void:
	if st.points.is_empty():
		return
	var surface := st.upload()
	if lit:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.89
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.surface_set_material(0,mat)
	else:
		sky_source = get_tree().get_first_node_in_group(&"garden_sky")
		stone.shader = preload("res://shaders/return/stone.gdshader")
		surface.surface_set_material(0,stone)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lit else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mesh)

func _tri(a: Vector3,b: Vector3,c: Vector3,col: Color,lit := false) -> void:
	var st := glow if lit else geo
	var normal := (c-a).cross(b-a).normalized()
	st.vertex(a,normal,col)
	st.vertex(b,normal,col)
	st.vertex(c,normal,col)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,lit := false) -> void:
	_tri(a,b,c,col,lit)
	_tri(a,c,d,col,lit)

static func _at(p: Vector2,y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

# Mortar is recessed below the paving. Each exposed face breaks at a different
# height before disappearing into the mist. The walking surface stays flat.
func _bed(poly: PackedVector2Array, center: Vector2, y: float, deep: bool) -> void:
	_prepare_bed(poly,center,y,deep).call()

func _mortar(poly: PackedVector2Array, y: float) -> void:
	# A fan would fill the mouth of a cove or cover chipped edges on bridges.
	var triangles := Geometry2D.triangulate_polygon(poly)
	for k in range(0,triangles.size(),3):
		_tri(_at(poly[triangles[k]],y-0.034),_at(poly[triangles[k+1]],y-0.034),
			_at(poly[triangles[k+2]],y-0.034),Color("596568"))

# Reserve cuts and colours in the original random order. Submit buried faces
# after the paving in the same mesh so the depth test can reject them early.
func _prepare_bed(poly: PackedVector2Array, center: Vector2, y: float, deep: bool) -> Callable:
	if deep:
		garden.leaves.bed(poly, center, y)
		_chips.bank(poly,y)
	var shoulder := PackedVector3Array()
	var base := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in poly.size():
		var a := poly[i-1]
		var b := poly[i]
		var count := ceili(a.distance_to(b)/0.67)
		for j in count:
			var p := a.lerp(b, (j+cut.randf_range(0.13,0.87) if j>0 else 0.0)/count)
			var radial := (p-center).normalized()
			rim.append(_at(p-radial*0.026,y-0.034))
			shoulder.append(_at(p+radial*cut.randf_range(-0.15,0.06), y-cut.randf_range(0.19,0.37)))
			var fall := cut.randf_range(6.6,8.9) if deep else cut.randf_range(0.46,0.84)
			var foot := p-radial*cut.randf_range(0.12,0.41)
			if deep:
				# A constant setback keeps wide terraces from folding back
				# over themselves when projected from the gameplay camera.
				fall *= 0.6
				foot = foot.move_toward(center,minf(fall*0.68,foot.distance_to(center)*0.58))
			base.append(_at(foot,y-fall))
	# Group neighbouring faces into hanging stone shelves. Stagger the
	# fractures along the base without changing the plants' random stream.
	var skirt := PackedVector3Array()
	if deep:
		var fracture := RandomNumberGenerator.new()
		fracture.seed = hash(rim[0])
		var run := 0
		var drop := 0.0
		var inset := 0.0
		for i in rim.size():
			if run == 0:
				run = fracture.randi_range(2,6)
				drop = fracture.randf_range(5.3,7.0)
				inset = fracture.randf_range(0.16,0.35)
			run -= 1
			var tooth := _at(center,y).lerp(rim[i],inset)
			tooth.y = y-drop+fracture.randf_range(-0.25,0.22)
			skirt.append(tooth)
	var colors := PackedColorArray()
	for i in rim.size():
		colors.append(Color(ROCK[cut.randi()%ROCK.size()]))
	return func() -> void:
		_mortar(poly,y)
		_draw_sides(rim,shoulder,base,skirt,colors,_at(center,y-5.8))

func _draw_sides(rim: PackedVector3Array, shoulder: PackedVector3Array, base: PackedVector3Array,
		skirt: PackedVector3Array, colors: PackedColorArray, bottom: Vector3) -> void:
	for i in rim.size():
		var rock := colors[i]
		_quad(rim[i-1],shoulder[i-1],shoulder[i],rim[i],rock)
		_quad(shoulder[i-1],base[i-1],base[i],shoulder[i],rock.darkened(0.17))
		if not skirt.is_empty():
			_quad(base[i-1],skirt[i-1],skirt[i],base[i],rock.darkened(0.22))
			_tri(skirt[i-1],bottom,skirt[i],rock.darkened(0.31))

# Broken corners, a narrow catch light and a chipped skirt instead of gridded grout.
func _flag(poly: PackedVector2Array, y: float, col: Color) -> void:
	var mid := Vector2.ZERO
	for p in poly:
		mid += p
	mid /= poly.size()
	var top := PackedVector3Array()
	var lip := PackedVector3Array()
	var foot := PackedVector3Array()
	for i in poly.size():
		var p := poly[i]
		var next := poly[(i+1)%poly.size()]
		var wear := cut.randf_range(0.024,0.143)
		for toward: Vector2 in [poly[i-1],next]:
			var q := p.move_toward(toward, minf(wear*cut.randf_range(0.5,1.3),p.distance_to(toward)*0.27))
			var inset := cut.randf_range(0.005,0.013)
			top.append(_at(q.move_toward(mid,inset+cut.randf_range(0.012,0.035)),y))
			lip.append(_at(q.move_toward(mid,inset),y-cut.randf_range(0.015,0.035)))
			foot.append(_at(q.move_toward(mid,cut.randf_range(0.01,0.06)),y-cut.randf_range(0.14,0.32)))
	for i in top.size():
		_tri(_at(mid,y),top[i-1],top[i],col)
		_quad(top[i-1],lip[i-1],lip[i],top[i],col.lightened(0.055))
		_quad(lip[i-1],foot[i-1],foot[i],lip[i],col.darkened(0.18))

# Projecting rock spurs under the lip. Small, flattened outcrops carry the moss.
func _outcrop(p: Vector3, r: float, h: float, col: Color, moss := false, core := Vector3.ZERO) -> void:
	if _group_edges:
		var cell := Vector2i(roundi(p.x/24.0),roundi(p.z/24.0))
		if not _edge_cells.has(cell):
			if _edge_cells.is_empty():
				_edge_cells[cell] = geo
			else:
				_edge_cells[cell] = StoneBatch.new()
		geo = _edge_cells[cell]
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var axis := cut.randf()*TAU
	var lean := Vector3.RIGHT.rotated(UP,axis)*r*0.4
	var tip := p+lean*0.54+UP*(h if moss else 0.0)
	var sides := cut.randi_range(5,8)
	for i in sides:
		var ray := Vector3.RIGHT.rotated(UP,axis-TAU*(i+cut.randf_range(-0.21,0.21))/sides)
		var offset := ray*r*cut.randf_range(0.72,1.12)
		if moss:
			high.append(p+offset*0.63+UP*h*cut.randf_range(0.42,0.84))
			low.append(p+offset*1.14-UP*0.028)
		else:
			high.append(p+offset-UP*cut.randf_range(0.035,0.44))
			var toe := p+lean+offset*0.58-UP*h*cut.randf_range(0.81,1.03)
			if h>3.0:
				toe.y = lerpf(core.y,toe.y,0.60)
				toe = toe.move_toward(Vector3(core.x,toe.y,core.z),(core.y-toe.y)*0.66)
			low.append(toe)
	if moss:
		_moss_pad(tip,high,low,col)
		return
	for i in sides:
		_tri(tip,high[i-1],high[i],col)
		_quad(high[i-1],low[i-1],low[i],high[i],col.darkened(0.13))
		if h>3.0:
			var end := (p+lean).move_toward(core,h*0.4)-UP*h*0.61
			_tri(low[i-1],end,low[i],col.darkened(0.23))

# Round the two rings together. Preserve the seed sequence that places the
# next patch and blend the shoulder into a darker, recessed root.
func _moss_pad(tip: Vector3,high: PackedVector3Array,low: PackedVector3Array,col: Color) -> void:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in high.size():
		for t in [0.26,0.74]:
			inner.append(high[i-1].lerp(high[i],t))
			outer.append(low[i-1].lerp(low[i],t))
	var normals := PackedVector3Array()
	for i in inner.size():
		var radial := outer[i]-inner[i]
		radial.y = 0.0
		normals.append((Vector3.UP+radial.normalized()*0.32).normalized())
	for i in inner.size():
		_smooth_vertex(tip,UP,col)
		_smooth_vertex(inner[i-1],normals[i-1],col)
		_smooth_vertex(inner[i],normals[i],col)
	_smooth_band(outer,inner,normals,normals,col.darkened(0.31),col)


func _smooth_band(lower: PackedVector3Array,upper: PackedVector3Array,
		bottom_normals: PackedVector3Array,top_normals: PackedVector3Array,
		low: Color,high: Color) -> void:
	for i in lower.size():
		_smooth_vertex(lower[i-1],bottom_normals[i-1],low)
		_smooth_vertex(lower[i],bottom_normals[i],low)
		_smooth_vertex(upper[i],top_normals[i],high)
		_smooth_vertex(lower[i-1],bottom_normals[i-1],low)
		_smooth_vertex(upper[i],top_normals[i],high)
		_smooth_vertex(upper[i-1],top_normals[i-1],high)


func _smooth_vertex(point: Vector3,normal: Vector3,col: Color) -> void:
	geo.vertex(point,normal,col)


func _solid(poly: PackedVector2Array,y: float) -> void:
	bank_rims.append(poly)
	_stone_floor(poly,y,"Bank")


func _stone_floor(rim: PackedVector2Array, y: float, prefix: String) -> void:
	var body := StaticBody3D.new()
	body.name = prefix + str(get_child_count())
	body.add_child(floor_shape(rim, y, 3.5))
	add_child(body)


static func floor_shape(rim: PackedVector2Array, y: float, depth: float) -> CollisionShape3D:
	# A single high-sided convex face loses cylinder contacts in Godot Physics.
	# Keep the exact stone outline and share the vertices of adjacent faces.
	var faces := PackedVector3Array()
	for index in Geometry2D.triangulate_polygon(rim):
		faces.append(_at(rim[index],y))
	var foot := Vector3.DOWN*depth
	for i in (rim.size() if depth > 0 else 0):
		var a := _at(rim[i-1],y)
		var b := _at(rim[i],y)
		faces.append_array(PackedVector3Array([a,a+foot,b, b,a+foot,b+foot]))
	var mesh := ConcavePolygonShape3D.new()
	mesh.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = mesh
	return collision


func _pick(palette: Array) -> Color:
	return Color(palette[rng.randi_range(0,palette.size()-1)])

# Outlines, roosts and pillars are authored in the same local coordinates.
# A clearing affects only decoration and never the physical floor.
func _reserve(at: Vector3, radius: float) -> void:
	_clearings.append(Vector4(at.x,at.y,at.z,radius))

func _room_for(at: Vector3, radius: float) -> bool:
	for zone in _clearings:
		if absf(at.y-zone.y)<0.48 and Vector2(at.x-zone.x,at.z-zone.z).length_squared() < (radius+zone.w)**2:
			return false
	return true

func _tuft(at: Vector3, size: float, flowers: bool) -> void:
	if _room_for(at,size*0.36):
		garden.patch(at,size,flowers)
		_contact(at,0.38*size)

func _cushion(at: Vector3, radius: float, height: float, tint: Color) -> void:
	if _room_for(at,radius):
		_outcrop(at,radius,height,tint,true)

func _trail(at: Vector3, length: float) -> void:
	if _room_for(at,0.09):
		garden.vine(at,length)

# Low drifts follow broken seams in the floor. Wait for the puzzle pieces,
# landing zones and water to claim their footprints before growing anything.
func _meadow(start: Vector2, end: Vector2, petal: Color) -> void:
	_edging.append(_grow_meadow.bind(start,end,petal))

func _grow_meadow(start: Vector2, end: Vector2, petal: Color) -> void:
	var drift := RandomNumberGenerator.new()
	drift.seed = hash(start)
	var side := start.direction_to(end).orthogonal()
	var bend := drift.randf_range(-0.74,0.74)
	var split := drift.randf_range(0.27,0.72)
	var gap := drift.randf_range(0.13,0.32)
	var count := ceili(start.distance_to(end)*1.95)
	for i in count:
		await _pace()
		var u := (i+drift.randf_range(0.1,0.9))/count
		var t := u*(1.0-gap)+(gap if u>split else 0.0)
		var arc := side*(sin(t*PI)*bend+drift.randf_range(-0.57,0.57))
		var p := start.lerp(end,t)+arc
		var at := _at(p,0)
		var size := drift.randf_range(0.57,1.17)*(1.0-0.45*t)
		var bed := garden.leaves._ground(at)
		if not bed or Shore.distance_to_edge(p,bed.rim)<0.48 or not _room_for(at,0.48):
			continue
		var moss := drift.randf()<0.56
		if moss:
			var tint := Color(MOSS[drift.randi()%MOSS.size()])
			# Keep the entire walkable moss bed within the paving's 5 cm tolerance.
			_cushion(at,0.47*size,0.037*size,tint)
		garden.patch(at+UP*(0.012*size if moss else 0.0),size,drift.randf()<0.53,petal)
		_contact(at,0.48*size,false,0.0,true)

func _island(x: float,z: float,y: float,w: float,d: float,profile: Array) -> void:
	var outline := Shore.trace(profile)
	if profile == Shore.ARCH:
		Shore.stitch(outline,Vector2(-2,-9.7),Vector2.UP,global_position)
	elif profile == Shore.REEDS:
		Shore.stitch(outline,Vector2(-2,7.65),Vector2.DOWN,global_position)
	elif profile == Shore.SANCTUARY:
		Shore.stitch(outline,Vector2(11.45,-15.6),Vector2.UP,global_position)
	_solid(outline,y)
	var bed := _prepare_bed(outline,Vector2(x,z),y,true)
	# The lower clearing is paved with the lookout, across both approaches.
	if profile != Shore.CLEARING:
		var seeds := _paving_pins(x,z,w,d)
		var surface := outline
		if profile == Shore.LOOKOUT:
			for part in [Shore.CAUSEWAY,Shore.CLEARING,Shore.FALLS]:
				surface = Geometry2D.merge_polygons(surface,Shore.trace(part))[0]
			seeds.append_array(_paving_pins(10.6,3.9,10.0,8.6))
			seeds.append_array([Vector2(2.61,4.96),Vector2(2.93,3.4),Vector2(3.83,4.11),
				Vector2(4.44,2.9),Vector2(4.86,5.13),Vector2(5.41,3.83),
				Vector2(9.42,-0.97),Vector2(11.24,-0.72),Vector2(10.31,-1.95),
				Vector2(11.87,-2.16),Vector2(9.13,-2.63),Vector2(10.82,-3.18)])
		elif profile == Shore.LEDGE:
			surface = Geometry2D.merge_polygons(outline,Shore.trace(Shore.SPUR))[0]
			seeds.append_array([Vector2(5.89,-7.71),Vector2(5.54,-6.61),Vector2(6.11,-5.58)])
		_pave(surface,y,seeds)
	bed.call()
	for i in outline.size():
		var u := outline[i-1]
		var v := outline[i]
		var perp := (v-u).normalized().orthogonal()
		var n := ceili(u.distance_to(v)/0.82)
		for j in n:
			var p := u.lerp(v,(j+0.5)/n)
			var high := rng.randf_range(3.4,8.5)
			var recess := 0.69 if _in_water(p-perp*0.08) else 0.39
			_outcrop(_at(p-perp*recess,y-0.15),cut.randf_range(0.49,0.76),high,_pick(ROCK),false,Vector3(x,y,z))
			# Move the existing plants to the banks without reseeding the garden.
			for site: Vector4 in spring_sites:
				if absf(p.y-site.z)<0.05 and absf(p.x-site.x)<site.w*0.56:
					p.x = site.x + (1.0 if p.x>site.x else -1.0)*site.w*0.61
			if rng.randf() < 0.52:
				_edging.append(_trail.bind(_at(p+perp*0.075,y-0.045),rng.randf_range(0.55,2.25)))
			var pp := _at(p-perp*0.16,y)
			if (absf(pp.z-4.3)<1.45 and pp.x>-0.5 and pp.x<7) or (absf(pp.x-10.6)<1.6 and pp.z<1.0) or (absf(pp.z+6.68)<1.36 and pp.x>3 and pp.x<8):
				continue
			if rng.randf() < 0.87:
				_edging.append(_tuft.bind(pp,rng.randf_range(0.65,1.43),rng.randf()<0.42))
			if rng.randf() < 0.34:
				var radius := rng.randf_range(0.18,0.5)
				_edging.append(_cushion.bind(pp,radius,radius*rng.randf_range(0.17,0.33),_pick(MOSS)))

# Bisect a tile with the midline to its neighbour to lay fitted, irregular paving.
func _clip(poly: PackedVector2Array,mid: Vector2,n: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in poly.size():
		var a := poly[i-1]
		var b := poly[i]
		var da := (a-mid).dot(n)
		var db := (b-mid).dot(n)
		if (da<0) != (db<0):
			pts.append(a.lerp(b,da/(da-db)))
		if db<0:
			pts.append(b)
	return pts

# Jitter stays inside each row. Rows k apart are at least (k - 1) pitches
# apart. Share a contiguous slice per row to preserve _cell's clipping order.
func _paving_rows(pins: Array[Vector2], first: int, cols: int, pitch: float) -> Array[Vector2]:
	var reach := ceili(sqrt(12.0) / pitch) * cols
	return pins.slice(maxi(0, first - reach), mini(pins.size(), first + cols + reach))

func _cell(poly: PackedVector2Array, p: Vector2, seeds: Array[Vector2], limit_squared := 12.0) -> PackedVector2Array:
	var tile := poly
	for other in seeds:
		if p!=other and p.distance_squared_to(other) < limit_squared:
			tile = _clip(tile,(p+other)*0.5,other-p)
	return tile

# A cove can split a paving cell. First cut the convex tile, then keep
# every fragment on land. Split only if its centre cannot see the full rim.
func _slabs(rim: PackedVector2Array, pin: Vector2, pins: Array[Vector2]) -> Array[PackedVector2Array]:
	var bounds := Rect2(pin - Vector2.ONE * 2.5, Vector2.ONE * 5.0)
	var rect := PackedVector2Array([bounds.position, Vector2(bounds.end.x,bounds.position.y),
		bounds.end, Vector2(bounds.position.x,bounds.end.y)])
	var tile := _cell(rect, pin, pins)
	var slabs: Array[PackedVector2Array] = []
	for piece in Geometry2D.intersect_polygons(tile, rim):
		var mid := Vector2.ZERO
		for p in piece:
			mid += p
		mid /= piece.size()
		var split := false
		for i in piece.size():
			if (piece[i-1]-mid).cross(piece[i]-mid) < -0.0001:
				split = true
				break
		if split:
			slabs.append_array(Geometry2D.decompose_polygon_in_convex(piece))
		else:
			slabs.append(piece)
	return slabs


func _paving_pins(x: float,z: float,w: float,d: float) -> Array[Vector2]:
	var seeds: Array[Vector2] = []
	var nx := roundi(w/1.26)
	var nz := roundi(d/1.19)
	for i in nx:
		for j in nz:
			seeds.append(Vector2(x-w/2+(i+rng.randf_range(0.18,0.82))*w/nx,z-d/2+(j+rng.randf_range(0.18,0.82))*d/nz))
	return seeds


func _pave(poly: PackedVector2Array,y: float,seeds: Array[Vector2]) -> void:
	for p in seeds:
		var lane := (y == 0 and ((absf(p.y-4.3)<1.07 and p.x>0 and p.x<7) or
			(absf(p.x-10.6)<1.38 and p.y<1))) or (y == 1.36 and p.x<7.4 and absf(p.y+6.68)<1.35)
		for tile in _slabs(poly,p,seeds):
			var edge := Shore.distance_to_edge(p,poly)
			var grass := not lane and edge<rng.randf_range(0.72,1.68)
			var col := _pick(MOSS) if grass else _pick(STONE).lerp(Color("888e89"),0.38)
			_flag(tile,y,col)
			if grass:
				for i in 12:
					var pin := p.lerp(tile[rng.randi()%tile.size()],rng.randf())
					var tip := _at(pin,y)+Vector3(rng.randf_range(-0.06,0.06),rng.randf_range(0.045,0.17),0)
					var blade := _pick(MOSS).lightened(0.15)
					# A seed can lie beyond the bevel even when part of its tile survives.
					var end := pin + Vector2(0.046,0.0)
					if scatter_grass and not _in_water(pin) and Geometry2D.is_point_in_polygon(pin,tile) and Geometry2D.is_point_in_polygon(end,tile):
						_tri(_at(pin,y),tip,_at(end,y),blade)

# Individual broken edges for the low crossing and both takeoffs. Keep the
# central jump lips level, the little wedge open and the two banks flush.
func _bridge(x: float,z: float,y: float,span: float,dir: Vector2) -> void:
	var center := Vector2(x,z)
	var side := -dir.orthogonal()
	var ledge := dir == Vector2.LEFT
	var deck := Shore.trace(Shore.CAUSEWAY)
	if ledge:
		deck = Shore.trace(Shore.SPUR)
	elif dir == Vector2.UP:
		deck = Shore.trace(Shore.FALLS)
	_stone_floor(deck,y,"Walkway")
	garden.leaves.bed(deck, center, y)
	_bed(deck,center,y-0.008,false)
	var front := -side if side.y < 0 else side
	_chips.fringe(center+front*(2.25 if ledge else 2.58),front,y,hash(center),ROCK,ledge)
	for s: int in [-1,1]:
		var pieces := 2 if ledge else 4
		for i in pieces:
			var u := span*((i+cut.randf_range(0.31,0.69))/pieces-0.5)
			var origin := center+dir*u
			var offset := Vector2.INF
			for j in deck.size():
				var hit = Geometry2D.segment_intersects_segment(origin,origin+side*s*2.7,deck[j-1],deck[j])
				if hit != null:
					offset = hit - side*s*0.18
					break
			if not offset.is_finite() or not Geometry2D.is_point_in_polygon(offset,deck):
				continue
			var pos := _at(offset,y)
			var radius := minf(cut.randf_range(0.142,0.206),Shore.distance_to_edge(offset,deck)*0.84)
			_edging.append(_cushion.bind(pos,radius,cut.randf_range(0.046,0.073),Color(MOSS[cut.randi()%MOSS.size()])))
			var anchor := pos+_at(side,0)*s*0.23
			if (i+s)%3==0 or (ledge and i==0):
				_edging.append(_trail.bind(anchor-UP*0.05,cut.randf_range(0.54,1.27)))
			if i%2==0:
				_edging.append(_tuft.bind(pos+UP*0.023,cut.randf_range(0.48,0.75),s>0))

# Two tapered brush strokes share one point. The middle stays open against
# the stone and the longer stroke points along the actual jump direction.
func _arrow(p: Vector3,dir: Vector3) -> void:
	var side := dir.cross(UP)
	var point := p+dir*0.33
	for s: int in [-1,1]:
		var wing := side*s
		var reach := 1.0 if s==1 else 0.84
		var bend := p+dir*0.107+wing*0.202*reach
		var tail := p-dir*0.23*reach+wing*0.32*reach
		var throat := p+dir*0.123
		var inner := p+dir*0.022+wing*0.154*reach
		_quad(point,bend,inner,throat,Color("ffdf8a"),true)
		_tri(bend,tail,inner,Color("edb560"),true)
	var root := p-dir*0.28
	_quad(p+dir*0.036,p-dir*0.095+side*0.059,root,p-dir*0.095-side*0.059,Color("f7c36e"),true)

func _block(p: Vector3,r: float,h: float) -> void:
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = h
	shape.radius = r
	collider.shape = shape
	var body := StaticBody3D.new()
	body.position = p+UP*(h*0.5)
	body.add_child(collider)
	add_child(body)

func _tree(p: Vector3,scale_factor: float,warm := true,yaw := 0.0) -> void:
	p = _seat(p,0.96*scale_factor+0.18)
	_reserve(p,0.38*scale_factor)
	_contact(p,1.52*scale_factor)
	await garden.tree(p,scale_factor,warm,_pace,yaw)
	_block(p,0.39*scale_factor,3.8*scale_factor)

# The terraces never overlap in plan. Bake soft contact shade and reflected
# firefly glow once. Blue carries crystal light, alpha the exposed paving.
func _contact(p: Vector3, radius: float, lit := false, crystal_range := 0.0, meadow := false) -> void:
	if meadow and contact_map.get_format()!=Image.FORMAT_RGBA8:
		contact_map.convert(Image.FORMAT_RGBA8)
	var scale_px := LIGHT_RES/light_span
	var center := (Vector2(p.x,p.z)-light_corner)*scale_px
	var reach := maxf(radius*(2.85 if meadow else 2.15 if lit else 1.0),crystal_range)*scale_px
	for y in range(maxi(0,floori(center.y-reach)),mini(LIGHT_RES,ceili(center.y+reach))):
		for x in range(maxi(0,floori(center.x-reach)),mini(LIGHT_RES,ceili(center.x+reach))):
			var d := center.distance_to(Vector2(x+0.5,y+0.5))/(radius*scale_px)
			var pixel := contact_map.get_pixel(x,y)
			var shade := 1.0-smoothstep(0.14,0.64 if lit else 1.0,d)
			pixel.r = maxf(pixel.r,shade*0.68 if meadow else shade)
			if lit:
				pixel.g = maxf(pixel.g,1.0-smoothstep(0.30,2.15,d))
			if crystal_range > 0.0:
				pixel.b = maxf(pixel.b,1.0-smoothstep(0.24,crystal_range,d*radius))
			if meadow:
				pixel.a = minf(pixel.a,smoothstep(0.46,2.85,d))
			contact_map.set_pixel(x,y,pixel)

# Project the same canopy shadows and weathering onto carved stone and paving.
func _weather(model: Node3D, arch := false) -> void:
	for surface: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for index in surface.mesh.get_surface_count():
			var original := surface.mesh.surface_get_material(index) as StandardMaterial3D
			if not original:
				continue
			var limestone := original.resource_name.ends_with("limestone")
			if not limestone and not arch:
				continue
			if not masonry.has(original):
				var slab := ShaderMaterial.new()
				slab.shader = preload("res://shaders/return/masonry.gdshader")
				if limestone:
					slab.set_shader_parameter("limestone",original.albedo_color)
				else:
					slab.set_shader_parameter("ornament",original.albedo_color)
					if original.emission_enabled:
						slab.set_shader_parameter("glow_color",original.emission * original.emission_energy_multiplier)
				masonry[original] = slab
			surface.set_surface_override_material(index,masonry[original])

func _tower(p: Vector3,h: float,support := false,width := 1.0) -> void:
	p = _seat(p,maxf(0.62,0.71*width))
	_reserve(p,0.6*width)
	_contact(p,1.26*width)
	_block(p,0.54,h+0.25)
	var column := preload("res://assets/return/column.glb").instantiate() as Node3D
	column.position = p
	column.scale = Vector3(width,(h+0.25)/2.0,width)
	add_child(column)
	_weather(column,support)
	if not support:
		# Vertex alpha masks out contact shade on the raised moss cap.
		var center := p+Vector3.UP*(h+0.25)
		var upper := PackedVector3Array()
		var edge := PackedVector3Array()
		for i in 16:
			var a := TAU*i/16
			var dir := Vector3(cos(a),0,sin(a))*width
			var radius := 0.455+0.028*sin(3*a+p.x)+0.018*cos(5*a+p.z)
			edge.append(center+dir*radius-UP*0.006)
			upper.append(center+dir*radius*0.79+UP*(0.032+0.012*sin(4*a+p.x)))
		_moss_pad(center+UP*0.055,upper,edge,Color("78974900"))
		garden.patch(p+Vector3.UP*(h+0.29),0.85*width,true)
	garden.vine(p+Vector3(0,h+0.22,0.49*width),h*(0.47 if support else 0.76))

# Keep the entire 34 cm foot and a small border on one bank, including at a cut corner.
func _seat(p: Vector3, margin: float) -> Vector3:
	var xz := Vector2(p.x,p.z)
	var nearest := 4.0
	var bank := PackedVector2Array()
	for rim in bank_rims:
		if Geometry2D.is_point_in_polygon(xz,rim):
			bank = rim
			break
		var distance := Shore.distance_to_edge(xz,rim)
		if distance < nearest:
			nearest = distance
			bank = rim
	if bank.is_empty():
		return p
	var best := Vector2.INF
	for poly in Geometry2D.offset_polygon(bank,-margin,Geometry2D.JOIN_MITER):
		if Geometry2D.is_point_in_polygon(xz,poly):
			return p
		for i in poly.size():
			var q := Geometry2D.get_closest_point_to_segment(xz,poly[i-1],poly[i])
			if q.distance_squared_to(xz) < best.distance_squared_to(xz):
				best = q
	return _at(best,p.y) if best.is_finite() else p

func _lamp(p: Vector3) -> void:
	p = _seat(p,0.435)
	_reserve(p,0.44)
	_contact(p,0.68,true)
	garden.patch(p,0.83)
	var guide := preload("res://scripts/return/fireflies.gd").new()
	guide.position = p + UP * guide.HEIGHT
	add_child(guide)

func halo(p: Vector3,col: Color,width: float) -> Node3D:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*width
	var mat := ShaderMaterial.new()
	mat.shader = HALO
	mat.set_shader_parameter("hue",col)
	quad.material = mat
	mesh.mesh = quad
	mesh.position = p
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func _arch(p: Vector3) -> void:
	for s: int in [-1,1]:
		await _pace()
		_tower(p+Vector3(s*2.15,0,0),2.6,true)
	await _pace()
	var crown := preload("res://assets/return/arch.glb").instantiate() as Node3D
	crown.position = p+Vector3.UP*2.6
	add_child(crown)
	_weather(crown,true)
	sunheart = crown.find_child("Sunheart",true,false) as Node3D
	arch_glow = halo(crown.position+Vector3(0,0.61,0.12),Color(1.0,0.54,0.08,0.58),3.7)

func set_focus(point: Vector3) -> void:
	garden.set_focus(to_local(point))
	for material in masonry.values():
		material.set_shader_parameter("hero",point)
	if arch_glow:
		var gap := arch_glow.global_position-point
		var distance := Vector2(gap.x,gap.y*0.788-gap.z*0.616).length()
		var alpha := smoothstep(0.7,1.8,distance) if gap.z>0 else 1.0
		arch_glow.mesh.material.set_shader_parameter("hue",Color(1.0,0.54,0.08,0.58*alpha))

func _in_water(p: Vector2) -> bool:
	for site: Vector4 in spring_sites:
		if absf(p.x-site.x)<site.w*0.53 and p.y>=site.z-1.0 and p.y<=site.z+0.07:
			return true
	return false

# Follow the actual southern lip of each bank, including its local slope.
func _cascade(x: float, z: float, width: float, index: int) -> void:
	var bed := garden.leaves._ground(Vector3(x,0,z))
	if not bed:
		return
	var rim := bed.rim
	var lip := PackedVector2Array()
	for offset in [-0.5,0.0,0.5]:
		var origin := Vector2(x+offset*width,z)
		for i in rim.size():
			var edge = Geometry2D.segment_intersects_segment(origin,origin+Vector2.DOWN*12.0,rim[i-1],rim[i])
			if edge!=null:
				lip.append(edge)
				break
	if lip.size()!=3:
		return
	var yaw := -lip[0].angle_to_point(lip[2])
	var mouth := lip[1].lerp((lip[0]+lip[2])*0.5,0.45)
	var site := Vector4(mouth.x,0,mouth.y,width)
	_reserve(_at(mouth,0)-Vector3.BACK.rotated(UP,yaw)*0.37,width*0.68)
	_edging.append(_spring.bind(index,site,yaw))

func _spring(index: int, site := Vector4.ZERO, yaw := 0.0) -> void:
	if site.w==0:
		site = Springs.SITES[index]
	var lip := Vector3(site.x, site.y, site.z)
	var axes := Basis(UP,yaw)
	_contact(lip-axes.z*0.35,site.w*0.78)
	for side: int in [-1,1]:
		for i in 4:
			var radius := cut.randf_range(0.15,0.29)
			var p := lip + axes*Vector3(side*site.w*(0.54-i*i*0.027),0,0.03-i*0.29)
			var col := Color("486964") if i%2 else Color("506977")
			_outcrop(p,radius,cut.randf_range(0.09,0.21),col,true)
		_outcrop(lip+axes*Vector3(side*site.w*0.54,-0.13,0.06),0.32,0.86,Color("3a5261"))
	_outcrop(lip-axes.z*0.95,0.34,0.23,Color("547061"),true)
	for i in range(1,Springs.CURRENTS[index].size()):
		var course: Vector4 = Springs.CURRENTS[index][i]
		_outcrop(lip+axes*Vector3((course.x-0.03)*site.w,0,-0.04),0.16,0.135,Color("415764"),true)
	var stream := Springs.build(index,water,site)
	stream.rotation.y = yaw
	add_child(stream)

func _seeds() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var seed_mesh := SphereMesh.new()
	seed_mesh.height = 0.092
	seed_mesh.radius = 0.035
	seed_mesh.radial_segments = 5
	seed_mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff3ac")
	seed_mesh.material = mat
	mm.mesh = seed_mesh
	mm.instance_count = 128
	for i in mm.instance_count:
		var at := Vector3(rng.randf_range(-10,19),rng.randf_range(-3,6.6),rng.randf_range(-12,10))
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rng.randf_range(0.42,1.1)),at))
	motes.multimesh = mm
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	clock = sky_source.clock if sky_source and sky_source != self else clock+delta
	if sunheart:
		sunheart.position.y = sin(clock*1.52)*0.047
	water.set_shader_parameter("time",clock)
	for material in [stone,resin]:
		material.set_shader_parameter("wind",clock)
	for material in masonry.values():
		material.set_shader_parameter("wind",clock)
	if not shared_sky:
		veil.set_shader_parameter("wind",clock)
		sky.set_shader_parameter("wind",clock)
		veil.set_shader_parameter("drift",sky.get_shader_parameter("drift") if clock>0.1 else Vector2.ZERO)
	motes.position = Vector3(sin(clock*0.6)*0.65,sin(clock*1.25)*0.33,cos(clock*0.8)*0.5)
