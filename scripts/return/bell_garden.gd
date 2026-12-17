extends "res://scripts/return/islands.gd"
## Three courts share the light of the route. Each bell grows out of a
## different stone flower, with a clear strip of paving at every crossing.


func _first_garden() -> void:
	spring_sites = []
	tapered = true
	light_corner = Vector2(-31, -31)
	light_span = 62.0
	_court(0, 9, Shore.CHIME, Color("41897f"), 5, 0.26)
	_court(-23, 7, Shore.WEST_CHIME, Color("5b80a6"), 3, -0.48)
	_court(23, 7, Shore.EAST_CHIME, Color("92769c"), 7, 0.10)

	# Frame the gate with the tallest trees. The near banks stay low so the
	# crowns never hide the bell, incoming waves or the jumping lanes.
	_arch(Vector3(0, 0, -6.75))
	_tree(Vector3(-3.87, 0, -7.46), 1.04, false)
	_tree(Vector3(4.28, 0, -7.63), 1.19)
	_tree(Vector3(-5.91, 0, -4.95), 0.78)
	_tree(Vector3(5.96, 0, -3.48), 0.82, false)
	_tower(Vector3(-5.83, 0, 5.84), 1.13)
	_tower(Vector3(5.65, 0, 6.16), 0.68)
	_lamp(Vector3(-2.96, 0, 6.51))
	_lamp(Vector3(-5.96, 0, 1.79))
	_lamp(Vector3(-5.24, 0, 2.90))

	# The west court is tucked into blue foliage and broken pillars.
	_tree(Vector3(-28.82, 0, -2.31), 1.03, false)
	_tree(Vector3(-25.97, 0, -5.76), 1.22, false)
	_tree(Vector3(-19.62, 0, -6.43), 0.81)
	_tower(Vector3(-28.56, 0, 3.27), 1.57)
	_tower(Vector3(-26.61, 0, 5.8), 0.73)
	_lamp(Vector3(-21.32, 0, -6.45))
	_lamp(Vector3(-18.1, 0, -2.36))

	# The east court opens southwards under a canopy of copper leaves.
	_tree(Vector3(19.05, 0, -6.37), 0.94)
	_tree(Vector3(25.57, 0, -6.45), 1.13)
	_tree(Vector3(28.76, 0, -3.51), 0.89)
	_tree(Vector3(28.98, 0, 1.78), 0.74, false)
	_tower(Vector3(22.84, 0, -6.28), 1.35)
	_lamp(Vector3(26.77, 0, 5.34))
	_lamp(Vector3(18.42, 0, 0.72))

	_landing(-6.5, 0, -1)
	_landing(-16.5, 0, 1)
	_landing(6.5, 1.6, 1)
	_landing(16.5, -1.6, -1)


func _landing(x: float, z: float, side: int) -> void:
	_arrow(Vector3(x - side * 0.96, 0.03, z), Vector3.RIGHT * side)


func _court(x: float, depth: float, profile: Array, tint: Color, petals: int, curl: float) -> void:
	var rim := Shore.trace(profile)
	if x == 0:
		for normal in [Vector2.UP,Vector2.DOWN]:
			Shore.stitch(rim,normal*depth,normal,global_position)
	_solid(rim, 0)
	var bed := _prepare_bed(rim, Vector2(x, 0), 0, true)
	_bell_paving(rim, x, depth, tint)
	bed.call()
	_banks(rim, x)
	var foot := Vector3(x, 0, -1)
	_contact(foot, 1.36)
	for i in petals:
		var angle := TAU * (i + 0.24) / petals + rng.randf_range(-0.09, 0.09)
		var ray := Vector3(cos(angle), 0, sin(angle))
		_inlay(foot, ray, tint, curl, 0.27 + 0.91 / petals)
		# Low blossoms in the pockets between the tesserae.
		var gap := ray.rotated(UP, PI / petals)
		if gap.z < 0.72:
			garden.patch(foot + gap * 0.83, rng.randf_range(0.35, 0.54), true)


