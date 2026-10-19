extends Node3D
class_name SlimeIsometricPresentation

const OFFSET := Vector3(12.0, 13.9, 12.0)
const SILHOUETTE_SHADER := preload("res://shaders/isometric/occluded_silhouette.gdshader")
const POSE_PARAMETERS := ["gel_time", "gel_energy", "gel_motion", "crawl_phase", "crawl_amount"]
const COMBAT_IMPACT_SECONDS := 0.16
const COMBAT_IMPACT_DISTANCE := 0.055
const FREE_ROTATION_RADIANS_PER_PIXEL := 0.006

# Temporary fixed-camera trial requested for the new masonry dungeon.
@export var rotation_locked := true

@onready var player: SlimeController = get_parent()
@onready var camera: Camera3D = $Camera3D

var zoom_target := 13.0
var center := Vector3.ZERO
var reticle: MeshInstance3D
var follow_ring: MeshInstance3D
var floor_height := 0.0
var silhouette: MeshInstance3D
var _hero_visual: MeshInstance3D
var _silhouette_material: ShaderMaterial
var _combat_impact_remaining := 0.0
var _combat_impact_direction := Vector3.ZERO
var _combat_impact_strength := 0.0
var _combat_camera_offset := Vector3.ZERO
var _last_player_position := Vector3.ZERO
var camera_yaw := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	center = player.global_position + Vector3.UP * 0.45
	floor_height = player.global_position.y
	_last_player_position = player.global_position
	SlimeGameSettings.current().changed.connect(_on_camera_settings_changed)
	_update_camera(0.0)
	call_deferred("_build_silhouette")
	reticle = _ring(0.16, 0.20, Color("e8c68c"))
	reticle.name = "CursorTarget"
	reticle.set_as_top_level(true)
	add_child(reticle)
	follow_ring = _ring(0.49, 0.54, Color("91d2ad"))
	follow_ring.name = "SlimeGroundRing"
	follow_ring.set_as_top_level(true)
	add_child(follow_ring)


func _process(delta: float) -> void:
	floor_height = _ground_height(player.global_position)
	_update_camera(delta)
	_update_silhouette()
	reticle.visible = player.health > 0
	if player.get_parent().has_meta(&"isometric_exploration"):
		reticle.visible = false
		follow_ring.visible = false
	reticle.global_position = player.controls.get_aim_point()
	reticle.global_position.y = _ground_height(reticle.global_position) + 0.03
	follow_ring.global_position = Vector3(player.global_position.x, floor_height + 0.025, player.global_position.z)


func _update_camera(delta: float) -> void:
	if rotation_locked:
		camera_yaw = 0.0
	var wanted := player.global_position + Vector3.UP * 0.45
	if player.get_parent().has_meta(&"isometric_camera_center"):
		wanted = player.get_parent().get_meta(&"isometric_camera_center")
	# Teleports and checkpoint restores snap immediately; ordinary movement
	# follows with exponential smoothing, including changes in floor height.
	if delta == 0.0 or center.distance_to(wanted) > 8.0 or _last_player_position.distance_to(player.global_position) > 4.0:
		center = wanted
		_reset_combat_impact()
	else:
		center = center.lerp(wanted, 1.0 - exp(-delta * 9.0))
	_last_player_position = player.global_position
	_update_combat_impact(delta)
	camera.global_position = center + _view_offset()
	camera.look_at(center)
	# Translate the finished camera without changing its orthographic basis.
	camera.global_position += _combat_camera_offset
	camera.size = lerpf(camera.size, zoom_target, 1.0 - exp(-delta * 12.0))


func rotate_free(pixels: float) -> void:
	if rotation_locked or get_tree().paused or not player.is_alive():
		return
	camera_yaw = wrapf(camera_yaw - pixels * FREE_ROTATION_RADIANS_PER_PIXEL, -PI, PI)


func _view_offset() -> Vector3:
	return OFFSET.rotated(Vector3.UP, camera_yaw)


func movement_basis() -> Basis:
	var right := camera.global_basis.x
	var back := camera.global_basis.z
	right.y = 0.0
	back.y = 0.0
	return Basis(right.normalized(), Vector3.UP, back.normalized())


func play_combat_impact(direction: Vector3, strength: float = 1.0) -> void:
	if get_tree().paused or SlimeGameSettings.current().camera_shake <= 0.0 or strength <= 0.0:
		return
	# Keep the kick in the image plane, independent of the hero's rotation.
	var view_axis := _view_offset().normalized()
	var screen_direction := direction - view_axis * direction.dot(view_axis)
	if screen_direction.length_squared() < 0.0001:
		screen_direction = camera.global_basis.x
	_combat_impact_direction = screen_direction.normalized()
	# Repeated contacts refresh one bounded pulse; they never accumulate drift.
	_combat_impact_strength = clampf(strength, 0.0, 1.0)
	_combat_impact_remaining = COMBAT_IMPACT_SECONDS


func get_combat_camera_offset() -> Vector3:
	# This is the currently rendered translation, also used by pointer aiming.
	return _combat_camera_offset


func _update_combat_impact(delta: float) -> void:
	var amount := SlimeGameSettings.current().camera_shake
	if amount <= 0.0 or _combat_impact_remaining <= 0.0:
		_combat_camera_offset = Vector3.ZERO
		return
	_combat_impact_remaining = maxf(0.0, _combat_impact_remaining - delta)
	var progress := 1.0 - _combat_impact_remaining / COMBAT_IMPACT_SECONDS
	var wave := cos(progress * TAU * 1.5) * pow(1.0 - progress, 2.0)
	var view_axis := _view_offset().normalized()
	var screen_direction := _combat_impact_direction - view_axis * _combat_impact_direction.dot(view_axis)
	_combat_camera_offset = screen_direction * COMBAT_IMPACT_DISTANCE * _combat_impact_strength * clampf(amount, 0.0, 1.0) * wave


func _reset_combat_impact() -> void:
	if is_instance_valid(camera):
		camera.global_position -= _combat_camera_offset
	_combat_camera_offset = Vector3.ZERO
	_combat_impact_remaining = 0.0
	_combat_impact_direction = Vector3.ZERO
	_combat_impact_strength = 0.0


func _on_camera_settings_changed() -> void:
	if SlimeGameSettings.current().camera_shake <= 0.0:
		_reset_combat_impact()


func _build_silhouette() -> void:
	_hero_visual = player.get_node("VisualRoot/SlimeHeroModelV5") as MeshInstance3D
	# Only the body surface: eyes and highlights should not show through stone.
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _hero_visual.mesh.surface_get_arrays(0))
	silhouette = MeshInstance3D.new()
	silhouette.name = "OccludedSilhouette"
	silhouette.mesh = body
	silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_silhouette_material = ShaderMaterial.new()
	_silhouette_material.shader = SILHOUETTE_SHADER
	_silhouette_material.render_priority = 10
	silhouette.material_override = _silhouette_material
	_hero_visual.add_child(silhouette)
	_update_silhouette()


func _update_silhouette() -> void:
	if not is_instance_valid(silhouette):
		return
	var source := _hero_visual.get_surface_override_material(0) as ShaderMaterial
	for parameter in POSE_PARAMETERS:
		_silhouette_material.set_shader_parameter(parameter, source.get_shader_parameter(parameter))
	_silhouette_material.set_shader_parameter("silhouette_opacity", 0.72 if player.health > 0 else 0.0)


func _ground_height(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15, at + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit["position"].y) if not hit.is_empty() else floor_height


func _ring(inner: float, outer: float, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 40
	mesh.ring_segments = 8
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
