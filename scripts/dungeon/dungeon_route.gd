extends SlimeKeepersWorld

const DUNGEON_LAYOUT: Script = preload("res://scripts/dungeon/dungeon_layout.gd")
const DUNGEON_GEOMETRY: Script = preload("res://scripts/dungeon/dungeon_geometry.gd")
const DUNGEON_COMBAT: Script = preload("res://scripts/dungeon/dungeon_combat.gd")
const DUNGEON_HUD: Script = preload("res://scripts/dungeon/dungeon_hud.gd")
const CREATURE: Script = preload("res://scripts/dungeon/dungeon_creature.gd")
const GATE: Script = preload("res://scripts/dungeon/dungeon_gate.gd")
const MEMBRANE: Script = preload("res://scripts/dungeon/dungeon_membrane.gd")
const INK_STYLE: Script = preload("res://scripts/keepers/keepers_ink_style.gd")
const RENDER_WARMUP: Script = preload("res://scripts/keepers/keepers_render_warmup.gd")
const DUNGEON_SCENE: String = "res://scenes/dungeon/dungeon_route.tscn"

var attempt_index: int = 0
var gates: Array[Node3D] = []
var membrane: StaticBody3D
var ink_style: SlimeKeepersInkStyle
var known_regions: Array = []


func _ready() -> void:
	attempt_index = int(get_tree().get_meta(&"dungeon_attempt_index",0))
	known_regions = get_tree().get_meta(&"dungeon_known_regions",[]).duplicate()
	layout_script = DUNGEON_LAYOUT
	geometry_script = _geometry_for_route()
	combat_script = DUNGEON_COMBAT
	hud_script = DUNGEON_HUD
	await super._ready()
	rooms.cistern.subtitle = "Течение %s вдоль чаши. Сухой обход безопасен. Клей на приводе остановит поток." % ["к восточной стене" if attempt_index%2==0 else "к западной стене"]
	_transitioning = true
	for id: String in rooms:
		if not rooms[id].waves.is_empty():
			cleared.erase(id)
			encounters[id].wave = 0
			_spawn_wave(id)
	var mechanisms: Dictionary = DUNGEON_LAYOUT.mechanisms(attempt_index)
	for gate_spec: Dictionary in mechanisms.gates:
		_add_gate(gate_spec)
	var membrane_spec: Dictionary = mechanisms.membrane
	membrane = MEMBRANE.new() as StaticBody3D
	membrane.name = "ServiceMembrane"
	membrane.process_mode = Node.PROCESS_MODE_PAUSABLE
	membrane.set("passage_width", float(membrane_spec.width))
	membrane.position = membrane_spec.position
	membrane.rotation.y = float(membrane_spec.rotation)
	add_child(membrane)
	ink_style = INK_STYLE.new() as SlimeKeepersInkStyle
	ink_style.name = "InkStyle"
	ink_style.route = self
	add_child(ink_style)
	var original_mode: int = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await RENDER_WARMUP.prepare(self)
	player.process_mode = original_mode
	_transitioning = false
	print("DUNGEON_READY map=%s attempt=%d rooms=%d regions=5" % [DUNGEON_LAYOUT.NEW_MAP_ID,attempt_index+1,rooms.size()])
	hud.show_notice("Испытание началось. Найди дорогу к своим.\nПосле смерти слуги восстановят препятствия." if attempt_index==0 else "Попытка %d. Слуги восстановили подземелье.\nПриводы переставлены, приёмы собираются заново." % [attempt_index+1])


func _geometry_for_route() -> Script:
	return DUNGEON_GEOMETRY


func _update_camera_center() -> void:
	var wanted := Vector3(player.global_position.x, _ground_y + 0.6, player.global_position.z)
	var located := _locate_room(player.global_position)
	if not located.is_empty():
		var room: Dictionary = rooms[located]
		var offset: Vector3 = player.global_position-room.center
		var margin: float = minf(float(room.half.x)-absf(offset.x),float(room.half.y)-absf(offset.z))
		var weight: float = smoothstep(0.0,2.2,margin)*0.92
		wanted.x = lerpf(wanted.x,float(room.center.x),weight)
		wanted.z = lerpf(wanted.z,float(room.center.z),weight)
	set_meta(&"isometric_camera_center",wanted)


