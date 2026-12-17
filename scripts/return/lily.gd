extends Node3D

## Only the closed flower catches acid. The leaf becomes solid as it settles.
const RADIUS := 1.55
const DURATION := 0.5
const UP := Vector3.UP
const NECTAR := Color("d2ff48")
const AMBER := Color("ffaf32")

# The gardens reuse a fixed set of shapes. Only their nodes move and bloom.
static var _petal_meshes: Dictionary[bool, ArrayMesh] = {}
static var _pad_meshes: Dictionary[Vector3, ArrayMesh] = {}

var bud := StaticBody3D.new()
var platform := StaticBody3D.new()
var opened := false
var blooming := false
# Some gardens have a separate collision body for the same acid bud.
var acid_bud := true
var _leaf := MeshInstance3D.new()
var _petals: Array[MeshInstance3D] = []
var _halo := MeshInstance3D.new()
var _elapsed := 0.0
var _phase := 0.0
var _rooted := false


# The bell and thunderflower both wake to the same shot as the water lilies.
# Test the actual line of fire, so a guard in front interrupts the response.
static func in_stream(game,body: StaticBody3D,reach: float) -> bool:
	if not game.acid or game.shot_cd>0:
		return false
	var origin: Vector3 = game.player.position+game.OFFSET
	return game._ray(origin,origin+game.facing*reach,13).get("collider")==body


func build(index: int, rooted := false) -> void:
	_phase = index * 2.4
	_rooted = rooted
	_cylinder(bud, 0.6, 1.15, 0.53, 8)
	_cylinder(platform, RADIUS, 0.30, -0.15, 0)
	if rooted:
		_leaf.mesh = preload("res://scripts/return/echo_blossom.gd").new().rosette()
	else:
		_leaf.mesh = pad(RADIUS, _phase)
	_leaf.rotation.y = -0.86 + 0.41 * sin(_phase)
	add_child(_leaf)
	var sepal := petal(true)
	var amber := petal(false)
	for i in 12:
		var part := MeshInstance3D.new()
		part.mesh = sepal if i % 2 == 0 else amber
		part.rotation.y = TAU * i / 12 + _phase + 0.045 * sin(i * 3.7)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		_petals.append(part)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (1.85 if rooted else 2.62)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/return/halo.gdshader")
	mat.set_shader_parameter("hue", Color(AMBER,0.78))
	quad.material = mat
	_halo.mesh = quad
	_halo.position = Vector3(0, 0.98, 0.38)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_pose(0.0)


func _cylinder(body: StaticBody3D, radius: float, height: float, y: float, layer: int) -> void:
	body.collision_layer = layer
	body.collision_mask = 0
	body.position.y = y
	add_child(body)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	var shape := CollisionShape3D.new()
	shape.shape = cylinder
	body.add_child(shape)


func bloom() -> void:
	if blooming or opened:
		return
	bud.collision_layer = 0
	blooming = true
	_elapsed = 0.0


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if not blooming:
		var beat := 0.5+0.5*sin(_phase+_elapsed*3.8)
		var dew := beat if acid_bud else 0.0
		_halo.scale = Vector3.ONE * (0.9+0.36*beat)
		var strength := 0.3+0.31*dew if _rooted else 0.39+0.34*dew
		_halo.mesh.material.set_shader_parameter("hue",Color(AMBER.lerp(NECTAR,dew),strength))
		return
	_pose(minf(_elapsed / DURATION, 1.0))
	if _elapsed + 0.00001 >= DURATION:
		if not _rooted:
			platform.collision_layer = 1
		opened = true
		blooming = false
		_halo.hide()
		set_physics_process(false)


func _pose(t: float) -> void:
	var growth := smoothstep(0.14, 0.91, t)
	var span := lerpf(0.23, 1.0, growth)
	if not _rooted:
		_leaf.scale = Vector3(span, lerpf(0.52, 1.0, growth), span)
		_leaf.position.y = -0.04 * (1.0 - growth)
	_halo.scale = Vector3.ONE * (1.0 + 0.55 * sin(PI * t) - 0.99 * growth)
	# The golden scales tuck into the calyx as the leaf unfurls over them.
	for i in _petals.size():
		var part := _petals[i]
		var outer := i % 2 == 0
		var sway := sin(i * 4.1 + _phase)
		var start := 0.04 if outer else 0.16
		var unfold := smoothstep(start + 0.04 * sway, 0.92 + 0.075 * sway, t)
		part.position.y = -0.18
		if _rooted:
			# The side passage opens a blossom in place, leaving its base on the stone.
			part.rotation.z = lerpf(1.48 if outer else 1.57,0.16 if outer else 0.48,unfold)+sway*0.09
			part.position.y = 0.12+0.11*unfold
			part.scale = Vector3(0.75 if outer else 1.06-0.42*unfold,1.0-0.73*unfold,1)
		elif outer:
			part.rotation.z = lerpf(1.48, -0.08, unfold) + sway * 0.06
			part.scale.x = lerpf(0.80, 1.46 + sway * 0.14, unfold)
		else:
			# Curl back into the dimple before the pad clips the petals.
			var retract := smoothstep(0.25, 0.85, unfold)
			part.rotation.z = lerpf(1.57 + sway * 0.036, 0.43 + sway * 0.12, unfold)
			part.position.y = lerpf(-0.06, 0.015, smoothstep(0.0, 0.36, unfold))
			part.scale = Vector3(1.2, 1.0 - 0.94 * retract, 1) * (1.0 - 0.99 * retract)
			part.visible = unfold < 0.85


