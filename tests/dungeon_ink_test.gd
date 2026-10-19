extends SceneTree

# Exercise the fixed presentation on the playable dungeon, including restart.
# --ink-style arguments deliberately have no effect; --capture needs a window.
const SCENE := "res://scenes/dungeon/dungeon_route.tscn"
var out := "res://output/current_validation/dungeon_ink/"
var level: SlimeKeepersWorld
var checks: Array[Dictionary] = []
var capture := false
var finished := false
var captures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): out=arg.trim_prefix("--output=").trim_suffix("/")+"/"
	capture = OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	SlimeGameSettings.current().load_settings(out + "test-settings.cfg")
	var watchdog := Timer.new()
	watchdog.process_mode = Node.PROCESS_MODE_ALWAYS
	watchdog.wait_time = 120.0
	watchdog.one_shot = true
	root.add_child(watchdog)
	watchdog.timeout.connect(func() -> void: _check(false, "watchdog"); _finish())
	watchdog.start()
	change_scene_to_file(SCENE)
	var ready: bool = await _wait_ready()
	if not ready:
		_finish()
		return
	if not _check(is_instance_valid(level) and is_instance_valid(level.get("ink_style")), "real dungeon initializes fixed Ink"):
		_finish()
		return
	var style: SlimeKeepersInkStyle = level.get("ink_style")
	_check_style(style)
	await _check_atmosphere()
	var hero_mesh := level.player.get_node("VisualRoot/SlimeHeroModelV5") as MeshInstance3D
	var hero_material: Material = hero_mesh.get_surface_override_material(0)
	_check(not style._materials.values().has(hero_material), "animated hero keeps its independent material")
	var materials := _material_ids()
	var camera_yaw: float = level.player.presentation.camera_yaw
	_key(false)
	_key(true)
	await process_frame
	_check(_material_ids() == materials and is_equal_approx(level.player.presentation.camera_yaw, camera_yaw), "F6 and Shift+F6 leave materials and camera angle unchanged")
	level._pause_game()
	_key(false)
	_key(true)
	await process_frame
	_check(paused and _material_ids() == materials and style.outline.visible and style.palette.visible, "obsolete style keys neither change Ink nor resume pause")
	_check(hero_mesh.get_surface_override_material(0) == hero_material, "obsolete style input preserves the hero material")
	_check(not style.has_method("set_mode") and not style.has_method("cycle_style"), "alternative style entry points are removed")
	var labels_clean := true
	for label: Node in level.find_children("*", "Label", true, false):
		labels_clean = labels_clean and "F6" not in (label as Label).text
	_check(labels_clean, "game HUD no longer advertises a style switch")
	await _shot("01-entry")
	level._resume_game()
	level._reset_position(level.rooms.furnace.spawn)
	await _frames(3)
	level._pause_game()
	await _shot("02-garden")
	var old_outline: WeakRef = weakref(style.outline)
	var old_palette: WeakRef = weakref(style.palette)
	var old_style: WeakRef = weakref(style)
	var old_magic: Array[WeakRef] = []
	for node: Node in get_nodes_in_group(&"dungeon_atmosphere"): old_magic.append(weakref(node))
	var previous_instance: int = level.get_instance_id()
	level.restart_run()
	ready = await _wait_ready(previous_instance)
	if not ready:
		_finish()
		return
	_check(level.get_instance_id() != previous_instance, "restart initializes a new dungeon instance")
	_check(old_outline.get_ref() == null and old_palette.get_ref() == null and old_style.get_ref() == null, "restart releases old Ink passes and controller")
	_check(old_magic.all(func(ref: WeakRef)->bool:return ref.get_ref()==null),"restart releases all previous room and corridor atmosphere nodes")
	if is_instance_valid(level):
		style = level.get("ink_style")
		_check_style(style)
		_check(level.player.presentation.camera.find_children("GeometryInk", "MeshInstance3D", false, false).size() == 1, "restart attaches exactly one outline to the current camera")
		_check(level.find_children("WorldInkPalette", "CanvasLayer", true, false).size() == 1, "restart creates exactly one palette pass")
	_finish()


func _check_style(style: SlimeKeepersInkStyle) -> void:
	_check(style.outline.visible and style.palette.visible, "Ink outline and palette are always enabled")
	var outline_material := style.outline.material_override as ShaderMaterial
	_check(outline_material.render_priority == -100, "outline stays behind transparent spell effects and hidden-hero silhouette")
	_check(is_equal_approx(float(outline_material.get_shader_parameter("width_pixels")), 2.8)
		and is_equal_approx(float(outline_material.get_shader_parameter("strength")), 0.98)
		and is_equal_approx(float(outline_material.get_shader_parameter("crease_strength")), 0.22), "outline retains accepted Ink dimensions and strength")
	_check(is_equal_approx(float((style.palette.material as ShaderMaterial).get_shader_parameter("saturation")), 1.18), "palette retains accepted Ink saturation")
	var environment: Environment = (level.get_node("Environment") as WorldEnvironment).environment
	_check(environment.ambient_light_color.is_equal_approx(Color("b6cbd0")) and is_equal_approx(environment.ambient_light_energy, 0.48) and environment.background_color==Color("16282b"), "dungeon uses accepted living-magic fill and backdrop")
	var key := level.get_node("KeyLight") as DirectionalLight3D
	_check(key.light_color.is_equal_approx(Color("f1e2bb")) and is_equal_approx(key.light_energy, 0.58), "soft warm key retains readable floor between local sources")
	var materials_valid := not style._materials.is_empty() and not style._shaders.is_empty()
	for original: Material in style._materials:
		var styled: Material = style._materials[original]
		materials_valid = materials_valid and original != styled
		if styled is StandardMaterial3D:
			materials_valid = materials_valid and styled.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON and styled.specular_mode == BaseMaterial3D.SPECULAR_TOON and styled.roughness >= 0.6
		elif styled is ShaderMaterial:
			materials_valid = materials_valid and styled.shader != (original as ShaderMaterial).shader and is_equal_approx(float(styled.get_shader_parameter("ink_light_gain")), 1.22)
	_check(materials_valid, "live building uses Ink materials without mutating shared source resources")