func _reset_position(at: Vector3) -> void:
	super._reset_position(at)
	player.presentation.zoom_target = 13.0
	player.presentation.camera.size = 13.0
	player.presentation._update_camera(0.0)
	_update_visibility()


func _add_gate(spec: Dictionary) -> Node3D:
	var gate: Node3D = GATE.new() as Node3D
	gate.name = String(spec.name)
	gate.set("phase_offset",float(spec.phase))
	gate.set("width",float(spec.width))
	gate.set("drive_offset",spec.get("drive_offset",Vector3.ZERO))
	gate.set_meta(&"visible_rooms",spec.get("rooms",[]))
	gate.position = spec.position
	gate.rotation.y = float(spec.rotation)
	add_child(gate)
	gates.append(gate)
	return gate


func _spawn_wave(id: String) -> void:
	var state: Dictionary = encounters[id]
	var kinds: Array = rooms[id].waves[int(state.wave)]
	state.delay = -1.0
	for index: int in kinds.size():
		var enemy: Node3D
		if String(kinds[index]) == "guardian":
			enemy = WORLD_GUARDIAN.new()
		else:
			var creature: Spitter = SPITTER_SCENE.instantiate() as Spitter
			creature.set_script(CREATURE)
			creature.drop_ability_id = &"acid_spit" if String(kinds[index])=="acid" else &"sticky_spit"
			creature.set("retreat_footprint", rooms[id].footprint)
			creature.set("retreat_origin", rooms[id].center)
			enemy = creature
		enemy.set("movement_guide",navigation.steer)
		enemy.set_meta(&"home_room",id)
		room_roots[id].add_child(enemy)
		enemy.global_position = rooms[id].enemy_spawns[index]
		combat.bind_enemy(enemy)
		if enemy is ExitGuardian:
			(enemy as ExitGuardian).died.connect(_count_kill.bind(id))
		else:
			(enemy as Spitter).died.connect(func(_actor: Node3D,_ability: StringName,_at: Vector3) -> void: _count_kill(id))
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	state.wave = int(state.wave)+1


func _update_encounter(id: String, _delta: float, _inside: bool) -> void:
	if int(encounters[id].wave)>0 and alive_enemies(id).is_empty():
		cleared[id] = true


func _visit_room(id: String) -> void:
	super._visit_room(id)
	var region: String = String(rooms[id].get("region",""))
	if not region.is_empty() and not known_regions.has(region):
		known_regions.append(region)
		get_tree().set_meta(&"dungeon_known_regions",known_regions.duplicate())


func _update_visibility() -> void:
	if not is_instance_valid(player): return
	var located := _locate_room(player.global_position)
	var corridor := -1
	if located.is_empty():
		var nearest := INF
		for index: int in connections.size():
			if connections[index].get("doorway",false): continue
			var path: Array = connections[index].path
			for part: int in range(path.size()-1):
				var point := Geometry3D.get_closest_point_to_segment(player.global_position,path[part],path[part+1])
				var distance := Vector2(player.global_position.x-point.x,player.global_position.z-point.z).length()
				if distance<nearest:
					nearest = distance
					corridor = index
	geometry.focus_room(located,corridor,player.global_position,is_instance_valid(ink_style))
	for id: String in room_roots:
		room_roots[id].visible = true
		for content: Node3D in room_roots[id].get_children():
			if content.is_in_group(&"enemies") or content.is_in_group(&"dungeon_creature_remains"):
				content.visible = _content_in_focus(content.global_position,located,corridor)
		for enemy: Node3D in alive_enemies(id):
			enemy.process_mode = Node.PROCESS_MODE_PAUSABLE if enemy.visible else Node.PROCESS_MODE_DISABLED
	for source: Node3D in get_tree().get_nodes_in_group(&"absorb_sources"):
		source.visible = not source.is_claimed() and _content_in_focus(source.global_position,located,corridor)
	for gate: Node3D in gates:
		gate.visible = located in gate.get_meta(&"visible_rooms",[]) or (corridor>=0 and _point_on_passage(gate.global_position,connections[corridor]))
	if is_instance_valid(membrane): membrane.visible = bool(membrane.get("intact")) and located in ["cistern","furnace"]

