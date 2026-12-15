extends SlimeKeepersGeometry

# Room-owned presentation only. Static plants share batches; one transparent
# mesh carries the drifting motes. Nothing in this node changes physics.
const MOTES := preload("res://shaders/keepers/dungeon_magic_motes.gdshader")
const VEIL := preload("res://shaders/keepers/dungeon_room_veil.gdshader")
const LIVING_LIGHT := Color("93cfd8")
const OLD_GOLD := Color("dfc48b")
var magic_time := 0.0
var detail_anchors: Array[Dictionary] = []
var _glow: StandardMaterial3D
var _dust: ShaderMaterial
var _charm: Node3D
var _charm_at := Vector3.ZERO
var _pulse_lights: Array[OmniLight3D] = []
var _room: Dictionary = {}
var _mystery := false
var _veil: ShaderMaterial

static func floor_color(id: String) -> Color:
	return Color({"entry":"7b826d","barracks":"757c6a","spring":"61776b","cistern":"66736b","furnace":"6d7b61","archive":"777a78","hub":"7a7e70","summit":"7b867b"}.get(id,"626e6c"))

func _prepare(id: String) -> void:
	name = "LivingMagic"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_meta(&"atmosphere_region",id)
	_mystery = id=="barracks"
	_stone = _vertex_material(0.92)
	_glow = _vertex_material(0.85)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_to_group(&"dungeon_atmosphere")

func build_room(id: String, spec: Dictionary) -> void:
	_prepare(id)
	_room = spec
	var half: Vector2 = spec.half
	var clusters: Array = {
		"entry":[Vector3(-3.4,0,-2.9),Vector3(3.5,0,2.3),Vector3(3.9,0,-1.4)],
		"barracks":[Vector3(-4.7,0,2.0),Vector3(4.7,0,2.8),Vector3(-4.3,0,-5.0)],
		"spring":[Vector3(-4.5,0,2.6),Vector3(4.8,0,-3.0),Vector3(4.6,0,2.8)],
		"cistern":[Vector3(-5.1,0,-2.9),Vector3(5.2,0,1.8),Vector3(3.8,0,-5.9),Vector3(-3.3,0,5.8)],
		"furnace":[Vector3(-5.2,0,3.8),Vector3(5.2,0,0.4)],
		"archive":[Vector3(-4.2,0,-3.0),Vector3(3.8,0,2.8)],
		"hub":[Vector3(-4.8,0,1.8),Vector3(-3.8,0,4.6),Vector3(4.8,0,-2.1)],
		"summit":[Vector3(-5.7,0,-2.5),Vector3(5.7,0,-2.5),Vector3(-5.0,0,4.9),Vector3(4.8,0,4.8)]
	}[id]
	for at: Vector3 in clusters:
		if _floor_clear(at,0.58):
			_mushrooms(at,1.0 if _mystery else 0.85,Color("91adb9") if _mystery else LIVING_LIGHT)
			if detail_anchors.size()%2==0: _fern(at+Vector3(0.35,0,0.10),0.65)
	# Hanging growth stays on rear masonry, away from the door planes.
	for at: Vector3 in [Vector3(-half.x+0.65,2.85,-half.y*0.45),Vector3(half.x*0.55,2.85,-half.y+0.55)]:
		if _mystery: continue
		if _away_from_ports(at,1.65): _vine(at,1.6 if id=="archive" else 2.1)
	match id:
		"entry":
			_fern(Vector3(3.4,0,-2.6),0.65)
		"barracks":
			for index in 4: _part(Vector3(2.55+index*0.48,0.51,-3.4),Vector3(0.12,0.17,0.11),Color("818a74"))
			_overgrown_room()
		"spring":
			for index in 5: _part(Vector3(-4.45+index*0.38,1.0+index*0.12,-3.65),Vector3.ONE*0.045,Color("cadcd1"),_glow)
		"cistern":
			_water_flower(Vector3(-1.15,-0.40,-1.35))
			_water_flower(Vector3(1.10,-0.40,1.30))
			_old_charm(Vector3(-4.65,2.35,-4.62),0.46)
		"furnace":
			for at: Vector3 in [Vector3(-3.7,0.48,1.0),Vector3(-3.7,0.48,2.6),Vector3(3.7,0.48,-3.4)]: _mushrooms(at,1.05,Color("c8dbc1"))
		"archive": _old_charm(Vector3(2.8,1.75,-3.4),0.58)
		"hub": _old_charm(Vector3(-3.2,1.85,-3.7),0.55)
		"summit": _old_charm(Vector3(0,3.2,-6.15),0.65)
	var glow_at: Vector3 = clusters[0]+Vector3.UP*0.85
	_soft_light(glow_at,Color("90bdc6") if _mystery else LIVING_LIGHT,0.7 if _mystery else 0.8,5.0 if _mystery else 4.0)
	if id=="cistern": _soft_light(Vector3(0,0.8,0),LIVING_LIGHT,0.8,6.0)
	elif is_instance_valid(_charm): _soft_light(_charm_at,OLD_GOLD,0.65,4.0)
	_flush_batches()
	_build_motes(_room_mote_points(14 if id=="archive" else 18))

