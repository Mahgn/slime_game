extends Node
class_name SlimeKeepersInkStyle

const OUTLINE = preload("res://shaders/keepers/ink_outline.gdshader")
const PALETTE = preload("res://shaders/keepers/ink_palette.gdshader")
const LIGHTING := "\n#include \"res://shaders/keepers/ink_lighting.gdshaderinc\"\n"
var route: Node3D
var outline: MeshInstance3D
var palette: ColorRect
var _materials: Dictionary = {}
var _shaders: Dictionary = {}
var _environment: Environment

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_passes()
	_collect_materials(route.geometry)
	_environment = (route.get_node("Environment") as WorldEnvironment).environment.duplicate()
	(route.get_node("Environment") as WorldEnvironment).environment = _environment
	_environment.background_color = Color("16282b")
	_environment.ambient_light_color = Color("b6cbd0")
	_environment.ambient_light_energy = 0.48
	# Animated hazard materials/lights retain their original owner and references.
	var lights: Array[Node] = route.geometry.find_children("*", "Light3D", true, false)
	lights.append(route.get_node("KeyLight"))
	for node in lights:
		var light := node as Light3D
		if light is DirectionalLight3D:
			light.light_color = Color("f1e2bb")
			light.light_energy = 0.58

func _build_passes() -> void:
	outline = MeshInstance3D.new()
	outline.name = "GeometryInk"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	outline.mesh = quad
	outline.extra_cull_margin = 16384.0
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = OUTLINE
	# Render ink before translucent steam, trail and the occluded hero silhouette.
	ink.render_priority = -100
	ink.set_shader_parameter("width_pixels", 2.8)
	ink.set_shader_parameter("strength", 0.98)
	ink.set_shader_parameter("crease_strength", 0.22)
	outline.material_override = ink
	route.player.presentation.camera.add_child(outline)
	var grading := CanvasLayer.new()
	grading.name = "WorldInkPalette"
	grading.layer = 0
	add_child(grading)
	palette = ColorRect.new()
	palette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	palette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := ShaderMaterial.new()
	color.shader = PALETTE
	color.set_shader_parameter("saturation", 1.18)
	palette.material = color
	grading.add_child(palette)

func _collect_materials(parent: Node) -> void:
	for node in parent.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_override != null:
			_bind(mesh, -1, mesh.material_override)
		elif mesh.mesh != null:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				if material != null:
					_bind(mesh, surface, material)

func _bind(mesh: MeshInstance3D, surface: int, source: Material) -> void:
	if not _materials.has(source):
		var styled: Material
		if source is ShaderMaterial:
			var shader: Shader = source.shader
			if shader == null or not shader.resource_path.begins_with("res://shaders/keepers/"):
				return
			if "ALPHA" in shader.code or "unshaded" in shader.code or "void light(" in shader.code:
				return
			if not _shaders.has(shader):
				var ink_shader := Shader.new()
				ink_shader.code = _graphic_shader_code(shader.code)
				_shaders[shader] = ink_shader
			styled = source.duplicate()
			styled.shader = _shaders[shader]
			(styled as ShaderMaterial).set_shader_parameter("ink_light_gain", 1.22)
		elif source is StandardMaterial3D:
			if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				return
			styled = source.duplicate()
			styled.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			styled.specular_mode = BaseMaterial3D.SPECULAR_TOON
			styled.roughness = maxf(source.roughness, 0.6)
		else:
			return
		_materials[source] = styled
	if surface < 0:
		mesh.material_override = _materials[source]
	else:
		mesh.set_surface_override_material(surface, _materials[source])

func _graphic_shader_code(source: String) -> String:
	# Only our opaque building shaders reach this function. Keep their source
	# resources intact while applying the game's fixed Ink lighting.
	var code := source
	var preamble_end := code.find(";") + 1
	var render_mode_at := code.find("render_mode ")
	if render_mode_at >= 0:
		preamble_end = code.find(";", render_mode_at) + 1
	return code.insert(preamble_end, LIGHTING)

func _exit_tree() -> void:
	if is_instance_valid(outline):
		outline.queue_free()
