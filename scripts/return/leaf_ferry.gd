extends Node3D
## A giant water lily carried by the warm updraft between the two sun gardens.
## The route calls advance before move_and_slide, including during the return trip.

const Lily = preload("res://scripts/return/lily.gd")
const RADIUS := 2.25
const SOUTH_BANK := -9.0
const NORTH_BANK := -18.0
const BERTH := 1.64
const SOUTH := SOUTH_BANK - BERTH
const NORTH := NORTH_BANK + BERTH
const FOLD := RADIUS - BERTH + 0.045
const CROSSING := 3.45
const RISE := 0.85

var moving := false
var ready_to_board := false
var north := false
var _revealed := false
var _age := 0.0
var _elapsed := 0.0
var _reset := false
var _deck := AnimatableBody3D.new()
var _leaf := Node3D.new()
var _pad: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _petals: Array[MeshInstance3D] = []


func build() -> void:
	_deck.position.z = SOUTH
	_deck.collision_layer = 0
	_deck.collision_mask = 0
	add_child(_deck)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS
	cylinder.height = 0.3
	var shape := CollisionShape3D.new()
	shape.position.y = -0.15
	shape.shape = cylinder
	_deck.add_child(shape)
	_deck.add_child(_leaf)
	_leaf.hide()
	_build_leaf()


func reveal() -> void:
	_revealed = true


func retry(game) -> void:
	if not _revealed:
		return
	var p := to_local(game.player.global_position)
	# Only a respawn on one of our banks should relocate the leaf.
	if absf(p.x) > 9.0 or p.z < -32.0 or p.z > 9.0:
		return
	north = p.z < (NORTH + SOUTH) * 0.5
	moving = false
	ready_to_board = false
	# Let move_and_slide clear the previous platform before the deck teleports.
	_reset = true


func riding_step(player: CharacterBody3D, step: Vector3) -> Vector3:
	# Holding forward on boarding should carry the player to the next shore.
	# Leave reverse, sideways movement and jumping under the player's control.
	if moving and player.is_on_floor():
		var offset := to_local(player.global_position) - _deck.position
		var heading := 1.0 if north else -1.0
		if step.z * heading > 0 and Vector2(offset.x, offset.z).length() < RADIUS:
			step.z *= 1.0 - smoothstep(0.0, 0.82, offset.z * heading)
	return step


func advance(game, dt: float) -> void:
	if not _revealed:
		return
	var p := to_local(game.player.global_position)
	var grounded: bool = game.player.is_on_floor() and absf(p.y) < 0.12
	_age += dt
	if _reset:
		_deck.position.z = NORTH if north else SOUTH
		ready_to_board = _age >= RISE
		_reset = false
	elif _deck.collision_layer == 0:
		_leaf.show()
		var t := smoothstep(0, RISE, _age)
		_leaf.position.y = -1.6 * (1.0 - t)
		_leaf.scale = Vector3.ONE * (0.25 + 0.75 * t)
		if _age >= RISE:
			_deck.collision_layer = 1
			ready_to_board = true
	elif moving:
		# Air braking quickly cancels inherited speed. Ease off if a jumping
		# passenger starts slipping towards the trailing edge.
		var speed := 1.0
		if p.y > 0.04 and absf(p.x)<RADIUS:
			var lag := (p.z - _deck.position.z) * (-1.0 if north else 1.0)
			speed -= smoothstep(0.55, 1.72, lag)
		_elapsed += dt * speed
		var t := smoothstep(0.0, CROSSING, _elapsed)
		_deck.position.z = lerpf(SOUTH, NORTH, 1.0 - t if north else t)
		if _elapsed >= CROSSING:
			north = not north
			moving = false
	elif grounded:
		var offset := Vector2(p.x, p.z - (NORTH if north else SOUTH))
		# Wait for the rider to step off before accepting a return trip.
		if (p.z < NORTH_BANK if north else p.z > SOUTH_BANK):
			ready_to_board = true
		var remote_z := SOUTH_BANK if north else NORTH_BANK
		var recall := Vector2(p.x, p.z - remote_z).length() < 3.2
		if recall or (ready_to_board and offset.length() < 1.06):
			moving = true
			ready_to_board = false
			_elapsed = 0.0
	_animate()


func _part(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _folding_pad(flat: ArrayMesh) -> ArrayMesh:
	# The cylinder overlaps the bank for seamless boarding. Ease the lip back
	# over the solid floor at that end, leaving the other half fully extended.
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("South")
	mesh.add_blend_shape("North")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var base := flat.surface_get_arrays(0)
	var points: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var folds: Array[Array] = []
	for side: int in [1, -1]:
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		var delta := PackedVector3Array()
		delta.resize(points.size())
		for i in points.size():
			var t := maxf(0.0, points[i].z * side / RADIUS)
			delta[i].z = -side * FOLD * t * t
		shape[Mesh.ARRAY_VERTEX] = delta
		var normals := PackedVector3Array()
		normals.resize(points.size())
		shape[Mesh.ARRAY_NORMAL] = normals
		folds.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, folds)
	mesh.surface_set_material(0, flat.surface_get_material(0))
	return mesh


func _build_leaf() -> void:
	_pad = _part(_leaf, _folding_pad(Lily.pad(RADIUS, 0.0, true)))
	var sepal := Lily.petal(true)
	for side: int in [-1, 1]:
		for i in 4:
			var a := (0.34 * i - 0.51) * side
			var blade := _part(_leaf, sepal)
			blade.position = Vector3(cos(a) * side, -0.15, sin(a)) * 1.47
			blade.rotation.y = -a if side > 0 else PI + a
			blade.scale = Vector3(1.05 + 0.19 * cos(i * 3.1), 0.5, 1.24)
			_petals.append(blade)
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE * 0.62
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://shaders/return/halo.gdshader")
	halo.set_shader_parameter("hue", Color(1.0,0.61,0.19,0.75))
	glow.material = halo
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 6
	dot.rings = 3
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("fff7a4")
	dot.material = light
	for i in 7:
		var fly := _part(_leaf, dot)
		_part(fly, glow)
		_sparks.append(fly)


func _animate() -> void:
	var south_fold := clampf(1.0 - (SOUTH - _deck.position.z) / FOLD, 0.0, 1.0)
	var north_fold := clampf(1.0 - (_deck.position.z - NORTH) / FOLD, 0.0, 1.0)
	_pad.set_blend_shape_value(0, south_fold)
	_pad.set_blend_shape_value(1, north_fold)
	_leaf.rotation.y = 0.055 * sin(_age * 1.14) * (1.0 - south_fold - north_fold)
	_leaf.rotation.z = 0.012 * sin(_age * 1.93)
	for i in _petals.size():
		var beat := 0.1 * sin(_age * 2.7 + 0.86 * i)
		_petals[i].rotation.z = 0.13 + beat * (1.6 if moving else 0.6)
	for i in _sparks.size():
		var phase := i * 2.4 + _age * 0.64
		var r := 1.84 + 0.24 * sin(phase * 2.3)
		var fly := _sparks[i]
		fly.position = Vector3(cos(phase)*r, 0.54 + 0.35*sin(phase*3.1+i), sin(phase)*r)
		fly.position.z *= 1.0 - 0.28 * (south_fold if fly.position.z > 0 else north_fold)
		fly.scale = Vector3.ONE * (0.82 + 0.43 * sin(phase * 5.3))