func build_corridor(connection: Dictionary) -> void:
	_prepare("corridor")
	var path: Array = connection.path
	var points: Array[Vector3] = []
	for index in range(path.size()-1):
		var a: Vector3 = path[index]
		var b: Vector3 = path[index+1]
		var direction := (b-a).normalized()
		var side := Vector3(-direction.z,0,direction.x)
		var middle := (a+b)*0.5
		if a.distance_to(b)>3.0: _mushrooms(middle+side*(float(connection.width)*0.5-0.48),0.55,LIVING_LIGHT)
		for sample in 4: points.append(a.lerp(b,(float(sample)+0.5)/4.0)+side*sin(sample*2.4)*0.60+Vector3.UP*(0.5+float(sample%3)*0.3))
	var first: Vector3 = (path[0]+path[1])*0.5
	_soft_light(first+Vector3.UP*1.0,LIVING_LIGHT,0.65,4.5)
	_flush_batches()
	_build_motes(points)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	magic_time = fmod(magic_time+delta,1024.0)
	if _dust!=null: _dust.set_shader_parameter("magic_time",magic_time)
	if _veil!=null: _veil.set_shader_parameter("magic_time",magic_time)
	if is_instance_valid(_charm):
		_charm.position = _charm_at+Vector3.UP*sin(magic_time*0.72)*0.055
		_charm.rotation.y = sin(magic_time*0.32)*0.05
	for index in _pulse_lights.size():
		_pulse_lights[index].light_energy = float(_pulse_lights[index].get_meta(&"base_energy"))*(1.0+sin(magic_time*0.65+index)*0.06)

