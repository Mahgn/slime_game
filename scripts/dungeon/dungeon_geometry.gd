extends SlimeKeepersWorldGeometry

# Authored masonry interiors for one fixed diagonal camera.
const ART_KIT := preload("res://scripts/keepers/keepers_facility_details.gd")
const FLOOR := preload("res://shaders/keepers/dungeon_flagstone.gdshader")
const LAYOUT := preload("res://scripts/dungeon/dungeon_layout.gd")
const WALL_WIDTH := 0.78
const MASONRY := preload("res://shaders/keepers/dungeon_masonry.gdshader")
const GHOST_MASONRY := preload("res://shaders/keepers/dungeon_masonry_ghost.gdshader")
const ATMOSPHERE := preload("res://scripts/dungeon/dungeon_atmosphere.gd")
const GRAPHIC_FLOOR := preload("res://shaders/keepers/dungeon_graphic_floor.gdshader")
const GRAPHIC_MASONRY := preload("res://shaders/keepers/dungeon_graphic_masonry.gdshader")
const GRAPHIC_GHOST := preload("res://shaders/keepers/dungeon_graphic_masonry_ghost.gdshader")
const MYSTERY_PROP := preload("res://shaders/keepers/dungeon_mystery_prop.gdshader")
var corridor_nodes: Array[Node3D] = []
var portal_sections: Array[Dictionary] = []
const FLOOR_DEPTH := 0.65
var structural_sections: Array[Dictionary] = []
var review_anchors: Dictionary = {}
var _masonry: ShaderMaterial
var _art_kit: Node3D

func build_world(rooms: Dictionary, connections: Array) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	room_nodes.clear()
	corridor_nodes.clear()
	structural_sections.clear()
	portal_sections.clear()
	review_anchors.clear()
	for id: String in rooms:
		var shell: Node3D = get_script().new()
		shell.name = "Room_"+id
		add_child(shell)
		shell.position = rooms[id].center
		shell._build_authored_room(id,rooms[id])
		room_nodes[id] = shell
		structural_sections.append_array(shell.structural_sections)
		portal_sections.append_array(shell.portal_sections)
		review_anchors[id] = shell.review_anchors[id]
	for connection: Dictionary in connections:
		if connection.get("doorway",false):
			corridor_nodes.append(null)
			continue
		var hall: Node3D = get_script().new()
		hall.name = "Passage_"+connection.a+"_"+connection.b
		add_child(hall)
		hall._theme = "entry"
		hall._run_materials()
		hall._masonry = ShaderMaterial.new()
		hall._masonry.shader = MASONRY
		hall._build_corridor(connection)
		hall._flush_batches()
		var passage_magic := ATMOSPHERE.new()
		hall.add_child(passage_magic)
		passage_magic.build_corridor(connection)
		corridor_nodes.append(hall)
		structural_sections.append_array(hall.structural_sections)
	set_meta("architecture","closed_masonry_rooms")
	set_meta("physical_open_edges",false)

func focus_room(id: String, corridor: int, hero: Vector3, ink_ready: bool) -> void:
	for key: String in room_nodes: room_nodes[key].visible = key == id
	for index: int in corridor_nodes.size():
		if is_instance_valid(corridor_nodes[index]): corridor_nodes[index].visible = index == corridor
	if not ink_ready: return
	for section: Dictionary in structural_sections:
		if not section.node.is_visible_in_tree(): continue
		var opacity := 0.125 if section.dithered or _section_occludes(section,hero) else 1.0
		for mesh: MeshInstance3D in section.node.find_children("*","MeshInstance3D",false,false):
			_section_material(mesh,opacity)
	# Whole portal sections fade near a threshold, leaving the solid arch
	# intact for physics. No moving hole, circle mask or missing collision.
	for portal: Dictionary in portal_sections:
		var opacity := 0.125 if portal.near or hero.distance_to(portal.point)<2.4 else 1.0
		for mesh: MeshInstance3D in portal.node.find_children("*","MeshInstance3D",true,false):
			_section_material(mesh,opacity)

