extends RefCounted
## The gate has already left the collision layer. Its mesh and the pulsing
## amber material are shared with the other crossing, so only override this instance.

const THAW := preload("res://shaders/return/thaw.gdshader")
const DURATION := 0.42


const RADIUS := 0.99
const HEIGHT := 0.71


static func plant(body: StaticBody3D, resin: ShaderMaterial, curled := false) -> void:
	var thicket := preload("res://assets/return/thicket.glb").instantiate() as Node3D
	body.add_child(thicket)
	var briar := thicket.find_child("Amber Thicket",true,false) as MeshInstance3D
	if curled:
		briar.mesh = _curl(briar.mesh)
	# Fit the collision to the crescent, leaving the inside hollow.
	var pieces := 5 if curled else 1
	var span := 3.68 / pieces
	for i in pieces:
		var turn := (i - 2) * span / RADIUS if curled else 0.0
		var shape := BoxShape3D.new()
		shape.size = Vector3(span, 2.6 * (HEIGHT if curled else 1.0), 0.62)
		var c := CollisionShape3D.new()
		c.shape = shape
		c.rotation.y = turn
		if curled:
			c.position = c.basis.z * RADIUS
		c.position.y = shape.size.y * 0.5
		body.add_child(c)
	for i in briar.mesh.get_surface_count():
		if briar.mesh.surface_get_material(i).resource_name == "Bud":
			briar.set_surface_override_material(i,resin)


# Wrap this instance around the flower. Keep the original thickets on the bridges flat.
static func _curl(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k in points.size():
			var v := points[k]
			var basis := Basis(Vector3.UP,v.x / RADIUS)
			points[k] = basis.z * (RADIUS + v.z) + Vector3.UP * v.y * HEIGHT
			var n := normals[k]
			normals[k] = basis * Vector3(n.x * RADIUS / (RADIUS + v.z), n.y / HEIGHT, n.z).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(i,source.surface_get_material(i))
	return result


static func dissolve(body: StaticBody3D, point: Vector3) -> void:
	var briar := body.find_child("Amber Thicket", true, false) as MeshInstance3D
	var origin := briar.to_local(point)
	var bounds := briar.get_aabb()
	var reach := 0.0
	for corner in 8:
		reach = maxf(reach, origin.distance_to(bounds.get_endpoint(corner)))

	var layers: Array[ShaderMaterial] = []
	for i in briar.mesh.get_surface_count():
		var layer := _surface(briar.get_active_material(i))
		layer.set_shader_parameter("bile", body.has_meta("cover"))
		layer.set_shader_parameter("impact", origin)
		layer.set_shader_parameter("reach", reach)
		briar.set_surface_override_material(i, layer)
		layers.append(layer)

	var tween := body.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tween.tween_method(_advance.bind(layers), 0.0, 1.0, DURATION)
	tween.tween_callback(body.queue_free)


static func _surface(source: Material) -> ShaderMaterial:
	var layer := ShaderMaterial.new()
	layer.shader = THAW
	if source is BaseMaterial3D:
		layer.set_shader_parameter("pigment", source.albedo_color)
		layer.set_shader_parameter("roughness", source.roughness)
		layer.set_shader_parameter("specular", source.metallic_specular)
		if source.emission_enabled:
			layer.set_shader_parameter("sap", source.emission)
			layer.set_shader_parameter("energy", source.emission_energy_multiplier)
	elif source is ShaderMaterial:
		# The bud uses resin.gdshader instead of its imported material.
		layer.set_shader_parameter("bud", true)
		layer.set_shader_parameter("wind", source.get_shader_parameter("wind"))
	return layer


static func _advance(progress: float, layers: Array[ShaderMaterial]) -> void:
	for layer in layers:
		layer.set_shader_parameter("progress", progress)
		if layer.get_shader_parameter("bud"):
			layer.set_shader_parameter("elapsed", progress * DURATION)
