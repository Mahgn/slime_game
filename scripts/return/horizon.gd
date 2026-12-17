extends MeshInstance3D
## Distant gardens in camera space. World landmarks are authored once on two
## long strips. Walking back reveals the same skyline in the opposite order.
const HAZE = preload("res://shaders/return/horizon.gdshader")
const MIST_FILTER = preload("res://shaders/return/mist_filter.gdshader")
const RAIN = preload("res://shaders/return/rain.gdshader")
const VIEW := Vector2(1280,720)
const FAR := Vector2(0.21,0.2)
const NEAR := Vector2(0.46,0.48)
const SHADE := Color("112742")
const ROCK := Color("193856")
const FACE := Color("265270")
const MOSS := Color("22555c")
const LEAF := Color("3c7772")
const FOAM := Color("84c7c9")

# Pack the exact four integer hashes per lattice cell once for all sky layers.
# Most wind and camera offsets fit this range. The shader handles longer trips.
static var _lattice: ImageTexture

static func _cloud_lattice() -> ImageTexture:
	if _lattice:
		return _lattice
	const COUNT := 256 * 512
	var values := PackedFloat32Array()
	values.resize(COUNT + 158)
	for i in values.size():
		var bits := (i - 65536) & 0xffffffff
		bits = ((bits ^ (bits >> 16)) * 0x7feb352d) & 0xffffffff
		bits = ((bits ^ (bits >> 15)) * 0x846ca68b) & 0xffffffff
		values[i] = (bits >> 8) * (1.0 / 16777216.0)
	var corners := PackedFloat32Array()
	corners.resize(4 * COUNT)
	for i in COUNT:
		corners[i*4] = values[i]
		corners[i*4+1] = values[i+1]
		corners[i*4+2] = values[i+157]
		corners[i*4+3] = values[i+158]
	var image := Image.create_from_data(256,512,false,Image.FORMAT_RGBAF,corners.to_byte_array())
	_lattice = ImageTexture.create_from_image(image)
	return _lattice

var _landscape: SubViewport
var _filtered: SubViewport
var _rain: MeshInstance3D
var _sky: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _motion := PackedVector2Array()
var _indices := PackedInt32Array()
var _origin := Vector2.ZERO
var _size := 1.0

# Draw behind the opaque world, before any translucent effects. Both meshes
# use clip coordinates independent of camera position and never cast shadows.
func setup(sky_material: ShaderMaterial) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	mesh = quad
	_sky = sky_material
	_backdrop(self,_sky,Material.RENDER_PRIORITY_MIN)

func _backdrop(sheet: MeshInstance3D, surface: ShaderMaterial, priority: int) -> void:
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	sheet.extra_cull_margin = 16384.0
	sheet.ignore_occlusion_culling = true
	surface.render_priority = priority
	sheet.material_override = surface

func _ready() -> void:
	_sky.set_shader_parameter("cloud_lattice",_cloud_lattice())
	process_priority = 80
	_rng.seed = 73397
	_soft_focus()
	_far_ridges()
	_layer("DistantRidges",0.21)
	_landmarks()
	_layer("HangingGardens",0.49)
	_showers()
	_process(0.0)

func _soft_focus() -> void:
	# Only the two parallax strips share this surface. Keep glints, near rain
	# and the entire 3D world out of the filter, including at the screen edges.
	_landscape = SubViewport.new()
	_landscape.name = "Landscape"
	_landscape.disable_3d = true
	_landscape.transparent_bg = true
	_landscape.size = Vector2i(VIEW * 0.5)
	# Resolve the tent once per landscape texel instead of per display pixel.
	# Nest the viewports so the filter always reads this frame's landscape.
	_filtered = SubViewport.new()
	_filtered.name = "Filtered"
	_filtered.disable_3d = true
	_filtered.transparent_bg = true
	_filtered.size = _landscape.size + Vector2i(2,2)
	add_child(_filtered)
	_filtered.add_child(_landscape)
	_landscape.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(_landscape.size) / VIEW)
	var kernel := Sprite2D.new()
	kernel.name = "Tent"
	kernel.centered = false
	kernel.texture = _landscape.get_texture()
	kernel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	kernel.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	kernel.scale = Vector2(_filtered.size) / Vector2(_landscape.size)
	var material_2d := ShaderMaterial.new()
	material_2d.shader = MIST_FILTER
	kernel.material = material_2d
	_filtered.add_child(kernel)
	_sky.set_shader_parameter("skyline",_filtered.get_texture())