func _section_material(mesh: MeshInstance3D, opacity: float) -> void:
	if not mesh.has_meta(&"opaque_section_material"):
		mesh.set_meta(&"opaque_section_material",mesh.material_override)
		var ghost: ShaderMaterial = mesh.material_override.duplicate()
		ghost.shader = GRAPHIC_GHOST if ghost.shader==GRAPHIC_MASONRY else GHOST_MASONRY
		mesh.set_meta(&"ghost_section_material",ghost)
	var ghosted := opacity<1.0
	var wanted: Material = mesh.get_meta(&"ghost_section_material") if ghosted else mesh.get_meta(&"opaque_section_material")
	if mesh.material_override != wanted:
		mesh.material_override = wanted
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghosted else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _section_occludes(section: Dictionary, hero: Vector3) -> bool:
	for offset: Vector2 in [Vector2.ZERO,Vector2(0.6,0),Vector2(-0.6,0),Vector2(0,0.6),Vector2(0,-0.6)]:
		var from := Vector2(hero.x,hero.z)+offset
		var crossing: Variant = Geometry2D.segment_intersects_segment(from,from+Vector2(8,8),section.a,section.b)
		if crossing == null: continue
		var y: float = hero.y+0.07+((crossing as Vector2).x-from.x)*13.9/12.0
		if y>0 and y<float(section.height)+0.3: return true
	return false

func _build_authored_room(id: String, room: Dictionary) -> void:
	_world_id = id
	_world_room = room
	_theme = id
	_run_materials()
	_floor_tone = ATMOSPHERE.floor_color(id)
	_masonry = ShaderMaterial.new()
	_masonry.shader = MASONRY
	_tile.shader = FLOOR
	_tile.set_shader_parameter("tile_color",_floor_tone)
	_tile.set_shader_parameter("room_kind",{"entry":0,"barracks":1,"spring":2,"cistern":3,"furnace":4,"archive":5,"hub":6,"summit":7}[id])
	if id=="barracks":
		_tile.shader = GRAPHIC_FLOOR
		_masonry.shader = GRAPHIC_MASONRY
	set_meta("room_id",id)
	set_meta("footprint",room.footprint)
	_build_authored_floor()
	_build_open_boundary()
	_art_kit = ART_KIT.new()
	_art_kit.name = "RoomEquipment"
	add_child(_art_kit)
	_art_kit.prepare()
	if id=="barracks":
		_art_kit._wood.shader = MYSTERY_PROP
		_art_kit.burlap.shader = MYSTERY_PROP
	_dress_room()
	_art_kit.finish()
	_room_lights()
	var magic := ATMOSPHERE.new()
	add_child(magic)
	magic.build_room(id,room)
	if room.has("reward_position"): _world_reward()
	_flush_batches()
	var anchors: Array[Vector3] = [room.spawn,room.review_anchor]
	for port: Dictionary in room.ports.values(): anchors.append(port.position-port.normal*1.4)
	review_anchors[id] = anchors

func _build_authored_floor() -> void:
	var polygon: PackedVector2Array = _world_room.footprint
	if _world_id == "cistern":
		for bounds: Rect2 in [Rect2(-30,-30,28,60),Rect2(2,-30,28,60),Rect2(-2,-30,4,27.7),Rect2(-2,4.7,4,25.3),Rect2(-2,2.3,0.8,2.4),Rect2(1.2,2.3,0.8,2.4)]:
			for part: PackedVector2Array in Geometry2D.intersect_polygons(polygon,_rectangle(bounds.position.x,bounds.end.x,bounds.position.y,bounds.end.y)):
				_flat_floor("ReservoirWalk",part,0,FLOOR_DEPTH,_tile)
		_rect("PoolBottom",-2,2,-2.3,2.3,-0.55,0.4,_basin_tile)
		_prism("PoolReturnRamp",_rectangle(-1.2,1.2,2.3,4.7),PackedFloat32Array([-0.55,-0.55,0,0]),0.3,Color.WHITE,_tile,true)
		_water = ShaderMaterial.new()
		_water.shader = WATER_SHADER
		_water.set_shader_parameter("water_color",Color(0.055,0.22,0.27))
		_rect("ReservoirWater",-1.92,1.92,-2.22,2.22,-0.46,0.006,_water,false)
		for side: float in [-1,1]:
			_box("PoolCoping",Vector3(side*2.08,0.08,0),Vector3(0.16,0.16,4.76),Color("758e80"),_masonry,true,0.025)
		_box("PoolRearCoping",Vector3(0,0.08,-2.38),Vector3(4.32,0.16,0.16),Color("758e80"),_masonry,true,0.025)
	else:
		_flat_floor("RoomFlagstones",polygon,0,FLOOR_DEPTH,_tile)
	# Floor collision is a solid volume; only its upper surface is rendered.
	# A black silhouette around the room replaces exposed platform sides.

