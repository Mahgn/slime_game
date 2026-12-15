extends Node3D
## A single channel for the whole strike, including the faint descending leader.
## The garden owns the clock, so a pause also holds the light and the afterimage.
const LINGER := 0.46
const HEAD := Vector3(0, 0.97, 0)
const PROJECTION := 0.788 # cos(38 degrees), fixed orthographic view
var channel := MeshInstance3D.new()
var pool := MeshInstance3D.new()
var light := OmniLight3D.new()
var arc := ShaderMaterial.new()
var ripple := ShaderMaterial.new()
var age := 0.0
var _vertex := 0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 73416
	arc.shader = preload("res://shaders/return/lightning.gdshader")
	ripple.shader = preload("res://shaders/return/charge.gdshader")
	channel.material_override = arc
	pool.material_override = ripple
	var floor_wave := PlaneMesh.new()
	floor_wave.size = Vector2(5.6, 5.6)
	pool.mesh = floor_wave
	for item in [pool, channel]:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
	light.omni_range = 4.7
	add_child(light)
	clear()

func clear() -> void:
	hide()
	light.light_energy = 0.0
	age = 0.0

func cancel_warning() -> void:
	if age < 0.0:
		clear()

func charge(center: Vector3, hero: Vector3, elapsed: float) -> void:
	if elapsed < 0.49:
		return
	if not visible:
		channel.mesh = _branching_arc()
		pool.position = center + Vector3.UP * 0.055
		show()
	channel.position = hero + HEAD
	light.position = channel.position + Vector3.UP * 0.62
	age = elapsed - 1.0
	channel.visible = age > -0.21
	light.light_color = Color("968aff")
	light.light_energy = 0.62 * smoothstep(-0.49, 0.0, age)
	_update_materials()

func strike(caught: bool) -> void:
	age = 0.0
	if not caught:
		# The unprotected slime flattens under the hit.
		channel.position.y -= 0.26
	arc.set_shader_parameter("caught", caught)
	ripple.set_shader_parameter("caught", caught)
	light.light_color = Color("80eaff") if caught else Color("c4acff")
	advance(0.0)

func advance(dt: float) -> void:
	if not visible or age < 0.0:
		return
	age += dt
	if age >= LINGER:
		clear()
		return
	var echo := exp(-pow((age - 0.11) / 0.032, 2.0))
	light.light_energy = 2.3 * exp(-age * 12.0) + 0.75 * echo
	channel.visible = age < 0.34
	_update_materials()

func _update_materials() -> void:
	arc.set_shader_parameter("age", age)
	ripple.set_shader_parameter("age", age)

# Build in projected metres, from the contact point towards the sky. All forks
# grow down from exact channel vertices. Randomness is local to this effect.
func _branching_arc() -> ArrayMesh:
	_vertex = 0
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := PackedVector2Array([Vector2.ZERO])
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	for knot in [Vector2(0.38,1.35), Vector2(-0.16,2.14), Vector2(1.19,3.98),
			Vector2(0.68,4.55), Vector2(1.64,6.83), Vector2(0.51,8.15), Vector2(2.18,14.0)]:
		var end := Vector2(knot.x * side + _rng.randf_range(-0.42,0.42), knot.y * _rng.randf_range(0.95,1.05))
		_fracture(path, path[-1], end, 3 if knot.y < 8.0 else 4)
	_ribbon(mesh, path, 0)
	for root in [10, 18, 24, 30, 37, 46, 53]:
		side = -side
		# Start from an outward corner so the twig clears the trunk.
		var anchor := path[root]
		for i in range(root-3, root+4):
			if side * (path[i].x - anchor.x) > 0.0:
				anchor = path[i]
		var reach := minf(anchor.y * 0.75, _rng.randf_range(1.35, 3.65))
		var end := anchor + Vector2(side * reach, -reach * _rng.randf_range(0.44, 1.1))
		var twig := PackedVector2Array([anchor])
		_fracture(twig, anchor, end, 4)
		_ribbon(mesh, twig, 1)
		for index in [4, 10]:
			var fork := PackedVector2Array([twig[index]])
			var spur := (end-twig[index]).normalized() * anchor.distance_to(end)
			spur = spur.rotated(_rng.randf_range(0.62,1.04)*side*(-1 if index==4 else 1))
			_fracture(fork, fork[0], fork[0]+spur*_rng.randf_range(0.18,0.41), 3)
			_ribbon(mesh, fork, 2)
	# Short, soft flare at the meeting of the channel and the shell.
	for uv in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(1,-1)]:
		mesh.set_uv(uv)
		mesh.set_uv2(Vector2(3,0))
		mesh.add_vertex(Vector3(uv.x*1.72, uv.y*1.1, 0.04))
		mesh.add_index(_vertex)
		_vertex += 1
	return mesh.commit()

func _fracture(path: PackedVector2Array, a: Vector2, b: Vector2, levels: int) -> void:
	if levels == 0:
		path.append(b)
		return
	var hinge := a.lerp(b, _rng.randf_range(0.39,0.61)) + (b-a).orthogonal()*_rng.randf_range(-0.215,0.215)
	_fracture(path, a, hinge, levels-1)
	_fracture(path, hinge, b, levels-1)

func _ribbon(mesh: SurfaceTool, path: PackedVector2Array, depth: int) -> void:
	var start := _vertex
	for i in path.size():
		var a := path[maxi(0,i-1)].direction_to(path[i]).orthogonal()
		var b := path[i].direction_to(path[mini(i+1,path.size()-1)]).orthogonal()
		var normal := (a+b).normalized()
		var u := float(i) / (path.size()-1)
		var taper := 1.0 if depth==0 else 1.0 - 0.82*u
		var radius: float = [0.26, 0.12, 0.068][depth] * taper * _rng.randf_range(0.81,1.16)
		var offset := normal * radius / maxf(0.65, normal.dot(b if i+1<path.size() else a))
		# Clip the inner edge at tight corners. Leave the bright centreline
		# intact so even a short segment cannot fold its glow over the core.
		var limit := 1.0
		if i>0 and i+1<path.size():
			var span := minf(path[i].distance_to(path[i-1]),path[i].distance_to(path[i+1]))
			limit = minf(1.0, 0.48*span / maxf(0.001, absf(offset.cross(a))))
		for side in [-1,0,1]:
			var x: float = side * (limit if side * a.cross(b)<0.0 else 1.0)
			var p := path[i] + offset*x
			mesh.set_uv(Vector2(x, path[i].y))
			mesh.set_uv2(Vector2(depth, u))
			mesh.add_vertex(Vector3(p.x, p.y/PROJECTION, 0.0))
			_vertex += 1
		if i>0:
			for corner in [0,1,3, 1,4,3, 1,2,4, 2,5,4]:
				mesh.add_index(start+3*(i-1)+corner)
