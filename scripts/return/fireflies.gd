extends MeshInstance3D
## One guide and its floating sparks share a single surface, including the glow.
## UV2.x distinguishes shells, wings and halos. UV2.y selects the left or right spark.

const HEIGHT := 0.96
const SHELL := 0
const WING := 1
const HALO := 2
const REFLECTIONS := 8 # Active lights on the same stone surface. See stone.gdshader.
static var _shape: ArrayMesh
var _light := ShaderMaterial.new()
var _age := 0.0
var _phase := 0.0
var _tempo := 1.0
var _player: CharacterBody3D
var _stone: ShaderMaterial
var _bearing := 0.0
var _alarm := Vector3.ZERO


func _init() -> void:
	if not _shape:
		_shape = _build()
	mesh = _shape
	_light.shader = preload("res://shaders/return/fireflies.gdshader")
	material_override = _light
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.8


func _ready() -> void:
	# Seed after placement so identical bridge sections have independent rhythms.
	_phase = float(hash(global_position) % 4096) * (TAU / 4096.0)
	_age = _phase
	_tempo = 1.0 + 0.14 * sin(7.0 * _age)
	_light.set_shader_parameter("phase", _phase)
	_light.set_shader_parameter("age", _age)
	# Gardens may belong to a bridge, an independent chapter or a test scene.
	var parent := get_parent()
	if "stone" in parent:
		_stone = parent.stone
	while parent:
		if "player" in parent and parent.player is CharacterBody3D:
			_player = parent.player
			break
		parent = parent.get_parent()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_age += delta * _tempo
		_light.set_shader_parameter("age", _age)
		if is_instance_valid(_player) and _player.is_inside_tree():
			_scatter(delta)


func _scatter(delta: float) -> void:
	var gap := global_position - (_player.global_position + Vector3.UP * 0.52)
	if _alarm == Vector3.ZERO and gap.length_squared() > 9.0:
		return
	var distance := gap.length()
	var across := Vector2(gap.x,gap.z)
	# Hold the escape heading while the slime passes directly underneath.
	if _alarm == Vector3.ZERO:
		_bearing = across.angle() if across.length_squared() > 0.01 else _phase
	elif distance < 2.7 and across.length_squared() > 0.65:
		var turn := clampf(angle_difference(_bearing,across.angle()),-1.0,1.0)
		_bearing += turn * (1.0-exp(-delta*2.7))
	_alarm.x = _response(_alarm.x,0.0,distance,delta)
	_alarm.y = _response(_alarm.y,-1.0,distance,delta)
	_alarm.z = _response(_alarm.z,1.0,distance,delta)
	var lead := _arc(0.0,_alarm.x)
	_light.set_shader_parameter("flight",lead)
	_light.set_shader_parameter("left_flight",_arc(-1.0,_alarm.y))
	_light.set_shader_parameter("right_flight",_arc(1.0,_alarm.z))
	if _stone:
		_reflect(lead)


func _response(level: float, side: float, distance: float, delta: float) -> float:
	var seed := _phase + side * 2.1
	var radius := 2.49 + 0.26 * cos(seed)
	var target := 1.0 - smoothstep(radius-1.11,radius,distance)
	# The sparks react at different distances and drift back more slowly than they flee.
	var rate := (10.4 if target > level else 2.35) * (1.0 + 0.19*sin(seed))
	var value := lerpf(level,target,1.0-exp(-delta*rate))
	return 0.0 if value < 0.001 and target == 0.0 else value


func _arc(side: float, level: float) -> Vector3:
	var seed := _phase * 2.0 + side * 2.3
	var t := _age * (3.4 + side * 0.65) + seed
	var angle := _bearing + side * 0.86 + 0.21*sin(t) + (1.0-level)*cos(seed)
	var reach := level * (1.77 + 0.30*sin(seed) + 0.13*cos(t*0.71))
	var lift := level * (0.82 + 0.27*cos(seed) + 0.12*sin(t*1.35)) + 0.34*sin(PI*level)
	return Vector3(cos(angle)*reach,lift,sin(angle)*reach)


func _reflect(offset: Vector3) -> void:
	# Keep the baked contact map intact. Only airborne guides displace a pool of light.
	var paths: Dictionary = _stone.get_meta(&"flight_paths",{})
	if offset == Vector3.ZERO:
		if not paths.erase(get_instance_id()):
			return
	else:
		paths[get_instance_id()] = Vector4(global_position.x,global_position.z,offset.x,offset.z)
	_stone.set_meta(&"flight_paths",paths)
	_stone.set_shader_parameter("flight_count",mini(paths.size(),REFLECTIONS))
	if not paths.is_empty():
		var entries := PackedVector4Array(paths.values())
		entries.resize(REFLECTIONS)
		_stone.set_shader_parameter("flights",entries)


static func _build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Blend the soft light behind the solid facets in the same draw.
	for spark: int in [0,-1,1]:
		surface.set_uv2(Vector2(HALO,spark))
		surface.set_color(Color.WHITE)
		var radius := 1.08 if spark == 0 else 0.24
		for corner: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),
				Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)]:
			surface.set_uv(corner)
			surface.add_vertex(Vector3(corner.x,corner.y,0) * radius)
	surface.set_uv(Vector2.ZERO)
	for side: int in [-1,1]:
		_shell(surface,side,Vector3.ZERO,Vector3.ONE * (0.034 if side < 0 else 0.025),
			Color("ffe07a"),Color("fffde3"))
		_wing(surface,side)
	_shell(surface,0,Vector3(0,0.082,0),Vector3(0.063,0.057,0.06),
		Color("875023"),Color("ffcc63"))
	_shell(surface,0,Vector3(0,-0.032,0),Vector3(0.095,0.119,0.085),
		Color("ff9c21"),Color("fffed4"))
	return surface.commit()


static func _shell(surface: SurfaceTool, spark: int, center: Vector3, size: Vector3,
		edge: Color, core: Color) -> void:
	surface.set_uv2(Vector2(SHELL,spark))
	# The ridge between the two caps catches the edge of the amber light.
	var count := 8 if spark == 0 else 5
	for face: int in [-1,1]:
		for i in count:
			surface.set_color(core)
			surface.add_vertex(center + Vector3(0,0,face * size.z))
			for j in [i,i+1]:
				var v := Vector2.from_angle(TAU*j/count)
				surface.set_color(edge.lerp(core,0.4 + 0.33*v.y))
				surface.add_vertex(center + Vector3(v.x*size.x,v.y*size.y,0))


static func _wing(surface: SurfaceTool, side: int) -> void:
	surface.set_uv2(Vector2(WING,0))
	var rim := [Vector3(0.025,0.038,0),Vector3(0.086,0.137,-0.021),
		Vector3(0.204,0.211,-0.032),Vector3(0.264,0.191,-0.018),
		Vector3(0.253,0.12,0.006),Vector3(0.156,0.056,0.023)]
	for i in rim.size():
		surface.set_color(Color("fff9ca"))
		surface.add_vertex(Vector3(side * 0.153,0.116,0.053))
		for point: Vector3 in [rim[i-1],rim[i]]:
			surface.set_color(Color("66bba9").lerp(Color("ffffed"),point.y * 4.7))
			surface.add_vertex(Vector3(side*point.x,point.y,point.z))