func _flat_floor(label: String, polygon: PackedVector2Array, y: float, depth: float, material: Material) -> void:
	var heights := PackedFloat32Array()
	heights.resize(polygon.size())
	heights.fill(y)
	var tint := _wall_tone.darkened(0.35) if material is StandardMaterial3D else Color.WHITE
	_prism(label,polygon,heights,depth,tint,material,false)
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 2
	add_child(body)
	for part: PackedVector2Array in Geometry2D.decompose_polygon_in_convex(polygon):
		var vertices := PackedVector3Array()
		for point: Vector2 in part:
			vertices.append(Vector3(point.x,y,point.y))
			vertices.append(Vector3(point.x,y-depth,point.y))
		var shape := CollisionShape3D.new()
		var solid := ConvexPolygonShape3D.new()
		solid.points = vertices
		shape.shape = solid
		body.add_child(shape)

func _build_open_boundary() -> void:
	var polygon: PackedVector2Array = _world_room.footprint
	for index: int in polygon.size():
		var a := polygon[index]
		var b := polygon[(index+1)%polygon.size()]
		var length := a.distance_to(b)
		var direction := (b-a)/length
		var openings: Array[Vector2] = []
		var cuts: Array[float] = [0,length]
		for port: Dictionary in _world_room.ports.values():
			var at: Vector3 = port.position-_world_room.center
			var point := Vector2(at.x,at.z)
			var along := (point-a).dot(direction)
			if point.distance_to(a+direction*along)>0.04 or along<0 or along>length: continue
			var opening := Vector2(maxf(0,along-float(port.width)*0.5),minf(length,along+float(port.width)*0.5))
			openings.append(opening)
			cuts.append(opening.x)
			cuts.append(opening.y)
		cuts.sort()
		for part: int in range(cuts.size()-1):
			var midpoint := (cuts[part]+cuts[part+1])*0.5
			var open := false
			for opening: Vector2 in openings: open = open or (midpoint>opening.x and midpoint<opening.y)
			if not open: _world_wall("RoomMasonry",a+direction*cuts[part],a+direction*cuts[part+1],3.05)
	for port: Dictionary in _world_room.ports.values(): _door_frame(port)

