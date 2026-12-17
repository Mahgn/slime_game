extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/return_fittings.gd
## Check the support rims and the physical floor. return_ground checks the rendered mesh itself.

const Fireflies = preload("res://scripts/return/fireflies.gd")
const FOOT_RADIUS := 0.35
const MAX_OVERLAP := 0.002 # m², allows for polygon rounding in distant gardens.

var space: PhysicsDirectSpaceState3D
var failures := 0
var guides := 0
var bridge_guides := 0
var courses := 0
var probes := 0
var max_overlap := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 10:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	var route = game.route
	var sun = route.SunPath.new()
	route.sun = sun
	sun.position = route.SUN
	route.add_child(sun)
	sun.build(game)
	var spans = route.bridges.duplicate()
	spans.append_array(sun.links)
	for index in route.REGIONS.size():
		var zone = route.open_zone(game, index)
		spans.append_array(zone.paths)
		spans.append(route.bridges.back())
	var land := []
	for isle in [game.world] + route.gardens:
		_check_scatter(isle)
		for rim in isle.bank_rims:
			land.append(_world_poly(isle, rim))
	for link in spans:
		link.activate()
		link.advance(4.0)
	for i in 3:
		await physics_frame
	space = game.get_world_3d().direct_space_state
	var crown = route.zones[route.REGIONS.find("crown")]
	var winding_count := 0
	for link in spans:
		var winding: bool = link in crown.hidden
		if winding:
			winding_count += 1
		_check_bridge(link, land, winding)
	if winding_count != 2 or crown.hidden.size() != 2:
		print("FAIL expected two winding bridges to the outer gardens")
		failures += 1
	var lower_guides := 0
	for model in game.find_children("*", "Node3D", true, false):
		if model.scene_file_path == "res://assets/return/lantern.glb":
			print("FAIL old lamp ", model.global_position)
			failures += 1
		if model is Fireflies:
			_check_guide(model)
			if model.get_parent() == crown and is_equal_approx(model.position.y, crown.Lift.LOW.y + Fireflies.HEIGHT):
				lower_guides += 1
	if guides - bridge_guides - lower_guides != 47 or lower_guides != 1 or courses == 0 or probes == 0:
		print("FAIL expected 47 upper guides, one lower guide and a tested bridge route")
		failures += 1
	print("guides=", guides, " on_bridges=", bridge_guides, " lower=", lower_guides,
		" bridges=", spans.size(), " winding=", winding_count, " decks=", courses,
		" probes=", probes, " max_overlap_m2=", max_overlap)
	print("FAILED CHECKS ", failures)
	space = null
	await preload("res://tests/return_teardown.gd").dispose(game)
	quit(0 if failures == 0 else 1)


func _check_scatter(isle: Node3D) -> void:
	# Catch pairs standing like gateposts one path-width apart. Shorter gaps
	# within a cluster and widely separated lights along a bank are fine.
	var seen: Array[Vector3] = []
	for guide in isle.get_children():
		if not guide is Fireflies:
			continue
		for p in seen:
			var gap: Vector3 = (p - guide.position).abs()
			var width := maxf(gap.x,gap.z)
			if gap.y < 0.3 and width >= 2.4 and width <= 5.4 and minf(gap.x,gap.z) < 0.45:
				print("FAIL paired guides ", isle.to_global(p), " and ", guide.global_position)
				failures += 1
		seen.append(guide.position)


func _check_guide(model: Fireflies) -> void:
	guides += 1
	var center := Vector2(model.position.x, model.position.z)
	var foot := model.global_position - Vector3.UP * Fireflies.HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*0.15, foot-Vector3.UP*0.15, 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or absf(hit.position.y-foot.y) > 0.005:
		print("FAIL guide height or missing floor ", model.global_position)
		failures += 1
	var clearance := PhysicsShapeQueryParameters3D.new()
	var stem := CylinderShape3D.new()
	stem.radius = 0.44
	stem.height = 1.2
	clearance.shape = stem
	clearance.collision_mask = 1 | 8
	clearance.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP*0.68)
	if not space.intersect_shape(clearance,1).is_empty():
		print("FAIL obstructed firefly roost ", model.global_position)
		failures += 1
	var stone: ShaderMaterial = model.get_parent().stone
	if not _lit(stone,center):
		print("FAIL guide lacks warm stone light ", model.global_position)
		failures += 1
	for j in 48:
		var q := center + Vector2.RIGHT.rotated(TAU * j / 48.0) * FOOT_RADIUS
		if not _covered(q, model.get_parent().bank_rims):
			print("FAIL unsupported firefly roost ", model.global_position)
			failures += 1
			return


func _lit(stone: ShaderMaterial, center: Vector2) -> bool:
	var texture: Texture2D = stone.get_shader_parameter("contacts")
	var span: float = stone.get_shader_parameter("light_size")
	if not texture or span <= 0.0:
		return false
	var image := texture.get_image()
	if not image or image.is_empty():
		return false
	var uv: Vector2 = (center - stone.get_shader_parameter("light_origin")) / span
	var px := Vector2i(uv * Vector2(image.get_size()))
	return Rect2i(Vector2i.ZERO,image.get_size()).has_point(px) and image.get_pixelv(px).g >= 0.9


func _check_bridge(link, land: Array, winding: bool) -> void:
	if link._winding != winding:
		print("FAIL unexpected bridge path at ", link.global_position)
		failures += 1
	var cover := land.duplicate()
	var count := 0
	for node in link.find_children("*", "Node3D", true, false):
		if node is Fireflies:
			count += 1
	bridge_guides += count
	if count < 1 or count > (1 if link.span < 6.0 else 2):
		print("FAIL bridge guides ", count, " at ", link.global_position)
		failures += 1
	for course in link._courses:
		var deck := _world_poly(course, course.bank_rims[0])
		for bank in land:
			for overlap in Geometry2D.intersect_polygons(deck, bank):
				var area := _area(overlap)
				max_overlap = maxf(area, max_overlap)
				if area > MAX_OVERLAP:
					print("FAIL overlap ", area, " at ", course.global_position)
					failures += 1
		courses += 1
		cover.append(deck)
	# Only the two Crown detours bend away from the straight checkpoint line.
	# Keep all five lanes on those bends and the direct central lanes elsewhere.
	var n := ceili(link.span / 0.04)
	for lane in [-1.4, -0.5, 0.0, 0.5, 1.4]:
		for i in n:
			var t := (i + 0.5) / n
			var x: float = link.axis(t) + lane if winding or absf(lane) > 1.0 else lane
			var p: Vector3 = link.to_global(Vector3(x, 0, -link.ORIGIN_OFFSET-link.span*t))
			probes += 1
			if not _covered(Vector2(p.x, p.z), cover):
				print("FAIL gap near ", p, " along ", link.global_position)
				failures += 1
				break
			var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.15, p-Vector3.UP*0.15, 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y-p.y) > 0.005:
				print("FAIL physical gap at ", p, " along ", link.global_position)
				failures += 1
				break


func _area(poly: PackedVector2Array) -> float:
	var twice := 0.0
	for i in poly.size():
		twice += (poly[i-1] - poly[0]).cross(poly[i] - poly[0])
	return absf(twice) * 0.5


func _world_poly(obj: Node3D, poly: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for q in poly:
		var pos := obj.to_global(Vector3(q.x, 0, q.y))
		result.append(Vector2(pos.x, pos.z))
	return result


func _covered(point: Vector2, polys: Array) -> bool:
	for rim in polys:
		if Geometry2D.is_point_in_polygon(point, rim):
			return true
	return false