func _layer(label: String, clarity: float) -> void:
	var haze := ShaderMaterial.new()
	haze.shader = HAZE
	haze.set_shader_parameter("cloud_lattice",_cloud_lattice())
	haze.set_shader_parameter("clarity",clarity)
	var sheet := MeshInstance2D.new()
	sheet.name = label
	sheet.mesh = _batch()
	sheet.material = haze
	_landscape.add_child(sheet)

func _batch(spatial := false) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if spatial:
		var positions := PackedVector3Array()
		for p in _points:
			positions.append(Vector3(p.x,p.y,0))
		arrays[Mesh.ARRAY_VERTEX] = positions
	else:
		arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _motion
	arrays[Mesh.ARRAY_INDEX] = _indices
	var batch := ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_points.clear()
	_colors.clear()
	_motion.clear()
	_indices.clear()
	return batch

func _showers() -> void:
	# Quads share one draw only during a storm. Their centres, depth, flutter
	# and opacity are independent. The shader wraps each outside the view.
	var corners := PackedVector2Array([Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)])
	for i in 740:
		var center := Vector2(_rand(0,VIEW.x),_rand(0,VIEW.y))
		var seed := Color(pow(_rng.randf(),2.3),_rng.randf(),_rng.randf(),_rand(0.4,1.0))
		var base := _points.size()
		for q in corners:
			_points.append(center+q)
			_motion.append(q)
			_colors.append(seed)
		for index in [0,1,2,0,2,3]:
			_indices.append(base+index)
	var rain := ShaderMaterial.new()
	rain.shader = RAIN
	_rain = MeshInstance3D.new()
	_rain.name = "Rain"
	_rain.mesh = _batch(true)
	_backdrop(_rain,rain,Material.RENDER_PRIORITY_MIN+1)
	add_child(_rain)

func _process(_delta: float) -> void:
	var offset: Vector2 = _sky.get_shader_parameter("drift")
	var weather: Vector3 = _sky.get_shader_parameter("weather")
	var wind: float = _sky.get_shader_parameter("wind")
	_rain.visible = weather.z>0.0
	if _rain.visible:
		_rain.material_override.set_shader_parameter("weather",weather)
		_rain.material_override.set_shader_parameter("drift",offset)
		_rain.material_override.set_shader_parameter("wind",wind)
	# Keep lit windows registered to the low-resolution texels. Move the
	# filtered image by the subpixel remainder so tiny lights don't flicker.
	var near_shift := -offset * VIEW * NEAR
	var remainder := near_shift - near_shift.snapped(VIEW / Vector2(_landscape.size))
	_sky.set_shader_parameter("scroll",remainder / VIEW)
	for sheet in _landscape.get_children():
		sheet.position = (-offset * VIEW * FAR if sheet.get_index()==0 else near_shift) - remainder
		sheet.material.set_shader_parameter("scroll",remainder / VIEW)
		sheet.material.set_shader_parameter("evening",_sky.get_shader_parameter("evening"))
		sheet.material.set_shader_parameter("weather",weather)
		sheet.material.set_shader_parameter("drift",offset)
		sheet.material.set_shader_parameter("wind",wind)
	_landscape.render_target_update_mode = SubViewport.UPDATE_ONCE
	_filtered.render_target_update_mode = SubViewport.UPDATE_ONCE

func _rand(a: float,b: float) -> float:
	return _rng.randf_range(a,b)

func _shape(poly: PackedVector2Array, tint: Color, motion := 0, span := 1.0, bottom := Color.TRANSPARENT) -> void:
	var base := _points.size()
	var ids := Geometry2D.triangulate_polygon(poly)
	for i in ids:
		_indices.append(base+i)
	for p in poly:
		_points.append(_origin+p*_size)
		var t := clampf((p.y-poly[0].y)/span,0,1)
		_motion.append(Vector2(motion,clampf(-p.y/90.0,0,1) if motion==2 else t))
		_colors.append(tint if bottom.a==0.0 else tint.lerp(bottom,t))