func _world_wall(label: String, a: Vector2, b: Vector2, height: float, base_y: float = 0.0) -> void:
	var length := a.distance_to(b)
	if length<0.035: return
	# Corridor masonry grows outward to preserve its clear width. Room walls
	# share the boundary plane, so adjacent shells have the same solid wall.
	var outward := Vector2(b.y-a.y,a.x-b.x).normalized()*WALL_WIDTH*0.5 if _world_id.is_empty() else Vector2.ZERO
	a += outward
	b += outward
	if _masonry == null:
		_masonry = ShaderMaterial.new()
		_masonry.shader = MASONRY
	var yaw := -atan2(b.y-a.y,b.x-a.x)
	var middle := (a+b)*0.5
	var section := SlimeKeepersGeometry.new()
	section.name = label
	add_child(section)
	var surface: ShaderMaterial = _masonry.duplicate()
	var near_side := Vector2(b.y-a.y,a.x-b.x).dot(Vector2.ONE)>0.01
	surface.set_shader_parameter("section_opacity",1.0)
	section._box("SolidMortar",Vector3(middle.x,base_y+height*0.5,middle.y),Vector3(length,height,WALL_WIDTH-0.035),_wall_tone.darkened(0.24),surface,false,0.01,yaw)
	var rows := maxi(1,roundi(height/0.48))
	for row: int in rows:
		var module := 1.2
		var start := -module*0.5 if row%2 else 0.0
		while start<length:
			var lo := maxf(0,start)
			var hi := minf(length,start+module)
			if hi-lo>0.03:
				var point := a.lerp(b,(lo+hi)*0.5/length)
				section._box("DressedAshlar",Vector3(point.x,base_y+(float(row)+0.5)*height/rows,point.y),Vector3(hi-lo-0.022,height/rows-0.022,WALL_WIDTH),_wall_tone.lightened(0.07+0.025*float((row+int(start*7))%3)),surface,false,0.035,yaw)
			start += module
	section._box("DarkWallCrown",Vector3(middle.x,base_y+height+0.035,middle.y),Vector3(length,0.18,WALL_WIDTH+0.16),Color("142a27"),surface,false,0.025,yaw)
	section._flush_batches()
	for mesh: MeshInstance3D in section.find_children("*","MeshInstance3D",false,false):
		var body := StaticBody3D.new()
		body.name = "VisibleMasonryCollision"
		body.collision_layer = 1
		body.collision_mask = 2
		section.add_child(body)
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		body.add_child(shape)
		structural_sections.append({"node":section,"body":body,"point":global_position+Vector3(middle.x,base_y,middle.y),"normal":Vector3(b.y-a.y,0,a.x-b.x).normalized(),"room_id":_world_id,"height":height,"dithered":near_side,"a":a+Vector2(global_position.x,global_position.z),"b":b+Vector2(global_position.x,global_position.z)})

func _door_frame(port: Dictionary) -> void:
	var at: Vector3 = port.position-_world_room.center
	var normal: Vector3 = port.normal
	var tangent := Vector3(-normal.z,0,normal.x)
	var near_side := normal.dot(Vector3(1,0,1))>0.0
	var yaw := -atan2(tangent.z,tangent.x)
	var portal := SlimeKeepersGeometry.new()
	portal.name = "ArchedPortal"
	add_child(portal)
	var surface: ShaderMaterial = _masonry.duplicate()
	surface.set_shader_parameter("section_opacity",1.0)
	# The arch bridges above the player's charged jump envelope. Its seven
	# separate voussoirs read as a masonry doorway, rather than two stumps.
	for side: float in [-1,1]:
		var foot := at+tangent*side*(float(port.width)*0.5+0.16)
		for row: int in 5:
			portal._box("PortalJambStone",foot+Vector3.UP*(0.25+row*0.5),Vector3(0.48,0.48,0.94),_wall_tone.lightened(0.24),surface,true,0.065,yaw)
		# Open red planked leaves sit against the jamb, never across the path.
		for board: int in 6:
			var leaf := foot-normal*(0.13+board*0.22)+tangent*side*0.11+Vector3.UP*1.20
			portal._box("OpenRedDoorPlank",leaf,Vector3(0.16,2.30,0.21),Color("a12f21"),surface,true,0.018,yaw)
		for y: float in [0.48,1.68]:
			portal._box("DoorIronBand",foot-normal*0.68+tangent*side*0.22+Vector3.UP*y,Vector3(0.11,0.15,1.40),Color("72786c"),surface,false,0.025,yaw)
	var radius := float(port.width)*0.5+0.15
	for index: int in 9:
		var angle := (float(index)+0.5)*PI/9.0
		var point := at+tangent*(cos(angle)*radius)+Vector3.UP*(2.22+sin(angle)*0.60)
		portal._box("ArchVoussoir",point,Vector3(0.71,0.48,0.96),_wall_tone.lightened(0.25+0.025*(index%2)),surface,true,0.065,yaw,Vector3(0,0,cos(angle)*-0.24))
	portal._flush_batches()
	portal_sections.append({"node":portal,"point":global_position+at,"near":near_side})
	_box("WornThreshold",at+Vector3(0,0.012,0),Vector3(float(port.width),0.024,0.94),_wall_tone.lightened(0.13),_masonry,false,0.02,yaw)