func _check_atmosphere() -> void:
	var nodes: Array[Node] = get_nodes_in_group(&"dungeon_atmosphere")
	_check(nodes.size()==11,"living magic belongs to all eight rooms and three long corridors")
	for id: String in level.rooms:
		var shell: Node3D = level.geometry.room_nodes[id]
		var art: Node3D = shell.get_node("LivingMagic")
		_check(art.find_children("*","CollisionObject3D",true,false).is_empty() and art.detail_anchors.size()>0,id+" has authored growth without changing collision")
		_check(art.find_children("*","MeshInstance3D",true,false).size()<=5 and art.find_children("*","OmniLight3D",true,false).size()<=2,id+" decor keeps bounded batches and local lights")
		var doors_clear := true
		for detail: Dictionary in art.detail_anchors:
			if detail.position.y>0.2: continue # Existing raised beds own these plants.
			for port: Dictionary in level.rooms[id].ports.values():
				var local: Vector3 = port.position-level.rooms[id].center
				doors_clear = doors_clear and Vector2(detail.position.x-local.x,detail.position.z-local.z).length()>=float(port.width)*0.5+float(detail.radius)
		_check(doors_clear,id+" ground growth stays clear of full-width doors")
	for index in level.connections.size():
		if level.connections[index].get("doorway",false): continue
		var art: Node3D = level.geometry.corridor_nodes[index].get_node("LivingMagic")
		_check(art.find_children("*","CollisionObject3D",true,false).is_empty() and art.get_node_or_null("QuietMagicMotes")!=null,"long corridor "+str(index)+" owns noncolliding magic")
	level._reset_position(level.rooms.entry.spawn)
	await _frames(2)
	var visible: Node3D = level.geometry.room_nodes.entry.get_node("LivingMagic")
	var hidden: Node3D = level.geometry.room_nodes.cistern.get_node("LivingMagic")
	var visible_time: float = visible.magic_time
	var hidden_time: float = hidden.magic_time
	await _frames(6)
	_check(visible.magic_time>visible_time and hidden.magic_time==hidden_time,"only the visible room advances its living-magic clock")
	level._pause_game()
	visible_time = visible.magic_time
	var dust_time: float = visible.get("_dust").get_shader_parameter("magic_time")
	for tick in 8: await process_frame
	_check(paused and visible.magic_time==visible_time and visible.get("_dust").get_shader_parameter("magic_time")==dust_time,"pause freezes magic animation and its shader clock")
	level._resume_game()
	level._reset_position(level.rooms.cistern.review_anchor)
	await _frames(3)
	_check(hidden.is_visible_in_tree() and hidden.magic_time>hidden_time and level.geometry.room_nodes.cistern.get_node("LivingMagic")==hidden,"returning to a room resumes its existing atmosphere instance")
	level._reset_position(level.rooms.entry.spawn)
	await _frames(2)


func _material_ids() -> Array[int]:
	var result: Array[int] = []
	for node: Node in level.geometry.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_override != null:
			result.append(mesh.material_override.get_instance_id())
		elif mesh.mesh != null:
			for index in mesh.mesh.get_surface_count():
				var material: Material = mesh.get_active_material(index)
				result.append(material.get_instance_id() if material != null else 0)
	return result


func _wait_ready(previous_instance: int = 0) -> bool:
	await _frames(4)
	for tick in 600:
		level = current_scene as SlimeKeepersWorld
		if is_instance_valid(level) and level.get_instance_id() != previous_instance and level.scene_file_path == SCENE and not level._transitioning and is_instance_valid(level.get("ink_style")):
			return true
		await _frames(1)
	_check(false, "dungeon initialization timeout")
	return false


func _frames(count: int) -> void:
	for tick in count:
		if is_instance_valid(current_scene) and current_scene.has_method("_resume_game"):
			current_scene.call("_resume_game")
		await physics_frame
		await process_frame


func _key(backwards: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F6
	event.shift_pressed = backwards
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _shot(label: String) -> void:
	if not capture:
		return
	# Freeze the world while capturing its presentation without the pause UI.
	var pause_visible := level._pause_panel.visible
	level._pause_panel.hide()
	await process_frame
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var frame := root.get_texture().get_image()
	_check(not frame.is_empty() and frame.save_png(out + label + ".png") == OK, "native screenshot " + label)
	level._pause_panel.visible = pause_visible
	captures += 1


func _check(ok: bool, label: String) -> bool:
	checks.append({"pass": ok, "label": label})
	print("PASS " if ok else "FAIL ", label)
	return ok


func _finish() -> void:
	if finished:
		return
	finished = true
	var failures := checks.filter(func(check: Dictionary) -> bool: return not check.pass).size()
	var result := {"status": "PASS" if failures == 0 else "FAIL", "checks": checks, "captures": captures, "renderer": RenderingServer.get_current_rendering_method(), "display": DisplayServer.get_name(), "visual_acceptance": "USER_REVIEW_PENDING"}
	FileAccess.open(out + ("native-results.json" if capture else "headless-results.json"), FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
	print("DUNGEON_INK_RESULT checks=%d failures=%d captures=%d" % [checks.size(), failures, captures])
	quit(0 if failures == 0 else 1)
