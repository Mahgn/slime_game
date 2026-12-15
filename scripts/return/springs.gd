extends RefCounted
## Each spring has a shallow basin, a stone dividing the lip, and two or
## three currents. UV.y is travel time, so flecks speed up as the water falls.

# Centre at the island edge (xyz) and width of the mouth (w).
const SITES := [
	Vector4(0.30, 2.90, -0.31, 1.43),
	Vector4(8.00, 1.36, -4.71, 1.20),
	Vector4(-3.55, 0.00, 7.63, 1.69),
	Vector4(12.90, 0.00, 8.18, 1.46),
]
# Span along the lip, sideways drift and forward reach of each current.
const CURRENTS := [
	[Vector4(-0.49, 0.15, -0.32, 1.55), Vector4(0.21, 0.48, 0.26, 1.00)],
	[Vector4(-0.49, -0.32, -0.24, 0.84), Vector4(-0.24, 0.49, 0.35, 1.70)],
	[Vector4(-0.49, -0.13, -0.45, 1.36), Vector4(-0.07, 0.31, 0.06, 1.63),
		Vector4(0.35, 0.50, 0.46, 0.94)],
	[Vector4(-0.49, 0.23, -0.12, 1.21), Vector4(0.29, 0.49, 0.58, 1.51)],
]
const STEPS := [0, 1, 2, 2, 1, 3]


static func build(index: int, material: ShaderMaterial, site := Vector4.ZERO) -> MeshInstance3D:
	if site.w == 0:
		site = SITES[index]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	surface.set_color(Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 726 + index
	var droplets := RandomNumberGenerator.new()
	droplets.seed = 1527 + index
	# Approach the lip from a hollow between the rocks.
	var bend := rng.randf_range(-0.23, 0.23)
	var rows: Array[Vector3] = [
		Vector3(bend, 0.055, -1.02), Vector3(bend, 0.061, -0.71),
		Vector3(-bend*0.36, 0.054, -0.36), Vector3(0, 0.046, 0.055)]
	var widths := [0.26, 0.81, 1.12, 1.0]
	for i in range(1, rows.size()):
		_strip(surface, rows[i-1], rows[i], widths[i-1]*site.w, widths[i]*site.w,
				(i-4)*0.13, (i-3)*0.13, Vector2(index+1, 0))
	for course: Vector4 in CURRENTS[index]:
		var width := (course.y - course.x)*site.w
		var origin := Vector3((course.x + course.y)*0.5*site.w, 0.046, 0.055)
		var last := origin
		var span := width
		var flow := Vector2(rng.randf_range(1, 22), width)
		for i in range(1, 17):
			var t := i/16.0
			var point := origin + Vector3(course.z*t, -8.4*t*t, course.w*t)
			var next_span := width*(1.0 - 0.28*sin(t*PI) + 0.34*t)
			# Leave spare mesh around the narrowing sheet for the ragged edges.
			next_span += 0.25*smoothstep(0.0,0.42,t)
			_strip(surface, last, point, span, next_span, (i-1)/16.0, t, flow)
			span = next_span
			last = point
		_spray(surface, rng, droplets, origin, course, width)
	var stream := MeshInstance3D.new()
	stream.name = "Spring%d" % index
	stream.position = Vector3(site.x, site.y, site.z)
	stream.mesh = surface.commit()
	# All six vertices start at the emitter. Include the windward and leeward
	# extremes of the airborne spray as well as the full depth of the sheet.
	stream.custom_aabb = stream.mesh.get_aabb().merge(
		AABB(Vector3(-4, -7, -1.2), Vector3(10, 9, 5)))
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return stream


static func _strip(surface: SurfaceTool, a: Vector3, b: Vector3, wa: float, wb: float,
		ta: float, tb: float, flow: Vector2) -> void:
	surface.set_uv2(flow)
	for vertex: int in STEPS:
		var u := float(vertex % 2)
		surface.set_uv(Vector2(u, ta if vertex < 2 else tb))
		surface.add_vertex((a if vertex < 2 else b) + Vector3.RIGHT *
				(u - 0.5)*(wa if vertex < 2 else wb))


static func _spray(surface: SurfaceTool, rng: RandomNumberGenerator,
		droplets: RandomNumberGenerator, origin: Vector3, course: Vector4, width: float) -> void:
	# Heavy drops spill over the lip and follow the current.
	for i in ceili(17*width):
		var side := -1.0 if i%2 else 1.0
		var start := origin + Vector3(side*width*rng.randf_range(0.12, 0.46), 0, 0.03)
		surface.set_uv2(Vector2(-rng.randf_range(0.1, 1.1), rng.randf_range(0.8, 1.4)))
		surface.set_color(Color(0.5 + (course.z + side*rng.randf_range(0.26, 0.79))*0.3,
				rng.randf(), course.w*0.4, rng.randf_range(0.38, 1.0)))
		_quad(surface, start)
	# Finer spray breaks away at different heights on the torn edges. Negative
	# UV2.y marks windborne drops. A second phase band carries soft vapour.
	for i in ceili(65 * width):
		var mist := i % 8 == 0
		var side := -1.0 if droplets.randf() < 0.5 else 1.0
		var t := droplets.randf_range(0.03, 0.46)
		var start := origin + Vector3(course.z*t, -8.4*t*t, course.w*t)
		start.x += side * width * droplets.randf_range(0.25, 0.43)
		start.z += 0.025
		var phase := droplets.randf_range(0.1, 1.1) + (2.0 if mist else 0.0)
		surface.set_uv2(Vector2(-phase, -droplets.randf_range(0.68, 1.08)))
		surface.set_color(Color(0.5 + (course.z + side*droplets.randf_range(0.35, 1.0))*0.3,
				droplets.randf(), course.w*0.4, droplets.randf_range(0.6, 1.0)))
		_quad(surface, start)
	surface.set_color(Color.WHITE)


static func _quad(surface: SurfaceTool, start: Vector3) -> void:
	for vertex: int in STEPS:
		surface.set_uv(Vector2(vertex%2, vertex>>1))
		surface.add_vertex(start)