func _build_corridor(connection: Dictionary) -> void:
	_tile.shader = FLOOR
	_tile.set_shader_parameter("tile_color",ATMOSPHERE.floor_color("corridor"))
	var half := float(connection.width)*0.5
	var polygon := PackedVector2Array()
	var path: Array = connection.path
	for index: int in range(path.size()-1):
		var a: Vector3 = path[index]
		var b: Vector3 = path[index+1]
		var along := Vector2(b.x-a.x,b.z-a.z).normalized()
		var across := Vector2(-along.y,along.x)*half
		var start := Vector2(a.x,a.z)
		var finish := Vector2(b.x,b.z)
		polygon = _union(polygon,PackedVector2Array([start-across,finish-across,finish+across,start+across]))
		if index<path.size()-2: polygon = _union(polygon,_rectangle(b.x-half,b.x+half,b.z-half,b.z+half))
	# A drive occupies a real niche in the corridor wall. Keeping a full wall
	# behind the old open-edge mounting would put masonry in the shot path.
	for spec: Dictionary in LAYOUT.mechanisms(0).gates:
		if String(spec.name) == "WaterDrive": continue
		var at: Vector3 = spec.position
		for index: int in range(path.size()-1):
			var a: Vector3 = path[index]
			var b: Vector3 = path[index+1]
			if absf(a.x-b.x)>0.01 or absf(at.x-a.x)>0.01 or at.z<minf(a.z,b.z) or at.z>maxf(a.z,b.z): continue
			polygon = _union(polygon,_rectangle(at.x+half-0.03,at.x+half+1.3,at.z-1.2,at.z+1.2))
	var signed_area := 0.0
	for i: int in polygon.size(): signed_area += polygon[i].cross(polygon[(i+1)%polygon.size()])
	if signed_area<0.0: polygon.reverse()
	_flat_floor("StonePassage",polygon,0,FLOOR_DEPTH,_tile)
	var first: Vector3 = path[0]
	var last: Vector3 = path[-1]
	for index: int in polygon.size():
		var a := polygon[index]
		var b := polygon[(index+1)%polygon.size()]
		var midpoint := (a+b)*0.5
		if midpoint.distance_to(Vector2(first.x,first.z))<0.04 or midpoint.distance_to(Vector2(last.x,last.z))<0.04: continue
		_world_wall("PassageMasonry",a,b,3.05)
	var middle: Vector3 = (path[0]+path[1])*0.5
	var direction: Vector3 = (path[1]-path[0]).normalized()
	var edge := Vector3(-absf(direction.z),0,-absf(direction.x))*(half-0.15)
	var lamp := middle+edge+Vector3.UP*1.95
	_cylinder("PassageSconce",lamp,0.15,0.10,0.16,COPPER,_metal,false,8)
	_cylinder("PassageFlame",lamp+Vector3.UP*0.16,0.06,0.10,0.28,Color("ffd174"),_flame,false,8)
	_light(lamp-edge.normalized()*0.55,Color("ffba5c"),1.26,6.0,false)

