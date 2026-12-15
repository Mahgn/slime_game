extends "res://scripts/return/islands.gd"
## A close-up of the garden. The sky opens past the edge of the ledge.

const Art = preload("res://scripts/return/menu_art.gd")
const REST := Vector3(1.25, 0.008, 0)
const AIM := Vector3(0, 0.71, 0)
const FIREFLIES := [Vector3(-0.02, 0.43, 0.87), Vector3(0.39, 0.26, 1.65),
		Vector3(2.19, 0.4, 0.14), Vector3(2.29, 0.78, -0.5), Vector3(1.63, 0.16, 1.53)]
var lights: Array[Node3D] = []
var hero := Watcher.new()
var shade := MeshInstance3D.new()
var shadow_paint := StandardMaterial3D.new()
var camera := Camera3D.new()
var moth := Node3D.new()
var wings: Array[MeshInstance3D] = []
var attention := 0.0
var look := -0.43
var hop := 1.0
var settled := 0.0


class Watcher extends "res://scripts/return/spirits.gd":
	var _eyes_at := Vector2.ZERO
	var _content := 0.0

	func watch(delta: float, point: Vector2, weight: float) -> Vector3:
		_eyes_at = _eyes_at.lerp(point, 1.0 - exp(-delta * 9.0))
		_content = maxf(0.0, _content - delta)
		var happy := smoothstep(0.0, 0.19, _content) * smoothstep(0.0, 0.13, 0.82 - _content)
		_gel.set_shader_parameter("attention", Vector3(_eyes_at.x, _eyes_at.y, happy * weight))
		_spring.rotation.z += 0.15 * weight
		return _bud_leaf.to_global(Vector3(0.67, 0.52, 0.21)) + Vector3.UP * 0.031

	func welcome() -> void:
		_content = 0.82

	func catch_light(point: Vector3) -> void:
		_gel.set_shader_parameter("visitor", Vector4(point.x, point.y, point.z, 1.0))

	func blink() -> void:
		_blink_in = 0.09