func _content_in_focus(at: Vector3, located: String, corridor: int) -> bool:
	# Pursuers and remains belong to their actual position, not their spawn
	# parent. Crossing a door must not leave an invisible enemy in the lane.
	if at.distance_to(player.global_position)<1.4: return true
	var room := _locate_room(at)
	if not located.is_empty(): return room == located
	return room.is_empty() and corridor>=0 and _point_on_passage(at,connections[corridor],float(connections[corridor].width)*0.5)

func _point_on_passage(at: Vector3, connection: Dictionary, clearance: float = 0.1) -> bool:
	for index: int in range(connection.path.size()-1):
		var point := Geometry3D.get_closest_point_to_segment(at,connection.path[index],connection.path[index+1])
		if Vector2(point.x-at.x,point.z-at.z).length()<clearance: return true
	return false

func alive_enemies(id: String = "") -> Array:
	if not id.is_empty(): return super.alive_enemies(id)
	return super.alive_enemies().filter(func(enemy: Node3D)->bool:return enemy.is_visible_in_tree())


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not get_tree().paused and not _transitioning: _update_visibility()
	(player as SlimeDungeonPlayer).water_flow = Vector3.ZERO
	if get_tree().paused or finished or _transitioning or gates.size()<2 or not player.is_alive():
		return
	var relative: Vector3 = player.global_position-rooms.cistern.center
	if absf(relative.x)<1.8 and absf(relative.z)<2.2 and relative.y< -0.25 and float(gates[1].get("frozen_seconds"))<=0:
		(player as SlimeDungeonPlayer).water_flow = Vector3(3.8 if attempt_index%2==0 else -3.8,0,0)


func _update_interaction() -> void:
	super._update_interaction()
	var source: Node3D = player.get_nearest_absorb_source()
	if is_instance_valid(source):
		var ability_id: StringName = source.get("ability_id")
		var hero: SlimeDungeonPlayer = player as SlimeDungeonPlayer
		interaction_hint = "Удерживай E — %s, ур. %d · Можно пройти мимо" % [hero.get_ability_definition(ability_id).display_name,hero.get_ability_level(ability_id)+1]
		return
	for gate: Node3D in gates:
		if player.global_position.distance_to(gate.global_position)<4.0:
			interaction_hint = "Клей удержит привод · Решётка %s" % ["убрана в пол" if gate.call("is_open") else "перекрывает проход"]
			return
	if is_instance_valid(membrane) and bool(membrane.get("intact")) and player.global_position.distance_to(membrane.global_position)<3.2:
		interaction_hint = "Органическая перепонка · Кислота откроет служебный проход между ветками"


func room_is_safe() -> bool:
	return combat.can_change_loadout() and player.is_alive() and player._action==&""


func retry_room() -> void:
	if finished and not victory:
		restart_run()


func restart_run() -> void:
	get_tree().set_meta(&"dungeon_attempt_index",attempt_index+1)
	get_tree().set_meta(&"dungeon_known_regions",known_regions.duplicate())
	get_tree().paused = false
	var result: Error = get_tree().change_scene_to_file(DUNGEON_SCENE)
	if result!=OK:
		hud.show_notice("Не удалось восстановить подземелье: %d" % result)


func _input(event: InputEvent) -> void:
	var dungeon_hud: Node = hud
	if is_instance_valid(dungeon_hud):
		var map_pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_M
		if map_pressed:
			dungeon_hud.call("toggle_map")
			get_viewport().set_input_as_handled()
			return
		if bool(dungeon_hud.get("map_open")) and event.is_action_pressed(&"pause"):
			dungeon_hud.call("close_map")
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud) and bool(hud.get("map_open")):
		hud.call("close_map")
	super._notification(what)