func _overgrown_room() -> void:
	# Calcified roots belong to the rear masonry, never the door or combat lane.
	for path: Array in [
		[Vector3(-5.35,3.2,-4.9),Vector3(-5.25,2.65,-4.5),Vector3(-5.32,1.8,-4.0),Vector3(-5.20,0.8,-3.8),Vector3(-5.0,0.10,-3.3)],
		[Vector3(-5.25,2.65,-4.5),Vector3(-5.12,2.4,-3.6),Vector3(-5.20,1.6,-3.0)],
		[Vector3(1.7,3.2,-5.65),Vector3(2.5,2.9,-5.60),Vector3(3.2,2.45,-5.57),Vector3(3.7,1.55,-5.55),Vector3(4.6,0.20,-5.45)],
		[Vector3(2.5,2.9,-5.60),Vector3(3.4,2.95,-5.56),Vector3(4.4,2.7,-5.54),Vector3(4.9,1.9,-5.50)],
		[Vector3(3.7,1.55,-5.55),Vector3(3.4,1.05,-5.50),Vector3(2.8,0.55,-5.43)]]:
		for index in range(path.size()-1):
			var p0: Vector3=path[maxi(0,index-1)]
			var p1: Vector3=path[index]
			var p2: Vector3=path[index+1]
			var p3: Vector3=path[mini(path.size()-1,index+2)]
			var previous: Vector3=p1
			for segment in 5:
				var t:=float(segment+1)/5.0
				var point:=0.5*((2.0*p1)+(-p0+p2)*t+(2.0*p0-5.0*p1+4.0*p2-p3)*t*t+(-p0+3.0*p1-3.0*p2+p3)*t*t*t)
				_root_segment(previous,point,0.125-(float(index)+t)*0.024)
				previous=point
		for index in range(1,path.size()-1):
			var at: Vector3=path[index]
			var end: Vector3=at+Vector3(0.06,-0.55-float(index%2)*0.20,0.12)
			_root_segment(at,end,0.022)
	for at: Vector3 in [Vector3(-4.6,0,-4.5),Vector3(4.6,0,-4.7),Vector3(4.8,0,3.6)]:
		if not _floor_clear(at,0.6): continue
		detail_anchors.append({"kind":"mineral_growth","position":at,"radius":0.6})
		for leaf in 5:
			var angle := float(leaf)*1.3
			_part(at+Vector3(cos(angle)*0.25,0.22,sin(angle)*0.25),Vector3(0.09,0.42,0.06),Color("8a9c9d"),null,Vector3(0.3,angle,0.25))
	for index in 8:
		var at := Vector3(1.8+float(index)*0.42,2.85-float(index%3)*0.23,-5.52)
		_part(at,Vector3(0.045,0.24+float(index%2)*0.11,0.045),Color("6a7e83"),null,Vector3(0,0,sin(index)*0.18))
	# Translucent hanging growth repeats across the old wall, rather than
	# making one emblem carry the entire room's atmosphere.
	for index in 4:
		var at:=Vector3(2.0+float(index)*0.72,2.35-float(index%2)*0.40,-5.36)
		_root_segment(at+Vector3.UP*0.38,at+Vector3.UP*0.08,0.016)
		_part(at,Vector3(0.105,0.23,0.10),Color("668d9d"))
		_part(at+Vector3(0,-0.08,0.06),Vector3(0.055,0.11,0.045),Color("9abbbd"),_glow)
	var skylight := SpotLight3D.new()
	skylight.name = "ColdUpperLight"
	add_child(skylight)
	skylight.position = Vector3(-3.0,4.6,-4.0)
	skylight.look_at(to_global(Vector3(-0.8,0.1,-0.8)))
	skylight.light_color = Color("a6cdd4")
	skylight.light_energy = 3.3
	skylight.spot_range = 10.0
	skylight.spot_angle = 48.0
	skylight.spot_attenuation = 1.1
	skylight.shadow_enabled = true
	_build_veils()

func _root_segment(a: Vector3, b: Vector3, radius: float) -> void:
	var root_mesh := CylinderMesh.new()
	root_mesh.top_radius = radius*0.72
	root_mesh.bottom_radius = radius
	root_mesh.height = a.distance_to(b)
	root_mesh.radial_segments = 7
	root_mesh.rings = 1
	var basis := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	_emit("CalcifiedRoot",_color_mesh(root_mesh,Color("465f63")),Transform3D(basis,(a+b)*0.5),_stone,false)
	_part(b,Vector3.ONE*radius*0.85,Color("465f63"))

