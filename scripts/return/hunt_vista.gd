extends Node3D
## An intermediate skyline seen from the landing. The ordinary horizon,
## its two filtered strips and the garden's depth buffer stay untouched.
const Horizon = preload("res://scripts/return/horizon.gd")
const VISTA = preload("res://shaders/return/hunt_vista.gdshader")
const CLOUD_SEA = preload("res://shaders/return/hunt_cloud_sea.gdshader")
const LOOKOUT := Vector2(18.5,-33)
const FLIGHT_DEPTH := 30.0 # The camera tracks the action at 26 m.
var _layers: Array[ShaderMaterial] = []
var _sea := MeshInstance3D.new()
var _mist := ShaderMaterial.new()


func build(game) -> void:
	# Borrow the chapter's stone, orchard and whitewater geometry. This
	# generator never enters the tree or creates its own sky or viewports.
	var h := Horizon.new()
	h._rng.seed = 198215
	# During the climb the camera can see right across the playable map.
	# Carry the real sky forward through the fog, behind the three vista layers.
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	_sea.mesh = quad
	_mist.shader = CLOUD_SEA
	_mist.set_shader_parameter("cloud_lattice",Horizon._cloud_lattice())
	h._backdrop(_sea,_mist,Material.RENDER_PRIORITY_MIN+1)
	add_child(_sea)
	for site in [Vector3(23,148,0.38),Vector3(524,108,0.19),Vector3(645,92,0.42),
			Vector3(719,85,0.18),Vector3(814,119,0.34),Vector3(862,101,0.13),
			Vector3(1020,197,0.27),Vector3(1092,172,0.49),Vector3(1174,93,0.19)]:
		h._rock(site.x,site.y,site.z,148,15 if site.z>0.33 else 0)
		if site.z>0.3:
			h._tree(25,92)
	_cloud(h,750,202,425,66)
	_cloud(h,1140,240,311,70)
	_layer(h,0.33)

	# The aqueduct leads towards open sky. Leave the gap to the east
	# uninterrupted so the animal can cross in silhouette.
	h._arcade(587,299,1.04,2)
	h._rock(555,295,0.89,128,14)
	h._tree(28,85)
	h._rock(761,303,0.73,145,18)
	h._tree(27,61)
	h._rock(867,273,0.22,123)
	h._rock(1230,271,0.58,145,13)
	h._column(-26,61,9)
	h._tree(12,82)
	h._rock(1158,229,0.21,132)
	_cloud(h,620,437,355,96)
	_cloud(h,1181,408,410,85)
	_layer(h,0.68)

	h._rock(52,341,1.31,168,23)
	h._arch(12,-5,57,14)
	h._tree(-42,73)
	h._rock(122,381,0.32,142)
	h._rock(1214,469,1.48,155,25)
	h._arch(-14,-4,46,11)
	h._tree(50,81)
	h._tree(-65,40)
	h._water(-56,7,187)
	h._rock(1062,510,0.32,132)
	h._rock(683,529,0.59,111,12)
	h._tree(-24,69,true)
	h._rock(768,559,0.16,132)
	_cloud(h,121,518,374,103)
	_cloud(h,728,618,403,84)
	_cloud(h,1259,638,378,113)
	_layer(h,1.0)
	h.free()
	frame(game,0.0)


func _cloud(h: Horizon, x: float, y: float, width: float, height: float) -> void:
	var base := h._points.size()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		h._points.append(Vector2(x,y)+corner*Vector2(width,height))
		h._motion.append(Vector2(10,0)+corner)
		h._colors.append(Color.WHITE)
	for id in [0,1,2,0,2,3]:
		h._indices.append(base+id)


func _layer(h: Horizon, proximity: float) -> void:
	var sheet := MeshInstance3D.new()
	var surface := ShaderMaterial.new()
	surface.shader = VISTA
	surface.set_shader_parameter("proximity",proximity)
	surface.set_shader_parameter("cloud_lattice",Horizon._cloud_lattice())
	sheet.mesh = h._batch(true)
	h._backdrop(sheet,surface,Material.RENDER_PRIORITY_MIN+2+_layers.size())
	add_child(sheet)
	_layers.append(surface)


func frame(game, strength: float, altitude := 0.0) -> void:
	strength = maxf(strength,altitude)
	visible = strength>0.0
	if not visible:
		return
	var shift := Vector2(game.target.x,game.target.z)-LOOKOUT
	_sea.visible = altitude>0.0
	var front := 0.0
	if _sea.visible:
		shift = Vector2(game.target.x+24.0,game.target.y-9.0)
		var sky: ShaderMaterial = game.world.sky
		var far: float = game.eye.far
		var span: float = far-game.eye.near
		front = (far-FLIGHT_DEPTH)/span
		_mist.set_shader_parameter("front",front)
		_mist.set_shader_parameter("range_m",Vector2(far,span))
		_mist.set_shader_parameter("lift",smoothstep(0.0,0.64,altitude))
		for key in ["skyline","scroll","drift","wind","evening","weather"]:
			_mist.set_shader_parameter(key,sky.get_shader_parameter(key))
	for surface in _layers:
		surface.set_shader_parameter("front",front)
		surface.set_shader_parameter("pan",shift*Vector2(13,9))
		surface.set_shader_parameter("wind",game.time)
		surface.set_shader_parameter("strength",strength)