func _stroke(a: Vector2, b: Vector2, width: float, tip: float, tint: Color, motion := 0) -> void:
	var side := (b-a).orthogonal().normalized()
	_shape([a+side*width,a-side*width,b-side*tip,b+side*tip],tint,motion)

func _glow(p: Vector2, width: float, tint: Color) -> void:
	var base := _points.size()
	for d in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		_points.append(_origin+(p+d*width)*_size)
		_motion.append(Vector2(5,0)+d)
		_colors.append(tint)
	for id in [0,1,2,0,2,3]:
		_indices.append(base+id)

func _tuft(center: Vector2, width: float, tint: Color) -> void:
	var poly := PackedVector2Array()
	var count := 12 if width>13 else 7
	for i in count:
		var d := Vector2.from_angle(i*TAU/count-PI*0.5)*width*_rand(0.61,1.28)
		poly.append(center+Vector2(d.x,d.y*0.57+d.x*0.14))
	_shape(poly,tint,2,width,tint.lerp(SHADE,0.54))

func _tree(x: float, height: float, amber := false) -> void:
	var root := Vector2(x,0)
	_stroke(root-Vector2(20,0),root-Vector2(0,7),1,6,SHADE)
	_stroke(root-Vector2(0,4),root+Vector2(14,3),5,1,ROCK)
	var dir := _rand(-0.36,0.27)
	var fork := root+Vector2(dir-0.1,-0.41)*height
	var knee := root.lerp(fork,0.49)+Vector2(0.057*height,0)
	_stroke(root,knee,height*0.076,height*0.046,SHADE,2)
	_stroke(knee+Vector2(0,3),fork,height*0.049,height*0.034,SHADE,2)
	var deep := Color("773751") if amber else Color("144559")
	var sun := Color("f39958") if amber else Color("7ac598")
	for i in 4:
		var end := Vector2(_rand(-9,8),_rand(-12,10))+root + height*Vector2(dir+[-0.42,0.51,0.22,-0.13][i],[-0.66,-0.59,-0.87,-1.0][i])
		var kink := fork.lerp(end,0.63)+Vector2(0,0.072)*height
		_stroke(fork.lerp(kink,-0.05),kink.lerp(fork,-0.04),height*0.039,height*0.023,SHADE,2)
		_stroke(kink.lerp(end,-0.075),end,height*0.026,height*0.012,ROCK,2)
		var w := height*_rand(0.25,0.39)
		_tuft(end,w,deep)
		_tuft(end-Vector2(w*0.28,w*0.21),w*0.73,deep.lerp(sun,0.62))
		_tuft(end-Vector2(w*0.56,w*0.31),w*0.44,sun)
		for j in 10:
			var tip := end+Vector2(_rand(-0.91,0.78),_rand(-0.46,0.19))*w
			var light := clampf((end.y-tip.y)/w+_rand(0.18,0.64),0.05,1)
			_tuft(tip,w*_rand(0.14,0.38),deep.lerp(sun,light))
			if j%3==0:
				_stroke(tip,tip+Vector2(-3,0.42*w),3,0.2,deep.lerp(sun,light*0.65),2)
		if _size>0.8 and i%2==0:
			for k in 4:
				var p := end+Vector2(_rand(-0.6,0.6)*w,0.22*w)
				_stroke(p,p+Vector2(-3,_rand(0.49,1.21)*w),_rand(1,2),0.2,LEAF,2)
	_tuft(root+Vector2(9,1),11,MOSS)

func _water(x: float, width: float, length: float) -> void:
	_glow(Vector2(x,4),width*1.52,Color("98e3eb75"))
	# A translucent fan of spray connects the narrow ribbons downstream.
	var spray := PackedVector2Array()
	for j in 9:
		spray.append(Vector2(x-width*(0.66+j*0.042),length*j/8.0))
	for j in range(8,-1,-1):
		spray.append(Vector2(x+width*(0.52+j*0.057),length*j/8.0))
	_shape(spray,Color("a4dbe985"),1,length,Color("7bc5cc06"))
	for i in 6:
		var w: float = width*[0.07,0.22,0.49,0.065,0.13,0.042][i]
		var left: float = x + width*[-0.72,-0.59,-0.34,0.19,0.35,0.61][i]
		var h := length*_rand(0.62,1.05)
		var stream := PackedVector2Array()
		for j in 9:
			stream.append(Vector2(left+0.9*sqrt(j),h*j/8.0))
		for j in range(8,-1,-1):
			stream.append(Vector2(left+w*(1.0-j*0.06)+0.9*sqrt(j),h*j/8.0))
		_shape(stream,FOAM.lerp(Color("eefff6"),_rand(0.02,0.66)),1,h,FACE)