# The gameplay camera sees the plants from above. Here they are at eye level.
class CloseGarden extends "res://scripts/return/garden.gd":
	func _trail(at: Vector3, length: float, narrow: bool) -> void:
		if at.z < -5.0:
			super._trail(at, length, narrow)

	func patch(at: Vector3, size: float, flowers: bool = false, petal := Color.TRANSPARENT) -> void:
		if at.z < -5.0:
			super.patch(at, size, flowers, petal)

	func _blade(start: Vector3, elbow: Vector3, tip: Vector3, side: Vector3,
			base: Color, color: Color, small := false) -> void:
		if start.z < -5.0:
			super._blade(start, elbow, tip, side, base, color, small)
			return
		# Match the bend of the gameplay ribbon to the ridged close-up leaf.
		_leaf(start, elbow.lerp(start.lerp(tip, 0.5), 0.24), tip, side, base, color)

	func plant_bed(at: Vector3, size: float) -> void:
		super.patch(at, size)

	# Curved stems and cupped flowers. All petal vertices use the same
	# wind sample as the last stem ring, even on the windward side.
	func wildflowers(at: Vector3, height: float, lean: float, tint: Color) -> void:
		_roots.append(at)
		sway(at, _roots.size())
		_sprays.seed = hash(at)
		var spread := 1.0 if lean < 0 else -1.0
		for i in (3 if height >= 0.45 else 2):
			var size := height if i == 0 else height * _sprays.randf_range(0.52, 0.78)
			var offset := lean + spread * (0.0 if i == 0 else (-0.19 if i == 1 else 0.16))
			var tip := at + Vector3(offset, size, _sprays.randf_range(-0.09, 0.09))
			var elbow := at.lerp(tip, 0.56) + Vector3(-offset * 0.33, 0.044, 0.04)
			var path: Array[Vector3] = []
			var widths: Array[float] = []
			for j in 8:
				var t := j / 7.0
				path.append(at.bezier_interpolate(elbow, elbow.lerp(tip, 0.40), tip, t))
				widths.append(lerpf(0.012, 0.005, t))
			_tube(path, widths, 1, 5, Color("135445"), Color("c2d682"))
			var d := Vector3(signf(offset), 0.45, 0.3)
			_leaf(path[2], path[2] + d * size * 0.28 + Vector3.UP * 0.07,
					path[2] + d * size * 0.44, Vector3(0, 0.056, -0.07), Color("166759"), Color("a6c85f"))
			var normal := Vector3(_sprays.randf_range(-0.55, 0.55), _sprays.randf_range(0.45, 1.32), 0.75).normalized()
			_cup(tip, normal, size * 0.17, tint)

	func _cup(center: Vector3, normal: Vector3, radius: float, tint: Color) -> void:
		var axis := Vector3.UP.cross(normal).normalized()
		var phase := _sprays.randf_range(0, TAU)
		for i in 5:
			var reach := axis.rotated(normal, phase + TAU * i / 5.0)
			var side := normal.cross(reach)
			var length := radius * _sprays.randf_range(0.86, 1.12)
			var edge := tint.lerp(Color("fffbdf"), _sprays.randf_range(0.27, 0.95))
			for j in 7:
				var t := j / 6.0
				var curl := 0.43 * t + 0.09 * t * t
				var p := center + (reach * t + normal * curl) * length
				var width := pow(sin(t * 2.95), 0.66) * (0.34 + 0.28 * t)
				var col := Color("f49e3c").lerp(tint, smoothstep(0, 0.55, t)).lerp(edge, t * t)
				var n := _light.point(p - side * width * length, normal, col.darkened(0.12), 0, center.y)
				_light.point(p - normal * width * length * 0.19, normal, col, 0, center.y)
				_light.point(p + (side + normal * 0.19) * width * length, normal, col.lightened(0.08), 0, center.y)
				if j:
					_light.quad(n - 3, n - 2, n + 1, n)
					_light.quad(n - 2, n - 1, n + 2, n + 1)
		var heart := _light.point(center + normal * radius * 0.42, normal, Color("fffccc"), 0, center.y)
		for i in 11:
			var sun := axis.rotated(normal, phase + TAU * i / 10.0)
			var p := center + (sun * 0.29 + normal * 0.15) * radius
			var n := _light.point(p, normal, Color("ffad35"), 0, center.y)
			if i:
				_light.tri(heart, n - 1, n)

	func _leaf(start: Vector3, bend: Vector3, tip: Vector3, side: Vector3,
			base: Color, color: Color, pointed: bool = false) -> void:
		if start.z < -5.0:
			super._leaf(start, bend, tip, side, base, color, pointed)
			return
		var normal := side.cross(tip - start).normalized()
		if normal.dot(Vector3(0, 0.35, 1)) < 0:
			normal = -normal
		var edge := side.normalized() * 0.19
		for i in 9:
			var t := i / 8.0
			var p := start.bezier_interpolate(start.lerp(bend, 0.92), bend.lerp(tip, 0.16), tip, t)
			var width := pow(maxf(0.0, sin(t * PI)), 0.75) * 0.76 + 0.005
			var tone := base.lerp(color, t)
			var n := _plants.point(p - side * width, normal - edge, tone, t * 0.45)
			_plants.point(p + normal * side.length() * width * 0.22, normal, tone.lightened(0.048), t * 0.45)
			_plants.point(p + side * width, normal + edge, tone, t * 0.45)
			if i:
				_plants.quad(n - 3, n - 2, n + 1, n)
				_plants.quad(n - 2, n - 1, n + 2, n + 1)

	func maple() -> void:
		_sprays.seed = 4819
		var fork := Vector3(2.7, 2.0, -0.76)
		_tube([Vector3(3.1, 0.5, -1.02), Vector3(3.25, 1.37, -0.94), fork],
				[0.13, 0.082, 0.064], 1, 7, Color("26192c"), Color("874236"))
		for bud: Vector3 in [Vector3(1.52, 2.19, -0.42), Vector3(1.96, 2.0, -0.36),
				Vector3(2.18, 2.24, -0.58), Vector3(2.23, 1.84, -0.52),
				Vector3(2.48, 2.01, -0.24), Vector3(2.77, 2.2, -0.53),
				Vector3(2.95, 1.83, -0.4), Vector3(3.04, 1.6, -0.48),
				Vector3(2.93, 1.44, -0.59), Vector3(2.54, 1.69, -0.52),
				Vector3(1.43, 2.32, -0.28), Vector3(1.19, 2.18, -0.48)]:
			var joint := fork.lerp(bud, 0.57) + Vector3.UP * 0.09
			_tube([fork, joint, bud], [0.035, 0.021, 0.006], 1, 5, Color("2a1a2a"), Color("874236"))
			for i in 17:
				var angle := i * 2.4 + _sprays.randf_range(-0.3, 0.3)
				var radius := _sprays.randf_range(0.02, 0.22)
				var origin := bud + Vector3(sin(angle), -cos(angle) * 0.68, _sprays.randf_range(-1, 1)) * radius
				var size := _sprays.randf_range(0.11, 0.22)
				var sun := clampf(0.49 - 0.32 * sin(angle) + _sprays.randf_range(-0.33, 0.33), 0, 1)
				var base := Color("732032").lerp(Color("dc4729"), sun)
				var rim := Color("b63027").lerp(Color("ffad3d"), sun)
				var core := _light.point(origin, Vector3.BACK, base)
				# Five lobes fan out from the petiole, brighter along the sunlit edges.
				for j in range(-5, 6):
					var a := angle + j * 0.307
					var reach := size * (1.0 - absf(j) * 0.091) * (1.0 if j % 2 == 0 else 0.47)
					var offset := Vector3(sin(a), -cos(a) * 0.85, 0.25) * reach
					var n := _light.point(origin + offset, Vector3.BACK, rim if j % 2 == 0 else base)
					if j > -5:
						_light.tri(core, n - 1, n)


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	add_child(camera)
	camera.fov = 21.0
	camera.far = 62.0
	camera.rotation_degrees.x = -12.0
	camera.position = AIM + camera.basis.z * 9.0
	camera.current = true
	garden.free()
	garden = CloseGarden.new()
	build()
	garden.set_focus(Vector3(0, -20, 0))
	add_child(hero)
	hero.position = REST
	hero.build_slime()
	_shadow()
	_firefly()