func _dress_room() -> void:
	match _world_id:
		"entry":
			# A sealed intake is a large red silhouette on the rear side wall.
			# The physical masonry behind it is permanent; the usable exit is north.
			for board: int in 9:
				var offset := -1.12+board*0.28
				var height := 2.10+0.65*sqrt(maxf(0.0,1.0-pow(offset/1.30,2)))
				_box("SealedIntakePlank",Vector3(-4.35,height*0.5,-0.5+offset),Vector3(0.14,height,0.26),Color("a53525"),_masonry,false,0.025)
			for y: float in [0.55,1.65]:
				_box("IntakeIronBinding",Vector3(-4.24,y,-0.5),Vector3(0.12,0.17,2.70),Color("7b7e70"),_masonry,false,0.035)
			for z: float in [-2.03,1.03]:
				_box("IntakeStoneJamb",Vector3(-4.46,1.37,z),Vector3(0.88,2.74,0.45),_wall_tone.lightened(0.26),_masonry,true,0.07)
			for i: int in 5:
				var at := Vector3(-3.75+sin(i*2.7)*0.40,0.16,0.2+cos(i*1.8)*0.50)
				_box("FallenIntakeStone",at,Vector3(0.38+float(i%3)*0.12,0.32,0.40),_wall_tone.lightened(0.12),_masonry,true,0.06,i*0.7)
			_art_kit.rest_bench(Vector3(2.6,0,-2.9))
			_art_kit.coopered_barrel(Vector3(3.8,0,1.1),0.38,0.85)
		"barracks":
			_trough(Vector3(3.3,0,-3.4),2.6)
			_art_kit.coopered_barrel(Vector3(-3.7,0,-3.6),0.53,1.15)
			_art_kit._sack(Vector3(-2.6,0,-3.8),0.50,0.75)
			_art_kit.cargo_crate(Vector3(3.6,0.4,3.5),Vector3(1.3,0.8,1.0))
			_art_kit._sack(Vector3(2.4,0,3.5),0.40,0.65)
		"spring":
			_nest(Vector3(-3.4,0,-2.6))
			_nest(Vector3(3.6,0,0.5))
			_art_kit.fern(Vector3(-3.4,0,2.5),0.8,0.5)
			for i: int in 5:
				_pipe(Vector3(-4.65,0.7,-3.5+float(i)*0.3),Vector3(-2.4,1.7+float(i)*0.15,-3.85),0.014,Color("a6b2a0"))
		"cistern":
			_art_kit.pump(Vector3(-4.7,0,-4.7))
			_art_kit.coopered_barrel(Vector3(4.9,0,-4.9),0.48,1.0)
			_art_kit.conduit([Vector3(-4.7,0.6,-4.7),Vector3(-4.7,-0.8,-4.7),Vector3(-2.3,-0.8,-1.0),Vector3(-2.3,-0.42,-1.0)],0.18,Color("698779"))
			for i: int in 5:
				_box("DrainGrateSlat",Vector3(3.0+float(i)*0.23,0.035,-4.8),Vector3(0.10,0.07,0.9),TRIM,_metal,false,0.01)
		"furnace":
			_garden_bed(Vector3(-3.7,0,1.9),Vector2(1.35,3.3))
			_garden_bed(Vector3(3.7,0,-3.4),Vector2(1.35,2.0))
			_art_kit.coopered_barrel(Vector3(3.8,0,3.8),0.43,0.85)
			_art_kit.fern(Vector3(-3.9,0,-3.9),1.2,1.3)
		"archive":
			_art_kit.archive_cabinet(Vector3(-_world_room.half.x+0.85,0,2.2),2.7)
			_art_kit.workbench(Vector3(2.8,0,-3.5),2.0,"archive")
			_art_kit.work_mat(Vector3(0,0,1),Vector2(2.1,2.5),Color("69534c"))
		"hub":
			_art_kit.workbench(Vector3(-3.3,0,-3.8),3.4,"workshop")
			_art_kit.gear_rack(Vector3(4.3,0,2.0))
			_art_kit.coopered_barrel(Vector3(-4.8,0,3.7),0.48,0.95)
			_art_kit.cargo_crate(Vector3(4.5,0.38,-3.6),Vector3(1.3,0.76,1.2))
		"summit":
			_box("ExitSluiceDoor",Vector3(0,1.45,-6.40),Vector3(3.4,2.9,0.16),Color("7f463a"),_wood,true,0.025)
			for x: float in [-2.05,2.05]:
				_box("ExitSluicePier",Vector3(x,1.55,-6.35),Vector3(0.65,3.1,0.7),_wall_tone.lightened(0.22),_masonry,true,0.07)
			for y: float in [0.55,1.6,2.65]:
				_box("ExitDoorBinding",Vector3(0,y,-6.27),Vector3(3.45,0.13,0.10),TRIM,_metal,false,0.02)
			_art_kit.valve_wheel(Vector3(0,1.7,-6.10),0.62)
			for x: float in [-5.5,5.5]:
				_box("TrialButtress",Vector3(x,1.3,-4.8),Vector3(0.85,2.6,0.9),_wall_tone,_masonry,true,0.08)