func _ivy(p: Vector2, height: float) -> void:
	var strand := p
	var width := _rand(1.0,2.1)
	for i in 6:
		var step := strand+Vector2(_rand(-4,3),height/6)
		_stroke(strand,step,width,0.7,MOSS)
		if i<4:
			_tuft(step,_rand(2,7),MOSS if i%2 else LEAF)
		strand = step

func _crag(p: Vector2, r: float) -> void:
	var a := p+Vector2(-0.94,-0.14)*r
	var b := p+Vector2(-0.26,-0.72)*r
	var c := p+Vector2(0.87,-0.43)*r
	var d := p+Vector2(0.64,0.58)*r
	var e := p+Vector2(_rand(-0.71,0.13),_rand(0.8,1.3))*r
	_shape([a,b,c,d,e],ROCK,0,r,SHADE)
	_shape([a,b,c,p],FACE)
	_shape([p,c,d,e],SHADE)

func _rock(x: float,y: float, s: float, depth: float, water := 0.0) -> void:
	_origin = Vector2(x,y)
	_size = s
	# Shallow shelves break away in steps. Shared boundaries keep the
	# fractured strata closed, even on a narrow eroded outcrop.
	var edge := PackedVector2Array()
	var ledge := PackedVector2Array()
	var foot := PackedVector2Array()
	var lean := _rand(-28,26)
	var hollow := _rand(-0.42,0.32)
	var breadth := _rand(39,70)
	var ledge_depth := depth*_rand(0.16,0.31)
	for i in 9:
		var u := i/8.0
		var lip := Vector2(u*170-85,_rand(-3,3))
		var split := Vector2(u*155-77+_rand(-5,5),ledge_depth*_rand(0.63,1.29))
		var root := Vector2((u*2-1)*breadth+lean,depth*(0.39+0.38*sin(u*PI)+hollow*(u-0.5)))
		root.y = maxf(split.y+9,root.y*_rand(0.84,1.14))
		edge.append(lip)
		ledge.append(split)
		foot.append(root)
	for i in 8:
		var a := ledge[i]
		var b := ledge[i+1]
		var c := foot[i+1]
		var d := foot[i]
		var tint := ROCK.lerp(FACE,_rand(0.16,0.95))
		var notch := c.lerp(d,0.48)+Vector2(2,_rand(-4,7))
		_shape([a,b,c,notch,d],tint,0,depth*0.5,SHADE)
		_shape([a,b,c.lerp(b,0.23),a.lerp(d,0.61)],ROCK.lerp(SHADE,_rand(0.14,0.93)))
		_shape([edge[i],edge[i+1],b,a],FACE,0,ledge_depth,ROCK)
		_shape([edge[i],a.lerp(b,0.68),a],ROCK)
		if i%2==0:
			_crag(a,_rand(7,14))
		if _rng.randf()<0.45:
			_crag(d,_rand(3,14))
	for i in _rng.randi_range(4,10):
		var p := foot[_rng.randi_range(0,8)]+Vector2(_rand(-32,24),_rand(13,69))
		_crag(p,_rand(1.7,7.4))
	for p in edge:
		_tuft(p+Vector2(0,1),_rand(12,21),MOSS)
		_tuft(p+Vector2(-3,-5),_rand(6,16),LEAF)
		if _rng.randf()<0.58:
			_ivy(p,_rand(18,depth*0.72))
	if water>0.0:
		_water(-22,water,depth+148)

func _arch(x: float, y: float, radius: float, width: float, start := PI, end := TAU) -> void:
	var center := Vector2(x,y)
	for i in 16:
		var a := Vector2.from_angle(lerpf(start,end,i/16.0))
		var b := Vector2.from_angle(lerpf(start,end,(i+1)/16.0))
		var block := ROCK.lerp(FACE,_rand(0,0.93))
		_shape([center+a*(radius-width),center+a*radius,center+b*radius,center+b*(radius-width)],block)
		var lip := radius+_rand(1.0,3.8)
		_shape([center+a*radius,center+a*lip,center+b*lip,center+b*radius],LEAF)
		if i%4==0:
			_shape([center+a*(radius+3),center+a*(radius-width-1),center+b*(radius-width),center+b*radius],FACE)
		if i in [3,11,14]:
			_tuft(center+a*radius,10,MOSS)
			_ivy(center+a*radius,_rand(22,56))