func _lighting() -> void:
	super._lighting()
	sky.set_shader_parameter("evening", 0.72)
	sky.set_shader_parameter("drift", Vector2(0.17, -0.08))
	var env := get_world_3d().environment
	env.fog_depth_begin = 17.0
	env.fog_depth_end = 56.0
	env.fog_light_color = Color("a592aa")
	# A broad patch of warm sky beyond the sprout, below the maple.
	halo(Vector3(2.07, 0.98, -6.0), Color(1.0, 0.65, 0.32, 0.86), 9.2)


func _first_garden() -> void:
	spring_sites = []
	tapered = true
	# The low camera sees the curved foreground leaves edge-on. Skip overhead grass cards.
	scatter_grass = false
	_island(1.9, 0.25, 0, 6.2, 4.65, [
		-1.18,-0.77, -0.61,-1.78, 0.53,-1.64, 1.63,-1.46, 2.92,-2.36,
		4.04,-2.07, 4.95,-1.23, 4.61,0.12, 4.98,1.15, 3.83,1.96,
		2.25,2.68, 0.22,2.54, -0.74,2.09, -1.17,0.89, -0.86,0.22])
	_tree(Vector3(3.19, 0, -1.05), 0.94)
	var close := garden as CloseGarden
	close.maple()
	_contact(REST, 0.91)
	# Banks of different heights frame the low camera without crossing the face.
	for tuft: Vector3 in [Vector3(-0.42, 0.4, 0.87), Vector3(0.08, 1.84, 1.26),
			Vector3(0.42, 1.94, 0.78), Vector3(2.57, 0.61, 1.19),
			Vector3(2.08, 1.7, 1.04), Vector3(2.54, -0.28, 0.73),
			Vector3(1.09, 2.18, 0.46), Vector3(1.45, 2.12, 0.54),
			Vector3(-0.15, -1.12, 0.49), Vector3(0.23, -1.36, 0.37),
			Vector3(-0.71, -0.56, 1.26), Vector3(-0.87, 0.44, 1.05),
			Vector3(-0.52, 1.66, 1.38), Vector3(-0.18, 2.1, 1.32),
			Vector3(0.57, 2.43, 0.84), Vector3(0.88, 2.44, 0.48),
			Vector3(1.34, 2.51, 0.66), Vector3(1.69, 2.4, 0.97),
			Vector3(2.09, 2.32, 1.57), Vector3(2.32, 1.15, 1.36),
			Vector3(2.24, -0.65, 0.71), Vector3(2.71, 0.18, 1.36)]:
		var foot := Vector3(tuft.x, 0, tuft.y)
		_contact(foot, 0.46 * tuft.z)
		close.plant_bed(foot, tuft.z)
	close.wildflowers(Vector3(-0.53, 0, 1.6), 0.53, -0.16, Color("92c5ef"))
	close.wildflowers(Vector3(0.037, 0, 1.91), 0.66, 0.12, Color("ffb87e"))
	close.wildflowers(Vector3(0.45, 0, 2.32), 0.37, 0.06, Color("93c7ff"))
	close.wildflowers(Vector3(1.74, 0, 2.28), 0.38, -0.075, Color("e78c62"))
	close.wildflowers(Vector3(2.22, 0, 1.6), 0.56, -0.16, Color("a4dded"))
	close.wildflowers(Vector3(2.57, 0, 0.64), 0.39, 0.10, Color("ffbc77"))
	close.wildflowers(Vector3(-0.39, 0, -0.61), 0.36, 0.02, Color("83c2e6"))