func _build_veils() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var right := Vector3(0.707107,0,-0.707107)
	var up := Vector3(-0.448056,0.773622,-0.448056)
	for at: Vector3 in [Vector3(-4.6,0.55,-4.2),Vector3(3.9,0.55,-4.9),Vector3(4.8,0.5,2.7)]:
		_veil_quad(tool,at-right*1.8-up*0.55,at+right*1.8-up*0.55,at+right*1.8+up*0.55,at-right*1.8+up*0.55,Color("a0adbc"),0.0)
	# This veil marks the same cone as the real spotlight; no floor light mask.
	var top := Vector3(-3.0,4.3,-4.0)
	var bottom := Vector3(-0.8,0.12,-0.8)
	_veil_quad(tool,bottom-right*2.1,bottom+right*2.1,top+right*0.35,top-right*0.35,Color(0.62,0.78,0.81,0.60),1.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "RoomAirVeil"
	mesh.mesh = tool.commit()
	_veil = ShaderMaterial.new()
	_veil.shader = VEIL
	mesh.material_override = _veil
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)

func _veil_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind: float) -> void:
	var positions: Array[Vector3] = [a,b,c,a,c,d]
	var uvs: Array[Vector2] = [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]
	for index in 6:
		tool.set_uv(uvs[index])
		tool.set_uv2(Vector2(0,kind))
		tool.set_color(color)
		tool.set_normal(Vector3.UP)
		tool.add_vertex(positions[index])

func _away_from_ports(at: Vector3, clearance: float) -> bool:
	for port: Dictionary in _room.get("ports",{}).values():
		var local: Vector3 = port.position-_room.center
		if Vector2(at.x-local.x,at.z-local.z).length()<clearance: return false
	return true

func _floor_clear(at: Vector3, radius: float) -> bool:
	for port: Dictionary in _room.ports.values():
		var local: Vector3 = port.position-_room.center
		if Vector2(at.x-local.x,at.z-local.z).length()<float(port.width)*0.5+radius: return false
	for index in 8:
		var angle := TAU*float(index)/8.0
		if not Geometry2D.is_point_in_polygon(Vector2(at.x,at.z)+Vector2(cos(angle),sin(angle))*radius,_room.footprint): return false
	var origin: Vector3 = _room.center
	for point: Vector3 in _room.walk_points+_room.enemy_spawns+[_room.spawn,_room.review_anchor]:
		if Vector2(at.x+origin.x-point.x,at.z+origin.z-point.z).length()<radius+0.65: return false
	return true

func _part(at: Vector3, size: Vector3, color: Color, material: Material = null, rotation := Vector3.ZERO) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	_emit("MagicGrowth",_color_mesh(sphere,color),Transform3D(Basis.from_euler(rotation).scaled(size),at),_stone if material==null else material,false)

func _mushrooms(at: Vector3, size: float, color: Color) -> void:
	detail_anchors.append({"kind":"mushrooms","position":at,"radius":size*0.58})
	for index in 3:
		var height := (0.36+float(index)*0.18)*size
		var base := at+Vector3(float(index-1)*0.29,0,float(index%2)*0.22)*size
		_part(base+Vector3.UP*height*0.5,Vector3(0.055,height*0.5,0.055),Color("b6bca0"))
		_part(base+Vector3.UP*height,Vector3(0.22+index*0.035,0.105,0.21+index*0.03)*size,color)
		_part(base+Vector3.UP*(height-0.02),Vector3(0.18,0.025,0.17)*size,color.darkened(0.10),_glow)

func _fern(at: Vector3, size: float) -> void:
	for index in 7:
		var angle := TAU*float(index)/7.0
		_part(at+Vector3(cos(angle)*0.23,0.24,sin(angle)*0.23)*size,Vector3(0.10,0.04,0.55)*size,Color("8a9a9c") if _mystery else (Color("668669") if index%2==0 else Color("87a77b")),null,Vector3(-0.38,angle+PI*0.5,0))

func _vine(at: Vector3, length: float) -> void:
	for index in 9:
		var point := at+Vector3(sin(index*0.7)*0.15,-length*float(index)/9.0,0.03)
		_part(point,Vector3(0.035,length/16.0,0.035),Color("586e52"))
		_part(point+Vector3(0.14 if index%2==0 else -0.14,0,0.06),Vector3(0.19,0.09,0.045),Color("52666a") if _mystery else Color("849877"),null,Vector3(0,0,0.5 if index%2==0 else -0.5))

