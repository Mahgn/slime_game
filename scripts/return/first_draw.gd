extends RefCounted
## Compatibility specializes lit shaders again when the first local light
## reaches them. Submit these variants once with the initial level draw.
## The temporary world cannot light the stage or contribute to its shadows.

static func prepare(world: Node3D) -> void:
	if DisplayServer.get_name() == "headless" or not RenderingServer.render_loop_enabled:
		return
	var view := SubViewport.new()
	view.world_3d = World3D.new()
	view.size = Vector2i(64, 64)
	view.msaa_3d = world.get_viewport().msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	world.add_child(view)
	view.world_3d.environment = world.get_world_3d().environment
	for child in world.get_children():
		if child is DirectionalLight3D:
			view.add_child(child.duplicate())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0
	camera.position.z = 6.0
	view.add_child(camera)

	var arrays := BoxMesh.new().get_mesh_arrays()
	arrays[Mesh.ARRAY_TEX_UV2] = arrays[Mesh.ARRAY_TEX_UV]
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var lit: Array[Material] = [world.stone, world.garden._breeze]
	for shader in [preload("res://shaders/return/masonry.gdshader"),
			preload("res://shaders/return/chips.gdshader")]:
		var surface := ShaderMaterial.new()
		surface.shader = shader
		lit.append(surface)
	# Lotus capitals, their luminous inlays and vertex-painted scenery.
	for i in 3:
		var surface := StandardMaterial3D.new()
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface.emission_enabled = i == 1
		surface.vertex_color_use_as_albedo = i == 2
		surface.vertex_color_is_srgb = i == 2
		lit.append(surface)
	_lit_set(view, mesh, lit, -3.5, 1)
	_lit_set(view, mesh, lit, 3.5, 2)

	# The dissolving gate only receives sunlight.
	var gate := ShaderMaterial.new()
	gate.shader = preload("res://shaders/return/thaw.gdshader")
	gate.set_shader_parameter("reach", 2.0)
	gate.set_shader_parameter("progress", 0.25)
	_tile(view, mesh, gate, 0, 5)
	var charge := ShaderMaterial.new()
	charge.shader = preload("res://shaders/return/charge.gdshader")
	_tile(view, mesh, charge, -2, 5)
	var bolt := ShaderMaterial.new()
	bolt.shader = preload("res://shaders/return/lightning.gdshader")
	_tile(view, mesh, bolt, 2, 5)
	RenderingServer.frame_post_draw.connect(view.queue_free, CONNECT_ONE_SHOT)


static func _lit_set(view: SubViewport, mesh: Mesh, materials: Array[Material], x: float, count: int) -> void:
	for i in count:
		var flash := OmniLight3D.new()
		flash.position = Vector3(x, 0, 1)
		flash.omni_range = 3.1
		view.add_child(flash)
	for i in materials.size():
		_tile(view, mesh, materials[i], x + (i % 2 - 0.5) * 1.4, floorf(i * 0.5) * 1.4 - 2.1)


static func _tile(view: SubViewport, mesh: Mesh, surface: Material, x: float, y: float) -> void:
	var tile := MeshInstance3D.new()
	tile.mesh = mesh
	tile.material_override = surface
	tile.position = Vector3(x, y, 0)
	view.add_child(tile)