func _column(x: float, height: float, r: float, lean := 0.0) -> void:
	var top := Vector2(x+lean,-height)
	_stroke(Vector2(x,2),top,r*1.17,r,ROCK)
	_stroke(top+Vector2(-r,0),Vector2(x-r,0),r*0.25,r*0.38,FACE)
	_stroke(top+Vector2(0,4),top-Vector2(0,4),r*1.1,r*1.52,FACE)
	_stroke(top+Vector2(r*0.7,4),Vector2(x+0.78*r,1),r*0.22,r*0.38,SHADE)
	_stroke(top+Vector2(0,8),top+Vector2(0,4),r*1.12,r*1.09,SHADE)
	_stroke(Vector2(x,1),Vector2(x,-7),r*1.52,r*1.18,FACE)
	_tuft(top-Vector2(r*0.22,5),r*1.34,MOSS)
	_tuft(Vector2(x+4,0),r*1.5,MOSS)
	_ivy(top+Vector2(-r,0),height*_rand(0.39,0.94))
	if lean != 0.0:
		# Isolated columns have slumped beneath their hanging gardens.
		# Keep the rest of the authored skyline and rain phases stable.
		var saved_state := _rng.state
		var shoulder := top + Vector2(signf(lean)*r,-2)
		_tuft(shoulder,r*1.82,MOSS)
		_tuft(shoulder+Vector2(-3,-8),r*1.25,LEAF)
		_ivy(shoulder+Vector2(signf(lean)*r,0),height*0.51)
		_rng.state = saved_state

func _arcade(x: float, y: float, s: float, count: int) -> void:
	_origin = Vector2(x,y)
	_size = s
	for i in count:
		var center := Vector2(92*i+46,-62)
		_arch(center.x,center.y,54,14)
		# Fallen parapet blocks leave an uneven, moss-covered crown.
		for j in 7:
			var start := center+Vector2(-46+92*j/7.0,-52)
			var end := start+Vector2(13.15,0)
			var bump := sin(i*15+j*21)*2.7
			_stroke(start,end,5,4,ROCK if j%3 else FACE)
			_stroke(start-Vector2(0,4+bump),end-Vector2(0,5),3,3,MOSS)
		if i==0:
			_shape([center+Vector2(-46,-57),center+Vector2(-53,-52),center+Vector2(-49,-48),center+Vector2(-46,-47)],MOSS)
		if i==count-1:
			_shape([center+Vector2(45,-56),center+Vector2(49,-59),center+Vector2(53,-54),center+Vector2(46,-49)],LEAF)
		for j in 8:
			var vine := center+Vector2(_rand(-41,40),-58)
			_tuft(vine,_rand(4,13),MOSS if j%2 else LEAF)
			if j%3==0:
				_ivy(vine,_rand(9,52))
	for i in count+1:
		_column(92*i,_rand(64,68),9)
	for i in range(1,count):
		_rock(x+92*i*s,y-1,s*0.37,153,13)

func _shards(x: float, count: int) -> void:
	# Splay outward from a mineral seam. Caps catch more skylight than
	# the lower facets, which go indigo where they enter the outcrop.
	var tilt := _rand(-0.25,0.23)
	var height := _rand(72,134)
	var glint := Color("cefbff")
	for i in count+4:
		var t := _rand(-1,1) if i else 0.0
		var root := Vector2(x+t*40,-_rand(1,5))
		var h := height*(1.0-0.64*absf(t))*(_rand(0.48,1) if i else 1.0)
		var axis := Vector2.UP.rotated(tilt+t*0.62)
		var tip := root+axis*h
		var side := Vector2(-axis.y,axis.x)*h*_rand(0.113,0.208)
		var west := root.lerp(tip,0.66)-side
		var east := root.lerp(tip,0.71)+side
		var ridge := root.lerp(tip,_rand(0.48,0.59))+side*_rand(-0.48,0.24)
		_shape([tip,east,root+side*0.57,root-side*0.72,west],Color("838be9"),0,h,Color("282258"))
		_shape([west,tip,ridge],glint,0,h*0.42,Color("819cde"))
		_shape([tip,east,ridge],Color("a7ccea"),0,h*0.61,Color("604fbb"))
		_shape([west,ridge,root,root-side*0.72],Color("899ad1"),0,h*0.56,Color("353569"))
		_stroke(tip,ridge,1.1,0.2,glint)
		if h>height*0.61:
			_glow(tip,h*0.39,Color("90d5ff91"))
	for i in 8:
		_crag(Vector2(x+_rand(-41,41),1),_rand(3,10))