static func _surface(st: SurfaceTool, lit: bool) -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.82
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.set_material(mat)
	st.index()
	return st.commit()


static func _vertex(st: SurfaceTool, p: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(p)


static func petal(outer: bool) -> ArrayMesh:
	if _petal_meshes.has(outer):
		return _petal_meshes[outer]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(UP)
	var base := Color("113740") if outer else Color("af4026")
	var mid := Color("24806c") if outer else Color("ff9c22")
	var tip := Color("cced8a") if outer else Color("fff7bc")
	# Turn each blade around the axis of the closed flower. Adjacent
	# blades overlap on one side, then peel away into separate curled tips.
	const CROSS := [-1.0,-0.86,-0.54,-0.16,0.0,0.16,0.54,0.86,1.0]
	const SHADE := [0.12,-0.16,-0.08,0.01,0.14,0.02,-0.02,-0.12,0.17]
	var ring: Array[Vector3] = []
	var ink: Array[Color] = []
	for i in 13:
		var t := i/12.0
		var belly := sin(pow(t,0.87)*PI)
		var flare := smoothstep(0.38,1.0,t) if outer else 0.0
		var radius := (0.435 if outer else 0.38)*belly+0.39*flare
		var hue := base.lerp(mid,smoothstep(0,0.56,t)).lerp(tip,smoothstep(0.47,1,t))
		for j in CROSS.size():
			var u: float = CROSS[j]
			var a := u*0.77*(1.0-flare*flare)+0.5*t
			var r := radius-0.048*u*belly
			var point := Vector3(t,-r*cos(a),r*sin(a))
			var col := hue.darkened(-float(SHADE[j])*belly)
			var n := ring.size()
			var k := n-CROSS.size()
			if i>0 and j>0:
				if i>1:
					_vertex(st,ring[k-1],ink[k-1])
					_vertex(st,ring[k],ink[k])
					_vertex(st,point,col)
				if i<12:
					_vertex(st,ring[k-1],ink[k-1])
					_vertex(st,point,col)
					_vertex(st,ring[n-1],ink[n-1])
			ring.append(point)
			ink.append(col)
	_petal_meshes[outer] = _surface(st, false)
	return _petal_meshes[outer]


static func pad(radius := RADIUS, phase := 0.0, ferry := false) -> ArrayMesh:
	var key := Vector3(radius, phase, 1.0 if ferry else 0.0)
	if _pad_meshes.has(key):
		return _pad_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(UP)
	# Pairs of rings form the central dimple, veins, rolled lip and dark underside.
	var radii := [0.0, 0.055, 0.095, 0.24, 0.46, 0.64, 0.82, 0.94, 0.99, 1.0, 0.86, 0.0]
	var heights := [-0.025, -0.018, -0.008, -0.01, -0.014, -0.02, -0.01, 0.005, 0.028, -0.06, -0.22, -0.51]
	var colors := ["d79a39", "967735", "667f42", "467645", "366d46", "2c6651",
		"205449", "306947", "7fa655", "275343", "183839", "182936"]
	var heart := Vector3(-0.15, 0, 0.12 + 0.06 * cos(phase))
	var ring: Array[Vector3] = []
	var ink: Array[Color] = []
	const SEGMENTS := 160
	const RIBS := [9, 28, 54, 72, 86, 108, 139, 151]
	for i in SEGMENTS + 1:
		var a := TAU * i / SEGMENTS
		# Keep the landing edge within the collision circle, with a shallower
		# notch than a wild lily so the visible rim follows the usable floor.
		var scallop := 0.45 * sin(3 * a + phase) + 0.38 * cos(7 * a) + 0.17 * sin(11 * a)
		var rim := radius - (1.0 - scallop) * (0.012 if ferry else 0.051)
		if i == 0 or i == SEGMENTS:
			rim *= 0.81
		elif i == 1 or i == SEGMENTS - 1:
			rim *= 0.95
		var bend := 0.45 * sin(3 * a + phase) - 0.20
		for j in radii.size():
			var f: float = radii[j]
			var angle := a + f * 0.13 + sin(a * 4) * 0.038 + f * (1 - f) * bend
			var point := heart.lerp(Vector3(cos(angle), 0, sin(angle)) * rim, f)
			point.y = heights[j] + f * f * (0.042 * sin(5 * a) - 0.026 * cos(8 * a + phase))
			var col := Color(colors[j])
			if j > 1 and j < 9:
				col = col.darkened(0.12 * sin(3 * a + f) + 0.055 * cos(7 * a - f * 5 + phase))
				if i in RIBS:
					col = col.lerp(Color("94ae58"), 0.42 * (1.0 - f))
					point.y += 0.011 * (1.0 - f)
				elif i - 1 in RIBS:
					col = col.darkened(0.16 * (1.0 - f))
			var n := ring.size()
			var k := n - radii.size()
			if i > 0 and j > 0:
				if j > 1:
					_vertex(st, ring[k-1], ink[k-1])
					_vertex(st, point, col)
					_vertex(st, ring[n-1], ink[n-1])
				if j < radii.size() - 1:
					_vertex(st, ring[k-1], ink[k-1])
					_vertex(st, ring[k], ink[k])
					_vertex(st, point, col)
			ring.append(point)
			ink.append(col)
	# Attach details to actual mesh vertices so the curl and docking folds
	# carry their bases with them instead of floating above the blade.
	var stride := radii.size()
	var site := 86 + roundi(12.0 * sin(phase))
	_rosette(st, ring[site * stride + 6], 0.39 if ferry else 0.29, phase)
	if ferry:
		_rosette(st, ring[148 * stride + 6], 0.24, 1.37)
		_rosette(st, ring[(site - 8) * stride + 6], 0.17, 0.72)
	_dew(st, ring[135 * stride + 5], 0.077)
	_dew(st, ring[139 * stride + 5], 0.038)
	_dew(st, ring[43 * stride + 5], 0.052)
	_pad_meshes[key] = _surface(st, true)
	return _pad_meshes[key]


static func _rosette(st: SurfaceTool, root: Vector3, size: float, phase: float) -> void:
	# Open apricot outer petals, a tighter coral cup and a golden heart.
	for i in 12:
		var inner := i >= 7
		var a := phase + TAU * (i / 5.0 if inner else i / 7.0) + 0.11 * sin(i * 3.8)
		var out := Vector3(cos(a), 0, sin(a)) * size
		var across := out.cross(UP)
		var reach := (0.61 if inner else 1.0) + 0.07 * sin(a * 4.1)
		var rise := (0.79 if inner else 0.48) + 0.13 * cos(i * 2.4)
		for side: int in [-1, 1]:
			var last := root
			var edge := root
			var prev := Color("913723")
			for j in range(1, 6):
				var t := j / 5.0
				var width := sin(t * PI)
				var ridge := root + out * reach * t + UP * size * rise * t * t + across * (t * t * 0.10)
				var rim := ridge + (across * (0.31 * side) + UP * size * 0.12) * width
				var color := Color("a64731").lerp(Color("e6ad58") if inner else Color("edbd9e"), t)
				var shade := prev.darkened(0.27)
				if j > 1:
					_vertex(st, last, prev)
					_vertex(st, ridge if side > 0 else edge, color if side > 0 else shade)
					_vertex(st, edge if side > 0 else ridge, shade if side > 0 else color)
				if j < 5:
					_vertex(st, edge if side > 0 else ridge, shade if side > 0 else color)
					_vertex(st, ridge if side > 0 else edge, color if side > 0 else shade)
					_vertex(st, rim, color.darkened(0.27))
				last = ridge
				edge = rim
				prev = color
	for i in 10:
		var a := i * TAU / 10
		var b := (i + 1) * TAU / 10
		var left := root + Vector3(cos(a), 1.15, sin(a)) * size * 0.24
		var right := root + Vector3(cos(b), 1.15, sin(b)) * size * 0.24
		_vertex(st, root, Color("a64b18"))
		_vertex(st, right, Color("bd6613"))
		_vertex(st, left, Color("db851a"))
		_vertex(st, root + UP * size * 0.40, Color("ffcb51"))
		_vertex(st, left, Color("db851a"))
		_vertex(st, right, Color("e49d1f"))


static func _dew(st: SurfaceTool, center: Vector3, radius: float) -> void:
	var gleam := center + Vector3(-0.21, 0.87, -0.08) * radius
	for i in 12:
		var a := TAU * i / 12
		var b := TAU * (i + 1) / 12
		var left := Vector3(cos(a), 0, sin(a)) * radius
		var right := Vector3(cos(b), 0, sin(b)) * radius
		var p := center + left * 0.82 + UP * radius * 0.48
		var q := center + right * 0.82 + UP * radius * 0.48
		var water := Color("277976")
		var glint := Color("a1d9cc")
		_vertex(st, gleam, Color("f3fbda"))
		_vertex(st, p, glint)
		_vertex(st, q, glint)
		_vertex(st, p, glint)
		_vertex(st, center + left, water)
		_vertex(st, center + right, water)
		_vertex(st, p, glint)
		_vertex(st, center + right, water)
		_vertex(st, q, glint)