func _water_flower(at: Vector3) -> void:
	_part(at,Vector3(0.30,0.025,0.25),Color("658f79"))
	for index in 5:
		var angle := TAU*float(index)/5.0
		_part(at+Vector3(cos(angle)*0.12,0.07,sin(angle)*0.12),Vector3(0.075,0.05,0.17),Color("c0d8d7"),null,Vector3(0,angle+PI*0.5,0))
	_part(at+Vector3.UP*0.11,Vector3.ONE*0.042,Color("e6debd"),_glow)

func _old_charm(at: Vector3, size: float) -> void:
	var art := SlimeKeepersGeometry.new()
	art.name = "OldCharm"
	add_child(art)
	art.position = at
	_charm = art
	_charm_at = at
	for radius: float in [size,size*0.68]:
		var ring := TorusMesh.new()
		ring.inner_radius = radius-0.016
		ring.outer_radius = radius+0.016
		ring.rings = 32
		ring.ring_segments = 6
		art._emit("CharmRing",art._color_mesh(ring,OLD_GOLD.darkened(0.13)),Transform3D(Basis.from_euler(Vector3(PI*0.5,0,0)),Vector3.ZERO),_stone,false)
	art._cylinder("CharmCrystal",Vector3(0,0.13,0),0.0,0.15,0.42,Color("bdcfc4"),_stone,false,5)
	art._cylinder("CharmCrystalTip",Vector3(0,-0.14,0),0.15,0.0,0.12,Color("9cbbaf"),_stone,false,5)
	for index in 6:
		var angle := TAU*float(index)/6.0
		var point := Vector3(cos(angle)*size,sin(angle)*size,0)
		art._cylinder("CharmPin",point,0.038,0.038,0.075,OLD_GOLD,_glow,false,5,Vector3(PI*0.5,0,0))
	art._flush_batches()
	art.set_process(false)

func _soft_light(at: Vector3, color: Color, energy: float, radius: float) -> void:
	_light(at,color,energy,radius,false)
	var light := get_child(get_child_count()-1) as OmniLight3D
	light.set_meta(&"base_energy",energy)
	_pulse_lights.append(light)

func _room_mote_points(count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	if _mystery:
		for index in 18: points.append(Vector3(-2.0+sin(index*2.7)*1.9,0.65+float(index%6)*0.37,-2.6+cos(index*1.8)*1.9))
		return points
	var half: Vector2 = _room.half
	for index in count*3:
		var at := Vector3(sin(index*7.13)*(half.x-0.8),0.45+fposmod(index*0.37,1.15),cos(index*3.71)*(half.y-0.8))
		if not Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),_room.footprint) or not _away_from_ports(at,1.6): continue
		points.append(at)
		if points.size()==count: break
	return points

func _build_motes(points: Array[Vector3]) -> void:
	if points.is_empty(): return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The main camera is fixed: these soft quads face its accepted diagonal.
	var right := Vector3(0.707107,0,-0.707107)
	var up := Vector3(-0.448056,0.773622,-0.448056)
	for index in points.size():
		var size := 0.026+float(index%3)*0.009
		for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			tool.set_uv(uv)
			tool.set_uv2(Vector2(index*1.31,0))
			tool.set_color(Color("c1bfce") if _mystery else (Color("d4dec4") if index%3==0 else LIVING_LIGHT))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(points[index]+right*(uv.x-0.5)*size*2.0+up*(uv.y-0.5)*size*2.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "QuietMagicMotes"
	mesh.mesh = tool.commit()
	_dust = ShaderMaterial.new()
	_dust.shader = MOTES
	if _mystery: _dust.set_shader_parameter("rising_motes",1.0)
	_dust.render_priority = 1
	mesh.material_override = _dust
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 0.2
	add_child(mesh)
