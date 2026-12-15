extends RefCounted
## Curled buds and sepals share one surface per bloom. Only the jewels
## used for the garden furniture retain their cut glass facets.
const UP := Vector3.UP
const ICE := [Color("354487"),Color("268fc0"),Color("6fe9ef"),Color("f1fffc")]
const HONEY := [Color("973838"),Color("e9832b"),Color("ffd960"),Color("fffdd0")]
const IRIS := [Color("252956"),Color("5063b2"),Color("a8ddff")]
const JADE := [Color("133a49"),Color("268579"),Color("b1ec99")]
const MOSS := [Color("142f39"),Color("296459"),Color("76b97b")]
var _mesh := SurfaceTool.new()


func _init() -> void:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.set_material(mat)


func fruit(large: bool) -> ArrayMesh:
	_bud(ICE if large else HONEY,6 if large else 5)
	if not large:
		_mesh.index()
		return _mesh.commit()
	var count := 7
	for i in count:
		var angle := TAU*i/count+0.07*sin(3.7*i)
		var reach := 0.79+0.06*cos(i*2.7)
		var height := -0.02+0.10*sin(i*2.3)
		_petal(angle,reach,height,0.255,-0.54,IRIS)
		# Small gold-tipped bracts show between the long blue petals.
		_petal(angle+PI/count,0.56,height+0.02,0.108,-0.46,HONEY,0.038)
	_mesh.index()
	return _mesh.commit()


func rosette() -> ArrayMesh:
	# The low leaves drape over the paving. A second whorl cups the fruit
	# and leaves an empty socket when it is picked.
	for i in 9:
		var angle := i*TAU/9.0+0.12*sin(2.7*i)
		var reach := 0.72+0.14*cos(3.2*i)
		_petal(angle,reach,0.06+0.04*sin(2.4*i),0.19,0.09,MOSS,0.10)
	for i in 6:
		var angle := i*TAU/6.0+0.09*cos(i*2.7)
		_petal(angle,0.48+0.06*sin(3.7*i),0.38+0.09*cos(2.3*i),0.15,0.14,JADE)
		_petal(angle+0.51,0.38,0.37,0.078,0.18,HONEY)
	_mesh.index()
	return _mesh.commit()


func water_rose() -> ArrayMesh:
	const BLUSH := [Color("982654"),Color("fa6685"),Color("ffe0d3")]
	const PEACH := [Color("f18c38"),Color("ffb29c"),Color("fff5e3")]
	for i in 8:
		var angle := i*TAU/8+0.07*cos(i*2.7)
		_petal(angle,0.83+0.05*sin(i*3.1),0.17+0.08*cos(4.1*i),0.28,0.0,BLUSH,-0.015)
	for i in 6:
		_petal(i*TAU/6+0.29,0.51,0.35+0.04*sin(2.6*i),0.2,0.06,PEACH,0.03)
	for i in 10:
		var a := Vector3(0.194,0.19,0).rotated(UP,TAU*i/10)
		var b := a.rotated(UP,TAU/10)
		_tri(a,b,UP*0.36,HONEY[1],HONEY[2],HONEY[3])
		_tri(a,UP*0.05,b,HONEY[2],HONEY[0],HONEY[1])
	_mesh.index()
	return _mesh.commit()


func jewel(hue: Color) -> ArrayMesh:
	_cut([hue.darkened(0.52),hue.darkened(0.19),hue,hue.lightened(0.78)],7)
	return _mesh.commit()


