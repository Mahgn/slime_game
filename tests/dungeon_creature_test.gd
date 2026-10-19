extends SceneTree

# Exercise the real scene, inherited death pipeline and moving AI at doors.
# A headless run verifies state/physics; a windowed run also saves real frames.
const SCENE := preload("res://scenes/dungeon/dungeon_route.tscn")
var level: SlimeKeepersWorld
var checks: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
var out := "res://output/current_validation/dungeon_creature/"
var done := false

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): out = arg.trim_prefix("--output=").trim_suffix("/")+"/"
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"images"))
	SlimeGameSettings.current().load_settings(out+"settings.cfg")
	SlimeGameSettings.current().camera_shake = 0.0
	root.size = Vector2i(1280,720)
	create_timer(180.0,true,false,true).timeout.connect(func() -> void: _check(false,"watchdog"); _finish())
	level = SCENE.instantiate()
	root.add_child(level)
	current_scene = level
	for tick in 1200:
		await process_frame
		if is_instance_valid(level.get("ink_style")) and not level._transitioning: break
	_check(is_instance_valid(level.get("ink_style")) and not level._transitioning,"main dungeon ready")
	if not is_instance_valid(level.get("ink_style")): _finish(); return
	level.set_physics_process(false)
	for id: String in level.rooms:
		for enemy: Node3D in level.alive_enemies(id):
			enemy.set_physics_process(false)
			if enemy is Spitter:
				_check(enemy.get("retreat_footprint")==level.rooms[id].footprint and enemy.get("retreat_origin")==level.rooms[id].center,"authored "+id+" creature receives its room boundary")
	for gate: Node3D in level.get("gates"):
		gate.set("elapsed",0.0)
		gate.set("phase_offset",0.0)
		gate.call("_update_lift",0.0)
		gate.set_physics_process(false)
	level.get("membrane").receive_dungeon_property(&"acid_spit",2)
	await _ticks(3)
	for id: String in level.rooms:
		var enemies: Array = level.alive_enemies(id)
		if enemies.is_empty() or not enemies[0] is Spitter: continue
		var enemy: Spitter = enemies[0]
		var home := enemy.global_position
		for neighbor: String in level.rooms[id].ports:
			await _retreat_at_door(enemy,id,neighbor)
		enemy.global_position = home
		enemy.velocity = Vector3.ZERO
	await _attack_at_door()
	await _death("barracks",&"acid_spit")
	await _death("spring",&"sticky_spit")
	var remains: Array = get_nodes_in_group(&"dungeon_creature_remains")
	level.queue_free()
	await process_frame
	await process_frame
	_check(remains.all(func(n: Variant) -> bool: return not is_instance_valid(n)) and get_nodes_in_group(&"dungeon_creature_remains").is_empty() and get_nodes_in_group(&"spitter_remains").is_empty() and get_nodes_in_group(&"absorb_sources").is_empty() and get_nodes_in_group(&"enemies").is_empty(),"scene teardown frees actors, both kinds of remains and absorption sources")
	_finish()

func _retreat_at_door(enemy: Spitter, id: String, neighbor: String) -> void:
	var port: Dictionary = level.rooms[id].ports[neighbor]
	var direction: Vector3 = port.normal
	level._visit_room(id)
	level._reset_position(port.position-direction*4.0)
	level.player.set_physics_process(false)
	enemy.global_position = port.position-direction*2.0
	enemy.velocity = Vector3.ZERO
	# Recovery selects the same retreat branch without projectile damage
	# contaminating sixteen independent doorway movement fixtures.
	enemy._set_phase(Spitter.Phase.RECOVERY,20.0)
	enemy.set_physics_process(true)
	level._update_visibility()
	var start := enemy.global_position
	var samples: Array[Dictionary] = []
	for tick in 180:
		await _ticks(1)
		samples.append({"tick":tick,"position":enemy.global_position,"room":level._locate_room(enemy.global_position),"visible":enemy.is_visible_in_tree(),"awake":enemy.process_mode==Node.PROCESS_MODE_PAUSABLE,"floor":enemy.is_on_floor()})
	enemy.set_physics_process(false)
	var name := id+"-to-"+neighbor
	_check(samples.all(func(s: Dictionary) -> bool: return s.room==id and s.visible and s.awake),name+" retreat never crosses into hidden floor, disappears or sleeps")
	_check(samples.slice(10).all(func(s: Dictionary) -> bool: return s.floor) and enemy.global_position.y> -0.1,name+" moving capsule remains physically supported")
	_check((enemy.global_position-start).dot(direction)>0.2 and (enemy.global_position-port.position).dot(direction)< -0.48,name+" AI retreats then stops inside doorway without a new collision wall")
	doors.append({"from":id,"to":neighbor,"start":start,"finish":enemy.global_position,"samples":samples})
	if name in ["barracks-to-spring","cistern-to-barracks","furnace-to-hub"]: await _shot("retreat-"+name)