func _bell_paving(rim: PackedVector2Array, x: float, depth: float, tint: Color) -> void:
	var pins: Array[Vector2] = []
	const COLS := 11
	var rows := roundi(depth * 1.7)
	for row in rows:
		for col in COLS:
			var px := x - 6.5 + (col + rng.randf_range(0.17, 0.83)) * 13.0 / COLS
			var pz := -depth + (row + rng.randf_range(0.18, 0.82)) * 2.0 * depth / rows
			var pin := Vector2(px, pz)
			pins.append(pin)
	var nearby: Array[Vector2] = []
	for i in pins.size():
		if i % COLS == 0:
			nearby = _paving_rows(pins, i, COLS, 2.0 * depth / rows)
		var pin := pins[i]
		var radius := pin.distance_to(Vector2(x, -1))
		var edge := Shore.distance_to_edge(pin, rim)
		var col := _pick(STONE).lerp(tint, 0.18 + 0.27 * (1.0 - smoothstep(1.5, 4.7, radius)))
		if edge < rng.randf_range(0.67, 1.75) and not _threshold(pin):
			col = _pick(MOSS).lerp(tint, 0.18)
		for tile in _slabs(rim, pin, nearby):
			_flag(tile, 0, col)


# Veined shards of coloured stone. The taper and sweep differ between the
# three bells. The gilding breaks short of each tip, never forming a ring.
func _inlay(foot: Vector3, ray: Vector3, tint: Color, curl: float, breadth: float) -> void:
	var side := ray.cross(UP)
	var reach := rng.randf_range(1.58, 2.02)
	var mid := foot + ray * 0.66 + UP * 0.012
	var rim := Vector3.ZERO
	var vein := Vector3.ZERO
	for i in range(1, 9):
		var t := i / 8.0
		var arc := sin(t * PI) if i < 8 else 0.0
		var tip := foot + ray * (0.66 + reach * t) + side * curl * arc + UP * 0.012
		var flare := side * breadth * arc * (0.63 + 0.73 * t)
		var seam := side * arc * 0.031
		var shade := tint.lerp(Color("d2c19e"), 0.49 * t)
		if i < 8:
			_tri(mid - rim, tip - flare, tip, shade.darkened(0.21))
			_tri(mid, tip, tip + flare, shade)
		if i > 1:
			_tri(mid - rim, tip, mid, shade.darkened(0.21))
			_tri(mid, tip + flare, mid + rim, shade)
		if i < 7:
			var lift := UP * 0.009
			_tri(mid - vein + lift, tip - seam + lift, tip + seam + lift, Color("dba660"), true)
			if i > 1:
				_tri(mid - vein + lift, tip + seam + lift, mid + vein + lift, Color("dba660"), true)
		mid = tip
		rim = flare
		vein = seam
	var bud := mid + ray * 0.16
	_quad(mid, bud - side * 0.062, bud + ray * 0.12, bud + side * 0.062, Color("ffda8a"), true)


func _threshold(p: Vector2) -> bool:
	if absf(p.x) < 2.12 and absf(p.y) > 6.7:
		return true
	if absf(p.x + 6.5) < 1.8 or absf(p.x + 16.5) < 1.8:
		return absf(p.y) < 1.84
	if absf(p.x - 6.5) < 1.8:
		return absf(p.y - 1.6) < 1.84
	return absf(p.x - 16.5) < 1.8 and absf(p.y + 1.6) < 1.84


func _banks(rim: PackedVector2Array, x: float) -> void:
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		var out := (b - a).normalized().orthogonal()
		var count := ceili(a.distance_to(b) / 0.79)
		for j in count:
			var edge := a.lerp(b, (j + rng.randf_range(0.27, 0.73)) / count)
			var root := _at(edge - out * rng.randf_range(0.09, 0.39), 0)
			_outcrop(root - UP * 0.14, rng.randf_range(0.5, 0.81), rng.randf_range(3.5, 7.92),
					_pick(ROCK), false, Vector3(x, 0, 0))
			if _threshold(edge):
				continue
			if rng.randf() < 0.58:
				_edging.append(_trail.bind(_at(edge + out * 0.09, -0.04), rng.randf_range(0.68, 2.42)))
			var size := rng.randf_range(0.57, 1.39)
			if rng.randf() < 0.44:
				_edging.append(_cushion.bind(root, 0.29 * size, 0.078 * size, _pick(MOSS)))
			_edging.append(_tuft.bind(root, size, rng.randf() < 0.48))