func _tri(a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	_mesh.set_color(ca)
	_mesh.add_vertex(a)
	_mesh.set_color(cb)
	_mesh.add_vertex(b)
	_mesh.set_color(cc)
	_mesh.add_vertex(c)


# Wind a single closed skin around the bud, with a bright turned lip and
# a narrow shadow under each fold. The tips converge at both ends.
func _bud(colors: Array,lobes: int) -> void:
	const PROFILE := [0.0,0.242,0.361,0.43,0.46,0.457,0.439,0.398,0.333,0.255,0.157,0.073,0.0]
	const FOLD := [0.0,0.6,0.91,1.0,0.94,0.78,0.77]
	const LIGHT := [-0.22,-0.10,0.02,0.11,0.08,-0.02,0.26]
	var points: Array[Vector3] = []
	var shades: Array[Color] = []
	var stride := lobes*FOLD.size()+1
	for i in PROFILE.size():
		var t := i/float(PROFILE.size()-1)
		var belly := sin(PI*t)
		var tint: Color = colors[0].lerp(colors[1],smoothstep(0.0,0.43,t))
		tint = tint.lerp(colors[2],smoothstep(0.26,0.69,t)).lerp(colors[3],smoothstep(0.60,1,t))
		for j in stride:
			var k := j%FOLD.size()
			var a := TAU*j/(stride-1)+1.4*t*t
			var ray := Vector3(cos(a),0,sin(a))
			var p := ray*float(PROFILE[i])*(0.93+0.07*float(FOLD[k]))+UP*(1.10*t-0.49)
			p.x += 0.065*t*t*t
			var col := tint.darkened(-belly*(float(LIGHT[k])+0.065*cos(a+0.75)))
			points.append(p)
			shades.append(col)
	_skin(points,shades,stride)


# First and last rows are the poles, so only one triangle per cell there.
func _skin(points: Array[Vector3],colors: Array[Color],stride: int) -> void:
	for i in range(stride+1,points.size()):
		if i%stride==0:
			continue
		var j := i-stride
		if j>=stride:
			_tri(points[j-1],points[j],points[i],colors[j-1],colors[j],colors[i])
		if i<points.size()-stride:
			_tri(points[j-1],points[i],points[i-1],colors[j-1],colors[i],colors[i-1])


func _cut(colors: Array,n: int) -> void:
	var base := -UP*0.49
	var top := UP*0.61
	for i in n:
		var angle := TAU*i/n
		var ray := Vector3.RIGHT.rotated(UP,angle)
		var next := Vector3.RIGHT.rotated(UP,angle+TAU/n)
		var a := ray*0.46-UP*0.11
		var b := next*0.46-UP*0.11
		var c := ray.rotated(UP,0.18)*0.345+UP*0.22
		var d := next.rotated(UP,0.18)*0.345+UP*0.22
		var tint := 0.5+0.41*cos(angle*3.0+1.1)
		var low: Color = colors[0].lerp(colors[1],tint)
		var mid: Color = colors[1].lerp(colors[2],tint)
		var high: Color = colors[2].lerp(colors[3],tint)
		_tri(base,a,b,colors[2],low,mid)
		_tri(a,b,c,low,mid,high)
		_tri(c,b,d,mid,colors[1],colors[2])
		_tri(c,d,top,high,mid,colors[3])


func _petal(angle: float,reach: float,height: float,width: float,base: float,colors: Array,arch := 0.0) -> void:
	var ray := Vector3.RIGHT.rotated(UP,angle)
	var lateral := ray.cross(UP)
	var points: Array[Vector3] = []
	var shades: Array[Color] = []
	const CROSS := [-1.0,-0.83,-0.41,0.0,0.41,0.83,1.0]
	const SHADE := [0.09,-0.12,-0.05,0.065,-0.12,-0.20,0.04]
	for i in 9:
		var t := i/8.0
		var bow := sin(PI*t)
		var spine := ray*reach*t+UP*(lerpf(base,height,t*t)+bow*arch)+lateral*(0.08*t*t)
		var hue: Color = colors[0].lerp(colors[1],smoothstep(0.06,0.63,t))
		hue = hue.lerp(colors[2],smoothstep(0.50,1.0,t))
		for j in CROSS.size():
			var u: float = CROSS[j]
			points.append(spine+(lateral*(u*width)+UP*(0.42*width*u*u))*bow)
			shades.append(hue.darkened(-float(SHADE[j])*bow))
	_skin(points,shades,CROSS.size())