func _spire(x: float, h: float) -> void:
	# Observatory with curved copper roof, glass gallery and a hanging light.
	_column(x,h,19)
	var top := Vector2(x,-h)
	var spring := top-Vector2(0,32)
	var lamp := top-Vector2(0,15)
	_stroke(top,spring,16,19,SHADE)
	for dx in [-14,0,14]:
		var sill := top+Vector2(dx,0)
		var glow := Color("d8975f") if dx else Color("ffdca0")
		_stroke(sill,sill-Vector2(0,22),3.7,4.6,glow)
		_shape([sill-Vector2(4.6,22),sill-Vector2(0,29),sill+Vector2(4.6,-22)],glow)
		_stroke(sill,sill-Vector2(0,22),0.74,0.36,FACE)
	for side in [-1,1]:
		var foot := top+Vector2(21*side,0)
		_stroke(foot,foot-Vector2(0,35),2.8,2.1,ROCK)
		_stroke(foot,top+Vector2(15*side,14),3,1,FACE)
		_stroke(foot-Vector2(0,25),spring,1.4,2.5,ROCK)
		_tuft(foot,8,MOSS)
	_stroke(top-Vector2(0,2),top+Vector2(0,2),29,26,FACE)
	_stroke(spring,spring+Vector2(0,4),34,28,SHADE)
	var peak := spring-Vector2(0,_rand(36,55))
	for i in 8:
		var a := i*0.25-1.0
		var b := a+0.25
		var base := spring+Vector2(35*a,-3*a*a)
		var end := spring+Vector2(35*b,-3*b*b)
		var left := base.lerp(peak,0.68)+Vector2(9*a,3*a*a)
		var right := end.lerp(peak,0.68)+Vector2(9*b,3*b*b)
		var enamel := Color("64a29f").lerp(ROCK,smoothstep(-0.72,0.58,a))
		_shape([peak,right,end,base,left],enamel,0,36,ROCK)
		_shape([left,right,end],enamel)
		_stroke(base,end,1.15,1.15,Color("b89b72"))
	_stroke(peak+Vector2(0,4),peak-Vector2(0,18),4,0.36,FACE)
	_tuft(peak-Vector2(0,12),2.6,Color("ffcc83"))
	_glow(lamp,47,Color("ffb865a6"))
	_ivy(top+Vector2(24,0),h*0.9)
	for i in 2:
		var slit := top+Vector2(-4+11*i,h*0.44)
		_stroke(slit,slit+Vector2(0,12),1.2,2,Color("cc9968"))
	_tuft(Vector2(x-8,-2),17,MOSS)

