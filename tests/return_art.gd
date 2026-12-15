extends SceneTree
## After import: godot --headless --path . --script res://tests/return_art.gd

const SCENE := "res://scenes/return/ascent.tscn"
const Fireflies = preload("res://scripts/return/fireflies.gd")
const MODELS := {
	# Two active beetles and the sleeping guard across the first arch.
	"res://assets/return/elytron.glb": [6, Vector3(0.7, 0.47, 1.1)],
	"res://assets/return/column.glb": [36, Vector3(1.24, 2.0, 1.24)],
	"res://assets/return/arch.glb": [5, Vector3(5.3, 3.0, 0.9)],
	"res://assets/return/thicket.glb": [2, Vector3(3.68, 2.6, 0.8)],
}
const TOLERANCE := 0.25

# Godot can report script or rendering errors without setting the exit code.
class ErrorLog extends Logger:
	var count := 0
	var lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			lock.lock()
			count += 1
			lock.unlock()


var _errors := ErrorLog.new()
var _failures := 0
var _checks := 0


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", label)


func _run() -> void:
	var baseline := get_node_count()
	var sources_loaded := true
	for path: String in MODELS:
		if not _check_source(path, MODELS[path][1]):
			sources_loaded = false
	# Don't try to load a gameplay script with missing preloads.
	if sources_loaded:
		await _check_game()
	else:
		print("SKIP scene integration: invalid source models")
	# Let queued nodes and the audio mixer release the scene's players.
	await process_frame
	await create_timer(0.25, true, false, true).timeout
	await process_frame
	_check(get_node_count() == baseline, "node count after scene teardown")
	OS.remove_logger(_errors)
	_check(_errors.count == 0, "Godot errors during load, play or teardown: %d" % _errors.count)
	print("RETURN_ART %s checks=%d failures=%d" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _load_scene(path: String) -> Node:
	var scene := load(path) as PackedScene
	_check(scene != null, path + " must load as PackedScene")
	if scene == null:
		return null
	var instance := scene.instantiate()
	_check(instance is Node3D, path + " must have a 3D root")
	if not instance is Node3D:
		if instance != null:
			instance.free()
		return null
	root.add_child(instance)
	return instance


func _check_source(path: String, expected: Vector3) -> bool:
	var model := _load_scene(path)
	if model == null:
		return false
	var parts := model.find_children("*", "", true, false)
	parts.push_front(model)
	var meshes := 0
	var triangles := 0
	var bounds := AABB()
	for part in parts:
		var label := "%s %s" % [path, part.get_path()]
		_check(not (part is Light3D or part is Camera3D or part is CollisionObject3D
			or part is CollisionShape3D or part is CollisionPolygon3D or part is Joint3D),
			label + " imported a " + part.get_class())
		if not part is MeshInstance3D:
			continue
		var mesh := part as MeshInstance3D
		if not _valid_mesh(mesh):
			continue
		var faces := mesh.mesh.get_faces()
		_check(not faces.is_empty() and faces.size() % 3 == 0, label + " triangle data")
		if faces.is_empty() or faces.size() % 3 != 0:
			continue
		# Use the actual transformed vertices. Rotated local boxes overestimate
		# the thickness of a curved arch or a diagonal branch.
		var pose := mesh.global_transform
		var nondegenerate := false
		var finite := true
		for i in range(0, faces.size(), 3):
			var a := pose * faces[i]
			var b := pose * faces[i + 1]
			var c := pose * faces[i + 2]
			if not (a.is_finite() and b.is_finite() and c.is_finite()):
				finite = false
				break
			if triangles == 0:
				bounds = AABB(a, Vector3.ZERO)
			bounds = bounds.expand(a).expand(b).expand(c)
			nondegenerate = nondegenerate or (b - a).cross(c - a).length_squared() > 0.0
			triangles += 1
		_check(finite and nondegenerate, label + " must contain finite, usable faces")
		meshes += 1
	_check(meshes > 0 and triangles > 0, path + " no visible triangle meshes")
	for axis in 3:
		_check(absf(bounds.size[axis] - expected[axis]) <= expected[axis] * TOLERANCE,
			"%s size %s: %.3f, expected %.3f ±25%%" % [
				path, "XYZ"[axis], bounds.size[axis], expected[axis]])
	print(path, " meshes=", meshes, " triangles=", triangles, " size=", bounds.size)
	model.free()
	return true


func _valid_mesh(mesh: MeshInstance3D) -> bool:
	var label := str(mesh.get_path())
	var visible_mesh := mesh.is_visible_in_tree() and mesh.layers != 0 and mesh.transparency < 1.0
	var present := mesh.mesh != null and mesh.mesh.get_surface_count() > 0
	_check(visible_mesh and present, label + " missing or hidden mesh")
	if not present or not visible_mesh:
		return false
	var box := mesh.global_transform * mesh.get_aabb()
	var valid := box.is_finite() and box.size.length_squared() > 0.0
	_check(valid, label + " invalid bounds")
	return valid


func _check_game() -> void:
	var game := _load_scene(SCENE)
	if game == null:
		return
	current_scene = game
	for frame in 4:
		await physics_frame
	# Water and sky use _process. Several physics ticks can precede their first update.
	await process_frame
	await process_frame
	var counts := {}
	_check(game.find_child("Sunheart",true,false) is MeshInstance3D, "arch pendant")
	# The guides mounted on the four retractable bridges are initially hidden.
	var guides: Array[Fireflies] = []
	var fixed_guides := 0
	var phases := {}
	var old_lamps := 0
	_check(game.route.bridges.size() == 4, "four bridges")
	for bridge in game.route.bridges:
		_check(not bridge.ready_to_cross and bridge._floor.collision_layer == 0, "inactive bridge")
		bridge.activate()
		bridge.advance(4.0)
		_check(bridge.ready_to_cross and bridge._floor.collision_layer == 1, "solid raised bridge")
	for item in game.find_children("*", "Node3D", true, false):
		var path := item.scene_file_path
		if path == "res://assets/return/lantern.glb":
			old_lamps += 1
		if item is Fireflies:
			if _valid_mesh(item):
				_check(item.mesh.get_surface_count() == 1 and item.get_child_count() == 0,
					"one guide surface without lights or physical children")
				_check(guides.is_empty() or item.mesh == guides[0].mesh, "shared firefly mesh")
				_check(item.get_active_material(0).shader == preload("res://shaders/return/fireflies.gdshader"),
					"firefly light shader")
				phases[item.get_active_material(0).get_shader_parameter("age")] = true
				guides.append(item)
				if item.get_parent() == game.world or item.get_parent() in game.route.gardens:
					fixed_guides += 1
		if not MODELS.has(path):
			continue
		counts[path] = counts.get(path, 0) + 1
		var parts := item.find_children("*", "MeshInstance3D", true, false)
		if item is MeshInstance3D:
			parts.push_front(item)
		_check(not parts.is_empty(), str(item.get_path()) + " missing mesh descendants")
		for part in parts:
			var piece := part as MeshInstance3D
			if not _valid_mesh(piece):
				continue
			var overrides := 0
			for i in piece.mesh.get_surface_count():
				if piece.get_surface_override_material(i) is ShaderMaterial:
					overrides += 1
			if piece.name == "Elytron":
				_check(overrides == 3, "beetle hit tint")
			elif piece.name == "Amber Thicket":
				_check(overrides == 1, "amber core pulse")
			elif piece.name != "Sunheart":
				_check(overrides > 0, "stone weathering on " + piece.name)
	_check(old_lamps == 0, "no lantern models in the level")
	_check(fixed_guides == 27 and guides.size() - fixed_guides in [4,5],
		"27 guides across the initial gardens, one or two per bridge")
	_check(phases.size() >= guides.size() - 1, "independent firefly phases")
	for path: String in MODELS:
		var actual: int = counts.get(path, 0)
		var expected: int = MODELS[path][0]
		print(path, " instances=", actual, "/", expected)
		_check(actual == expected, path + " unexpected live instance count")
	_check_springs(game.world)
	if not guides.is_empty():
		await _check_motion(game,guides[0])
	_check_cast(game)
	game._stop_effects()
	game.queue_free()
	await process_frame
	await process_frame
	_check(not is_instance_valid(game), "game was not freed")


func _check_springs(world: Node3D) -> void:
	var streams := world.find_children("Spring*", "MeshInstance3D", false, false)
	_check(streams.size() == 4, "four live springs")
	for stream: MeshInstance3D in streams:
		if not _valid_mesh(stream):
			continue
		_check(stream.get_active_material(0) == world.water, "spring uses shared water clock")
		var bounds := stream.get_aabb()
		_check(bounds.position.z < -0.5 and bounds.end.z > 1.0
			and bounds.end.y > 0.0 and bounds.position.y < -6.0,
			"spring crosses the edge and reaches the mist")
	_check(world.stone.get_shader_parameter("contacts") is Texture2D, "contact texture bound")


func _check_motion(game: Node, guide: Fireflies) -> void:
	var wings := game.bugs[0].model.find_children("Elytron","MeshInstance3D",true,false) as Array
	_check(wings.size() == 2, "one pair of wing cases on the first beetle")
	if wings.size() != 2:
		return
	var left := wings[0] as MeshInstance3D
	var right := wings[1] as MeshInstance3D
	var closed := left.global_position.distance_to(right.global_position)
	var pendant := game.find_child("Sunheart",true,false) as Node3D
	if not pendant:
		return
	var start := pendant.position.y
	var ripples: float = game.world.water.get_shader_parameter("time")
	var clouds: float = game.world.sky.get_shader_parameter("wind")
	var firefly := guide.get_active_material(0) as ShaderMaterial
	var age: float = firefly.get_shader_parameter("age")
	guide.hide()
	Input.action_press("garden_right")
	for step in 155:
		await physics_frame
		if step == 5:
			_check(firefly.get_shader_parameter("age") == age, "hidden firefly rests")
			guide.show()
		if game.bugs[0].wind > 0.72:
			break
	Input.action_release("garden_right")
	_check(game.bugs[0].wind > 0.72 and game.bolts.is_empty(), "windup before spit")
	_check(left.global_position.distance_to(right.global_position) > closed + 0.06,
		"wing cases spread during windup")
	_check(not is_equal_approx(start, pendant.position.y), "pendant moves above the archway")
	_check(game.world.water.get_shader_parameter("time") > ripples, "water advances")
	_check(game.world.sky.get_shader_parameter("wind") > clouds, "clouds advance")
	_check(firefly.get_shader_parameter("age") > age, "visible firefly flutters")
	age = firefly.get_shader_parameter("age")
	paused = true
	var pose := left.global_transform
	var crown: Transform3D = game.slime._spring.global_transform
	var light: float = game.slime._gel.get_shader_parameter("pulse")
	var stop := pendant.position
	var pulse: float = game.world.resin.get_shader_parameter("wind")
	ripples = game.world.water.get_shader_parameter("time")
	clouds = game.world.sky.get_shader_parameter("wind")
	for step in 5:
		await process_frame
	_check(pose == left.global_transform and stop == pendant.position
		and pulse == game.world.resin.get_shader_parameter("wind"), "pause freezes art")
	_check(ripples == game.world.water.get_shader_parameter("time"), "pause freezes water")
	_check(clouds == game.world.sky.get_shader_parameter("wind"), "pause freezes clouds")
	_check(firefly.get_shader_parameter("age") == age, "pause freezes firefly and sparks")
	_check(crown == game.slime._spring.global_transform
		and light == game.slime._gel.get_shader_parameter("pulse"), "pause freezes sprout and gel")
	paused = false


func _check_cast(game: Node) -> void:
	const DT := 1.0 / 60.0
	var hero = game.slime
	var root_pose: Transform3D = game.player.transform
	var bug = game.bugs[0].model
	_check(bug._acid.get_shader_parameter("flare") > 0.75, "acid warns before release")
	_check(bug._shins.size() == 6, "six beetle legs")
	for shin: Node3D in bug._shins:
		var toe := shin.transform * Vector3.UP
		_check(absf(toe.y) < 0.015, "foot stays on the ground during windup")
	for step in 18:
		bug.collapse(DT, 0.0)
	_check(bug._body.scale.y < 0.6, "fallen beetle")
	var full: float = bug._vial.scale.y
	bug.collapse(DT, 0.9)
	_check(bug._vial.scale.y < full*0.4, "absorption drains beetle")
	hero.pose(DT, Vector3.BACK, 0, 0, 1, 0, 0, false)
	_check(hero._body.basis.y.y < 0.76, "compressed before jump")
	hero.pose(DT, Vector3.BACK, 0, 9, 0, 0, 0, false)
	_check(hero._body.basis.y.y > 1.12, "stretch on launch")
	hero.pose(DT, Vector3.BACK, 0, -7, 0, 0, 0, false)
	hero.pose(DT, Vector3.BACK, 0, 0, 0, 0, 0, false)
	_check(hero._body.basis.y.y < 0.84, "squash on landing")
	for step in 15:
		hero.pose(DT, Vector3.RIGHT, 1, 0, 0, 0, 0, true, Vector3.RIGHT*game.RUN_SPEED)
	_check(hero._body.basis.y.x > 0.045 and is_equal_approx(hero._body.basis.determinant(), 1.0),
		"moving crown preserves volume")
	_check(is_equal_approx(hero._gel.get_shader_parameter("acidity"), 1.0), "hero carries acid")
	for ally in game.family:
		_check(ally._gel != hero._gel and is_zero_approx(ally._gel.get_shader_parameter("acidity")),
			"family gel independent from hero")
	_check(game.player.transform == root_pose, "poses leave player physics untouched")