func _shadow() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.59, 0.77, 1.0])
	gradient.colors = PackedColorArray([Color("080f20ea"), Color("080f20da"), Color("080f2055"), Color("080f2000")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	var material := shadow_paint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = texture
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.67, 1.51)
	plane.material = material
	shade.mesh = plane
	shade.position = REST + Vector3(0, 0.01, 0.04)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)


# No collision bodies or route markings in this tableau.
func _solid(poly: PackedVector2Array, _y: float) -> void:
	bank_rims.append(poly)


func _block(_p: Vector3, _r: float, _h: float) -> void:
	pass


func _finish(st: SurfaceTool, lit: bool) -> void:
	if not lit:
		super._finish(st, lit)


func _seeds() -> void:
	super._seeds()
	var mm := motes.multimesh
	mm.visible_instance_count = 64
	for i in mm.visible_instance_count:
		var point := Vector3(rng.randf_range(-4.0, 4.5), rng.randf_range(0.0, 3.4), rng.randf_range(-8.0, -1.1))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.10, 0.38)), point))


func _firefly() -> void:
	for p: Vector3 in FIREFLIES:
		var light := halo(p, Color(1.0, 0.58, 0.08, 0.52), 0.41)
		halo(p, Color(1, 0.86, 0.49, 1), 0.085).reparent(light)
		lights.append(light)
	add_child(moth)
	var glow_spot := halo(Vector3.ZERO, Color(1.0, 0.57, 0.12, 0.79), 0.58)
	glow_spot.reparent(moth)
	var pearl := SphereMesh.new()
	pearl.radius = 0.014
	pearl.height = 0.073
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff3bc")
	pearl.material = mat
	var body := MeshInstance3D.new()
	body.mesh = pearl
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moth.add_child(body)
	var panel := _wing()
	for side in [-1, 1]:
		var wing := MeshInstance3D.new()
		wing.mesh = panel
		wing.scale.x = side
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		moth.add_child(wing)
		wings.append(wing)