func _far_ridges() -> void:
	# Distant massifs disappear into cloud banks below the treeline. A few
	# surviving arches and watchtowers hint at the scale of the nearer ruins.
	for crest in [Vector2(70,160),Vector2(664,205),Vector2(1096,223),Vector2(1326,14),
			Vector2(349,-92),Vector2(882,-112),Vector2(-27,-328),Vector2(581,-430),
			Vector2(1119,-353),Vector2(1430,-570),Vector2(175,-667),Vector2(736,-732),
			Vector2(1089,-825),Vector2(366,-945)]:
		var x: float = crest.x-132
		for i in _rng.randi_range(2,4):
			_origin = Vector2(x,crest.y+_rand(-64,52))
			_size = _rand(0.36,0.71)
			var width := _rand(57,139)
			var depth := _rand(123,218)
			var fade := Color(SHADE,0.012)
			var left := Vector2(-width,32)
			var low := Vector2(-width*0.47,depth)
			var lean := _rand(-31,19)
			var shade := ROCK.lerp(MOSS,_rng.randf())
			var shelf := left.lerp(low,0.22)+Vector2(-11,9)
			for k in 9:
				var u := (k+1)/9.0
				var right := Vector2((u*2-1)*width,41-52*sin(u*PI)+_rand(-12,10))
				var foot := Vector2(right.x*0.53+lean,depth+_rand(0,34))
				var split := right.lerp(foot,0.29)+Vector2(-6,13*sin(k*7.6))
				_shape([left,right,split,foot,low,shelf],shade.lerp(SHADE,_rand(0.1,0.58)),0,depth*0.78,fade)
				shelf = split
				var high := _rand(8,24)
				_tuft(left,high,MOSS)
				if _rng.randf()<0.44:
					var peak := left-Vector2(0,high*_rand(1.7,3.8))
					_stroke(left,peak,high*0.13,0.2,ROCK)
					for n in 3:
						_tuft(peak.lerp(left,0.26*n),high*(0.39+0.21*n),MOSS)
				left = right
				low = foot
			if i==1:
				_tree(12,_rand(42,95))
			elif i==2 and crest.y<-569:
				_spire(-14,_rand(62,157))
			elif i==2:
				_arch(-8,-8,54,10,PI*0.91,PI*1.87)
			x += _rand(69,145)

func _landmarks() -> void:
	# First maples and the old aqueduct beyond the family.
	_arcade(27,272,1.27,2)
	_rock(43,268,1.13,158,17)
	_tree(-28,88)
	_rock(253,270,0.71,124)
	_tree(23,51)
	_rock(1115,190,1.08,96,23)
	_column(8,49,9,-7)
	_tree(39,103,true)
	_rock(1245,126,0.42,131)
	_rock(635,33,1.42,124,18)
	_tree(-47,97)
	_spire(13,72)
	_rock(825,98,0.36,131)
	_rock(1466,-67,1.31,184)
	_tree(12,86)
	# Sun road and crystal nursery.
	_arcade(822,-339,1.46,3)
	_rock(795,-341,1.04,166,19)
	_tree(-30,84,true)
	_rock(1247,-344,1.23,126)
	_tree(16,118)
	_rock(233,-253,1.62,147,11)
	_tree(31,107)
	_tree(-44,47,true)
	_rock(-140,-591,0.91,107)
	_shards(15,4)
	_rock(592,-672,1.07,129,12)
	_shards(12,5)
	_rock(445,-587,0.46,146)
	_shards(-31,2)
	_rock(1376,-688,1.36,148)
	_arch(0,-54,63,12,PI*0.67,PI*2.35)
	_shards(-17,4)
	_rock(835,-942,0.95,156)
	_shards(-18,6)
	_rock(130,-868,1.34,135,17)
	_tree(-24,103)
	# Flooded terraces.
	_rock(1467,-1151,1.38,127,23)
	_tree(0,93)
	_rock(1115,-1261,1.66,119,30)
	_column(25,92,9,-8)
	_column(53,61,9,13)
	_tree(-41,76)
	_rock(931,-1166,0.49,141,16)
	_rock(324,-1237,1.04,128,26)
	_tree(-11,106)
	_rock(542,-1513,1.28,153,25)
	_tree(-43,62)
	_tree(24,118)
	_rock(740,-1451,0.62,147,18)
	_rock(-32,-1444,1.24,102)
	_tree(-9,101)
	# Observatory, fractured rings, and the last quiet grove.
	_rock(972,-1720,1.44,162)
	_arch(0,-65,69,11,PI*0.74,PI*1.81)
	_spire(16,51)
	_rock(1446,-1825,0.85,164)
	_spire(11,84)
	_rock(246,-1792,1.62,177)
	_column(-39,96,9,-14)
	_spire(6,106)
	_tree(59,76)
	_rock(698,-1943,0.8,123)
	_arch(0,-30,59,12,PI*0.88,PI*2.12)
	_rock(1113,-2037,1.03,157,12)
	_spire(22,67)
	_rock(1574,-2099,1.45,154,17)
	_arch(1,-60,72,13,PI*1.1,PI*2.32)
	_tree(-29,89)
	_rock(354,-2204,1.18,121,11)
	_tree(-19,133,true)
	_rock(1426,-2296,1.25,143,22)
	_tree(-14,105)
	_rock(670,-2408,0.69,162)
	_tree(16,93)