func _trough(at: Vector3, width: float) -> void:
	_box("FeedingTroughBase",at+Vector3.UP*0.14,Vector3(width,0.28,1.1),Color("605f43"),_masonry,true,0.08)
	for z: float in [-0.46,0.46]:
		_box("FeedingTroughLip",at+Vector3(0,0.47,z),Vector3(width,0.38,0.17),Color("69716b"),_masonry,true,0.055)
	for x: float in [-width*0.5,width*0.5]:
		_box("TroughEnd",at+Vector3(x,0.47,0),Vector3(0.18,0.38,1.1),Color("69716b"),_masonry,true,0.055)
	for i: int in 7:
		_cylinder("FeedPile",at+Vector3(-width*0.37+i*width*0.12,0.36,sin(i*2.0)*0.17),0.17,0.23,0.18,Color("636b59"),_stone,false,8)

func _garden_bed(at: Vector3, size: Vector2) -> void:
	_box("GardenBed",at+Vector3.UP*0.22,Vector3(size.x,0.44,size.y),Color("697157"),_masonry,true,0.07)
	_box("GardenSoil",at+Vector3.UP*0.45,Vector3(size.x-0.15,0.03,size.y-0.15),Color("353e2d"),_stone,false,0.01)
	for i: int in 6:
		var p := at+Vector3(sin(i*4.0)*size.x*0.28,0.47,-size.y*0.35+i*size.y*0.14)
		_cylinder("MushroomStem",p+Vector3.UP*0.22,0.055,0.07,0.44,Color("a5b09a"),_stone,false,8)
		var cap := SphereMesh.new()
		cap.radius = 0.26
		cap.height = 0.22
		cap.radial_segments = 12
		cap.rings = 6
		_emit("MushroomCap",_color_mesh(cap,Color("9aa56d")),Transform3D(Basis.IDENTITY,p+Vector3.UP*0.47),_stone,false)

func _nest(at: Vector3) -> void:
	_cylinder("NestRim",at+Vector3.UP*0.11,0.7,0.82,0.22,Color("667752"),_masonry,true,10)
	for i: int in 5:
		var egg := SphereMesh.new()
		egg.radius = 0.20
		egg.height = 0.50
		egg.radial_segments = 10
		egg.rings = 6
		_emit("BroodEgg",_color_mesh(egg,Color("b5c990")),Transform3D(Basis.IDENTITY,at+Vector3(sin(i*TAU/5)*0.36,0.40,cos(i*TAU/5)*0.36)),_stone,false)

func _room_lights() -> void:
	var half: Vector2 = _world_room.half
	# Warm sconces remain visible sources; the accepted living-magic fill
	# keeps the play floor readable between these smaller pools of light.
	for side: float in [-1,1]:
		var at := Vector3(-half.x+0.58,1.95,-half.y*0.42) if side<0 else Vector3(half.x-1.15,1.95,-half.y+0.58)
		_box("WallLampBracket",at+Vector3(0,-0.30,-0.08),Vector3(0.16,0.70,0.28),COPPER,_metal,false,0.025)
		_cylinder("WallLampBowl",at,0.22,0.14,0.20,COPPER,_metal,false,8)
		_cylinder("WallLampFlame",at+Vector3.UP*0.18,0.085,0.15,0.34,Color("ffd174"),_flame,false,8)
		var inward := Vector3(0.65,0.25,0) if side<0 else Vector3(0,0.25,0.65)
		_light(at+inward,Color("e2c08e") if _world_id=="barracks" else Color("ffba5c"),0.65 if _world_id=="barracks" else 1.68,6.0 if _world_id=="barracks" else 7.5,true)
	_light(Vector3(0,3.8,0),Color("809eaf") if _world_id=="barracks" else Color("d1a260"),0.42 if _world_id=="barracks" else 0.455,maxf(half.x,half.y)*1.65,false)
	if _world_id == "cistern": _light(Vector3(0,0.4,0),Color("7bada4"),0.385,4.0,false)