func _wing() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for outline in [Art.HIND, Art.FORE]:
		for i in range(2, outline.size()):
			for p: Vector2 in [outline[0], outline[i - 1], outline[i]]:
				st.set_color(Color("ff891e").lerp(Color("fffbd3"), minf(p.length() / 15.0, 1)))
				st.add_vertex(Vector3(p.x, -p.y, -0.023 * p.x * p.x - p.y * 0.18) * 0.0083)
	return st.commit()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		attention = 1.65
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hop < 0.9 or $"../Interface/Menu".page != "main":
			return
		var center := camera.unproject_position(REST + Vector3.UP * 0.48)
		var radius := camera.unproject_position(REST + Vector3(0.56, 0.48, 0)).x - center.x
		if event.position.distance_to(center) <= radius:
			hop = 0.0
			hero.blink()


func _process(delta: float) -> void:
	super._process(delta)
	var t := clock
	hop = minf(hop + delta, 1.0)
	var startled := smoothstep(0.0, 0.21, hop) * (1.0 - smoothstep(0.35, 1.0, hop))
	for i in lights.size():
		var phase := i * 2.4 + t * (0.62 + 0.06 * i)
		var drift := Vector3(0.12 * sin(phase), 0.08 * cos(phase * 1.73), 0.09 * cos(phase))
		lights[i].position = FIREFLIES[i] + drift * (1.0 + startled) + Vector3.UP * startled * 0.23

	# A slow loop with a short, still moment on the sprout.
	var cycle := fmod(t, 13.0)
	var angle := TAU * cycle / 13.0
	var land := smoothstep(3.0, 5.1, cycle) * (1.0 - smoothstep(7.5, 9.0, cycle))
	var weight := land * (1.0 - startled)
	var flight := Vector3(0.36 + 0.26 * sin(angle * 2.0) + 0.09 * sin(angle * 5.0),
			0.96 + 0.21 * cos(angle * 3.0) + 0.044 * sin(angle * 11.0), 0.68 + 0.38 * cos(angle * 2))
	flight += Vector3(-0.15, 0.24, 0) * startled
	if weight >= 0.98 and settled < 0.98:
		hero.welcome()
	settled = weight
	var perch := _watch(delta, flight, weight)
	moth.position = flight.lerp(perch, weight) + Vector3.UP * (0.36 * sin(weight * PI))
	hero.catch_light(camera.to_local(moth.global_position))
	moth.rotation.z = lerpf(-0.32 * cos(angle * 5), 0.3, weight)
	moth.rotation.y = -0.27 * sin(angle * 3)
	var flutter := 0.71 + 0.53 * sin(t * 27.0 + sin(angle * 7.0))
	var fold := lerpf(flutter, 0.83 + 0.21 * sin(t * 3.3), smoothstep(0.90, 1.0, weight))
	for i in wings.size():
		wings[i].rotation.y = (1 - 2 * i) * fold


func _watch(delta: float, flight: Vector3, weight: float) -> Vector3:
	attention = maxf(0.0, attention - delta)
	var pointer := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size
	var direction := clampf((pointer.x - 0.76) * 1.7, -0.78, 0.36)
	var idle := lerpf((flight.x - REST.x) * 0.64, -0.16, weight)
	look = lerpf(look, lerpf(idle, direction, smoothstep(0.0, 0.55, attention)), 1.0 - exp(-delta * 5.0))
	var jump := clampf(hop - 0.19, 0, 0.4)
	var height := 9.0 * jump * (0.4 - jump)
	var vertical := 3.6 - 18.0 * jump if height > 0 else 0.0
	var charge := smoothstep(0.0, 0.15, hop) * (1.0 - smoothstep(0.15, 0.21, hop))
	hero.position = REST + Vector3.UP * height
	shade.scale = Vector3.ONE * (1.0 - 0.48 * height)
	shadow_paint.albedo_color.a = 1.0 - height * 1.84
	hero.pose(minf(delta, 0.035), Vector3(look, 0, 1), 0, vertical, charge, 0, 0, false,
			Vector3.ZERO, 0, height <= 0.0)
	var lift := lerpf(smoothstep(0.82, 1.22, flight.y) * 0.027, 0.041, weight)
	var cursor := Vector2(direction * 0.08, clampf(0.53 - pointer.y, -0.5, 0.5) * 0.12)
	var target := Vector2(idle * 0.067, lift).lerp(cursor, smoothstep(0.0, 0.55, attention))
	return hero.watch(delta, target, weight)