func _attack_at_door() -> void:
	var enemy: Spitter = level.alive_enemies("barracks")[0]
	var port: Dictionary = level.rooms.barracks.ports.spring
	level._visit_room("barracks")
	level._reset_position(port.position-port.normal*3.0)
	level.player.set_physics_process(false)
	enemy.global_position = port.position-port.normal*1.0
	enemy.velocity = Vector3.ZERO
	var shots: Array = []
	var on_shot := func(_enemy: Spitter,_origin: Vector3,_direction: Vector3,_damage: int,_speed: float,_range: float,_key: String) -> void: shots.append(true)
	enemy.projectile_requested.connect(on_shot)
	enemy._set_phase(Spitter.Phase.IDLE,0.0)
	enemy.set_physics_process(true)
	await _ticks(240)
	enemy.set_physics_process(false)
	enemy.projectile_requested.disconnect(on_shot)
	_check(shots.size()>0 and enemy.is_alive() and enemy.is_visible_in_tree() and enemy.is_on_floor() and level._locate_room(enemy.global_position)=="barracks","enemy at blocked retreat still aims and fires through its normal attack cycle")
	await _shot("door-active-attack")
	level.combat.clear_enemy_attacks()

func _death(id: String, ability: StringName) -> void:
	var enemy: Spitter = level.alive_enemies(id)[0]
	level._visit_room(id)
	level._reset_position(level.rooms[id].review_anchor)
	level.player.set_physics_process(false)
	enemy.global_position = level.rooms[id].center+Vector3(0,0,-1.8)
	var old_model: Node3D = enemy.model
	var art: Node3D = enemy.get("_impact_pose")
	var events: Array = []
	enemy.died.connect(func(_actor: Node3D,drop: StringName,at: Vector3) -> void: events.append({"ability":drop,"at":at}))
	var sources_before := get_nodes_in_group(&"absorb_sources").size()
	var kills_before: int = level.encounters[id].kills
	_check(enemy.receive_environment_hit(100,"door-test-death-"+id),id+" lethal hit accepted")
	_check(not enemy.receive_environment_hit(100,"door-test-duplicate-"+id),id+" second lethal hit rejected")
	await _ticks(2)
	_check(not is_instance_valid(enemy) and not is_instance_valid(old_model) and is_instance_valid(art) and art.get_parent()==level.room_roots[id],id+" only bug presentation survives actor death; hidden frog is freed")
	_check(events.size()==1 and events[0].ability==ability and get_nodes_in_group(&"absorb_sources").size()==sources_before+1 and level.encounters[id].kills==kills_before+1,id+" exactly one death, matching source and kill counted")
	_check(get_nodes_in_group(&"spitter_remains").is_empty(),id+" no inherited frog remains created")
	paused = true
	var pose := art.transform
	var age: float = art.get("_death_elapsed")
	await _ticks(10)
	_check(art.transform==pose and art.get("_death_elapsed")==age,id+" bug death animation pauses")
	paused = false
	await _ticks(45)
	_check(art.is_visible_in_tree() and not art.is_processing() and art.scale.is_equal_approx(Vector3(1.05,0.34,1.05)),id+" bug settles as its own visible remains")
	# Visibility must not turn an arbitrary deliberately hidden child back on.
	var hidden := Node3D.new()
	level.room_roots[id].add_child(hidden)
	hidden.global_position = art.global_position
	hidden.hide()
	level._update_visibility()
	_check(not hidden.visible,id+" focus respects intentionally hidden noncombat content")
	hidden.queue_free()
	await _shot("death-"+id)
	level._reset_position(level.rooms.entry.spawn)
	await _ticks(2)
	_check(not art.is_visible_in_tree(),id+" bug remains hide with their room")
	level._reset_position(level.rooms[id].review_anchor)
	await _ticks(2)
	_check(art.is_visible_in_tree() and get_nodes_in_group(&"spitter_remains").is_empty(),id+" returning shows only the correct remains")
	deaths.append({"room":id,"ability":ability,"events":events,"sources_added":get_nodes_in_group(&"absorb_sources").size()-sources_before,"frog_remains":get_nodes_in_group(&"spitter_remains").size()})

func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame
		await process_frame
		if is_instance_valid(level): level._update_visibility()

func _shot(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	for tick in 3: await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(out+"images/"+name+".png")

func _check(ok: bool, label: String) -> void:
	checks.append({"ok":ok,"label":label})
	print(("PASS " if ok else "FAIL ")+label)

func _finish() -> void:
	if done: return
	done = true
	paused = false
	var failed := checks.filter(func(c: Dictionary) -> bool: return not c.ok).size()
	FileAccess.open(out+"results.json",FileAccess.WRITE).store_string(JSON.stringify({"status":"PASS" if failed==0 else "FAIL","checks":checks,"doors":doors,"deaths":deaths,"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"scope":"Real moving retreat at each authored enemy-room opening; recovery isolates motion; separate normal attack at a door; acid/sticky deaths, pause, room return and teardown. Windowed captures are actual game frames; human visual/input acceptance is separate."},"\t"))
	print("DUNGEON_CREATURE_RESULT checks=%d failures=%d doors=%d deaths=%d" % [checks.size(),failed,doors.size(),deaths.size()])
	if is_instance_valid(level): level.queue_free()
	await process_frame
	SlimeGameSettings.current().free()
	quit(0 if failed==0 else 1)
