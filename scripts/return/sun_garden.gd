extends "res://scripts/return/islands.gd"
## The crossing lanes and the mirror beams share the centre of six banks.

const Dial = preload("res://scripts/return/sun_dial.gd")
const PERCH_HEIGHT := 1.42
const SIDE_BUD := Vector3(19.4,0,-24.5)
var _banks: Array[Vector3] = []


func _first_garden() -> void:
	spring_sites = []
	tapered = true
	light_corner = Vector2(-22, -61)
	light_span = 73.0
	garden.streaming = true
	_terrace(Vector2.ZERO, Vector2(8, 8), Color("d4a972"), "NES", Vector4i(9,3,2,6))
	_finish_bank()
	_terrace(Vector2(25, 0), Vector2(9, 9), Color("639b8d"), "nsW", Vector4i(1,0,7,9), "N")
	_finish_bank()
	_terrace(Vector2(25, -25), Vector2(7, 7), Color("699cbd"), "nsW", Vector4i(9,5,8,2), "SW")
	_finish_bank()
	_terrace(Vector2(25, -48), Vector2(10, 9), Color("c48c6a"), "sW", Vector4i(9,6,1,7))
	_finish_bank()
	_terrace(Vector2(0, -48), Vector2(8, 8), Color("debd82"), "NES", Vector4i(6,5,3,9))
	_finish_bank()
	_moth_bank()
	_finish_bank()


	for layout in Dial.LAYOUTS:
		_contact(layout.source, 1.04, true)
		for at in layout.mirrors + layout.flowers:
			_contact(at, 1.04)

	# A pair of maples lean out over the arrival bank.
	_tree(Vector3(-5.38, 0, -7.09), 1.02)
	_tree(Vector3(-7.09, 0, -4.89), 0.69)
	_tower(Vector3(5.43, 0, -5.97), 1.33)
	_lamp(Vector3(-4.83, 0, 6.72))
	_lamp(Vector3(6.39, 0, 2.05))
	_tuft(Vector3(5.79, 0, 0.37), 0.64, false)
	_tuft(Vector3(6.38, 0, 0.62), 0.86, true)
	_tuft(Vector3(6.63, 0, 1.18), 0.71, false)

	# The broken colonnade recedes into the green grove.
	_tree(Vector3(30.42, 0, -8.13), 1.11, false)
	_tree(Vector3(32.96, 0, -5.84), 0.79, false)
	_tower(Vector3(18.86, 0, -6.43), 2.17)
	_tower(Vector3(17.25, 0, -4.95), 1.13)
	_tower(Vector3(17.02, 0, 5.57), 0.52)
	_lamp(Vector3(30.15, 0, 7.33))

	# A low, open bank. The blue flowers across the gap echo the hidden tree.
	_contact(SIDE_BUD,0.98)
	_tuft(SIDE_BUD+Vector3(-0.49,0,-0.5),0.56,false)
	_tuft(SIDE_BUD+Vector3(-0.72,0,-0.27),0.34,true)
	_tree(Vector3(30.43, 0, -30.58), 0.87, false)
	_tower(Vector3(20.05, 0, -29.94), 0.71)
	_bellflowers(Vector3(19.73, 0, -19.64))
	_bellflowers(Vector3(19.11, 0, -20.33))

	# An old solar instrument stands high above the eastern cliff.
	_tree(Vector3(17.64, 0, -54.21), 1.16)
	_tree(Vector3(16.12, 0, -52.72), 0.76, false)
	_sun_dial(Vector3(33.18, 0, -54.61))
	_tower(Vector3(33.97, 0, -52.8), 0.89)
	_tower(Vector3(32.08, 0, -40.05), 1.24)
	_lamp(Vector3(18.89, 0, -41.97))

	_arch(Vector3(0, 0, -53.9))
	_tree(Vector3(-5.08, 0, -55.34), 1.1, false)
	_tree(Vector3(-7.25, 0, -53.32), 0.77)
	_tree(Vector3(4.82, 0, -54.64), 1.02)
	_lamp(Vector3(6.7, 0, -52.83))
	_lamp(Vector3(-5.61, 0, -41.78))

	await _flowering_tree(Vector3(-3.53, PERCH_HEIGHT, -27.91))
	_bellflowers(Vector3(4.97, 0, -29.86))
	_bellflowers(Vector3(-4.76, 0, -18.32))
	# Blue flowers trail up to the tree. Leave the stone below the moth clear.
	for point in [Vector2(-4.61,-23.54), Vector2(-4.38,-24.6), Vector2(-3.89,-25.12),
			Vector2(-3.01,-25.29), Vector2(-2.22,-26.43)]:
		_bellflowers(_at(point, PERCH_HEIGHT))

	# Gold along the sunlit cracks, cooler sprays near the hidden perch.
	const HONEY := Color("ffbf64")
	const DEW := Color("83dded")
	_cascade(-3.42,0,1.31,0)
	_cascade(29.3,-48,1.6,2)
	_meadow(Vector2(-5.4,-5.7),Vector2(-2.2,-3.6),HONEY)
	_meadow(Vector2(-3.6,6.6),Vector2(-2.5,2.4),HONEY)
	_meadow(Vector2(5.5,3.8),Vector2(3.2,2.6),HONEY)
	_meadow(Vector2(30.8,-6.8),Vector2(30.2,-2.8),DEW)
	_meadow(Vector2(19.2,-3.9),Vector2(22.8,-1.7),DEW)
	_meadow(Vector2(31.3,4.7),Vector2(30.4,1.9),HONEY)
	_meadow(Vector2(21.3,6.8),Vector2(24.2,5.8),HONEY)
	_meadow(Vector2(29.2,-29.4),Vector2(27.1,-27.1),DEW)
	_meadow(Vector2(21.1,-20.4),Vector2(22.4,-22.3),DEW)
	_meadow(Vector2(5.2,-28.5),Vector2(3.1,-26.5),DEW)
	_meadow(Vector2(2.9,-19.9),Vector2(4.2,-22.7),DEW)
	_meadow(Vector2(27.7,-41.0),Vector2(30.8,-45.7),HONEY)
	_meadow(Vector2(18.9,-42.8),Vector2(22.4,-45.2),HONEY)
	_meadow(Vector2(25.8,-54.1),Vector2(22.8,-51.8),HONEY)
	_meadow(Vector2(-5.2,-51.4),Vector2(-3.4,-47.3),HONEY)
	_meadow(Vector2(4.2,-42.2),Vector2(2.8,-45.3),DEW)


func _finish_bank() -> void:
	_finish(geo, false)
	await _pace()


func _moth_bank() -> void:
	# The north and south landings share a low path for the family. The
	# fractured west side of this same island carries the flowering tree.
	var center := Vector2(0, -24)
	var half := Vector2(6, 7)
	var rim := Shore.bank(center, half, "NES", Vector4i(1,3,6,2), "", global_position)
	var ridge := Shore.trace([
		-8,-33, -2.94,-33, -2.62,-29.3, -1.96,-28.55, -2.11,-27.72,
		-1.54,-26.8, -1.93,-26.17, -1.85,-25.44, -1.57,-25.06, -1.73,-24.42,
		-1.68,-23.56, -2.29,-22.84, -2.83,-22.96, -3.76,-22.39,
		-4.39,-22.63, -5.23,-21.95, -8,-22.24])
	var high := Geometry2D.intersect_polygons(rim, ridge)[0]
	_solid(rim, 0)
	var bed := _prepare_bed(rim, center, 0, true)
	_paving(Geometry2D.clip_polygons(rim, ridge)[0], center, half, Color("8a81b8"))
	_stone_floor(high, PERCH_HEIGHT, "Perch")
	garden.leaves.bed(high, Vector2(-3.64,-25.4), PERCH_HEIGHT)
	_paving(high, Vector2(-4,-26.5), Vector2(3.2,5.1), Color("89bfa6"), PERCH_HEIGHT)
	bed.call()
	_rock_face(high)
	for i in rim.size():
		_cliff(rim[i - 1], rim[i], center, ridge)
	for point in [Vector2(-2,-27.2), Vector2(-2.28,-25.52), Vector2(-2.51,-23.31),
			Vector2(-3.83,-23.11), Vector2(-4.33,-23.19)]:
		var lip := _at(point, PERCH_HEIGHT)
		_cushion(lip, 0.41, 0.085, _pick(MOSS))
		_tuft(lip, 0.86, true)
	for point in [Vector2(-1.62,-25.71), Vector2(-2.77,-22.61), Vector2(-3.24,-22.36),
			Vector2(-4.83,-21.95), Vector2(-5.09,-21.47)]:
		var size := 0.85 + 0.3 * sin(point.x * 6.5)
		_cushion(_at(point, 0), 0.44 * size, 0.09, _pick(MOSS))
		_tuft(_at(point, 0.04), size, false)
	garden.vine(Vector3(-3.74, PERCH_HEIGHT-0.032, -22.38), 1.08)
	garden.vine(Vector3(-4.83, PERCH_HEIGHT-0.044, -22.25), 0.72)


func _rock_face(rim: PackedVector2Array) -> void:
	# Keep the bright upper lip tied to the collider. Below it, break the
	# face into sloping facets that flare into the lower path at the foot.
	var mortar := Geometry2D.triangulate_polygon(rim)
	var lip := PackedVector3Array()
	var seam := PackedVector3Array()
	var foot := PackedVector3Array()
	for i in rim.size():
		var p := rim[i]
		var outward := (rim[(i+1)%rim.size()]-rim[i-1]).normalized().orthogonal()
		lip.append(_at(p, PERCH_HEIGHT-0.034))
		seam.append(_at(p+outward*cut.randf_range(-0.09,0.12), cut.randf_range(0.52,1.19)))
		foot.append(_at(p+outward*cut.randf_range(0.04,0.19), -0.12))
	for i in range(0,mortar.size(),3):
		_tri(lip[mortar[i]], lip[mortar[i+1]], lip[mortar[i+2]], Color("657876"))
	for i in lip.size():
		var tint := _pick(STONE).lerp(Color("c2d8ca"), 0.77)
		_quad(lip[i-1], seam[i-1], seam[i], lip[i], tint.lightened(0.13))
		_tri(seam[i-1], foot[i-1], seam[i], tint)
		_tri(foot[i-1], foot[i], seam[i], tint.lerp(Color("99b8a6"), 0.32))


func _terrace(center: Vector2, half: Vector2, tint: Color, docks: String,
		arcs: Vector4i, ferry_side := "") -> void:
	var rim := Shore.bank(center, half, docks, arcs, ferry_side, global_position)
	_solid(rim, 0)
	var bed := _prepare_bed(rim, center, 0, true)
	await _paving(rim, center, half, tint)
	bed.call()
	for i in rim.size():
		await _pace()
		_cliff(rim[i - 1], rim[i], center)


func _paving(rim: PackedVector2Array, center: Vector2, half: Vector2, tint: Color, y := 0.0) -> void:
	var pins: Array[Vector2] = []
	var cols := roundi(half.x * 1.49)
	var rows := roundi(half.y * 1.6)
	for row in rows:
		for col in cols:
			var u := (col + rng.randf_range(0.14, 0.86)) / cols
			var v := (row + rng.randf_range(0.16, 0.84)) / rows
			pins.append(center - half + half * Vector2(u, v) * 2.0)
	var nearby: Array[Vector2] = []
	for i in pins.size():
		await _pace()
		if i % cols == 0:
			nearby = _paving_rows(pins, i, cols, 2.0 * half.y / rows)
		var pin := pins[i]
		var offset := (pin - center).abs()
		var lane := minf(offset.x, offset.y)
		var edge := Shore.distance_to_edge(pin, rim)
		var hue := _pick(STONE).lerp(tint, 0.19 + smoothstep(1.2, 5.7, lane) * 0.29)
		if lane > rng.randf_range(3.6, 4.5) and edge < rng.randf_range(0.7, 2.33):
			hue = _pick(MOSS).lerp(tint, 0.18)
		for tile in _slabs(rim, pin, nearby):
			_flag(tile, y, hue)


func _cliff(a: Vector2, b: Vector2, center: Vector2, ridge := PackedVector2Array(), y := 0.0) -> void:
	var outward := (b - a).normalized().orthogonal()
	var count := ceili(a.distance_to(b) / 0.91)
	for i in count:
		var edge := a.lerp(b, (i + rng.randf_range(0.21, 0.79)) / count)
		var at := edge - outward * 0.16
		var raised := not ridge.is_empty() and Geometry2D.is_point_in_polygon(at, ridge)
		var p := _at(at, PERCH_HEIGHT if raised else y)
		_outcrop(_at(at, y - 0.16), rng.randf_range(0.48, 0.93), rng.randf_range(3.8, 8.3),
			_pick(ROCK), false, _at(center, y))
		if rng.randf() < 0.34:
			_edging.append(_trail.bind(_at(edge + outward * 0.08, p.y-0.07), rng.randf_range(0.8, 3.4)))
		if minf(absf(p.x - center.x), absf(p.z - center.y)) < 2.95:
			continue
		_banks.append(p)
		_edging.append(_cushion.bind(p, rng.randf_range(0.25, 0.44), rng.randf_range(0.044, 0.106), _pick(MOSS)))
		_edging.append(_tuft.bind(p + UP * 0.024, rng.randf_range(0.72, 1.25), rng.randf() < 0.52))


func _seeds() -> void:
	# Reuse the shared drift animation, scattering the same number of motes
	# over the planted corners of all six islands instead of the entrance.
	super._seeds()
	var batch := motes.multimesh
	for i in batch.instance_count:
		var pose := batch.get_instance_transform(i)
		pose.origin = _banks[rng.randi() % _banks.size()] + Vector3(
			rng.randf_range(-1.6, 1.6), rng.randf_range(-1.1, 4.7), rng.randf_range(-1.6, 1.6))
		batch.set_instance_transform(i, pose)
	_banks.clear()


func _bellflowers(p: Vector3) -> void:
	p = _seat(p, 0.53)
	garden.patch(p, 1.3, false)
	for i in 7:
		var radial := Vector3.RIGHT.rotated(UP, i * 2.4)
		var tip := p + radial * rng.randf_range(0.08, 0.38) + UP * rng.randf_range(0.37, 0.68)
		garden._tube([p, p.lerp(tip, 0.61) + UP * 0.08, tip], [0.018, 0.014, 0.009],
			1.0, 4, Color("153343"), Color("81cbaa"))
		garden._bloom(tip, rng.randf_range(0.076, 0.14), Color("85dcff"))
	halo(p + UP * 0.51, Color(0.21, 0.68, 1, 0.36), 1.5)


func _flowering_tree(p: Vector3) -> void:
	await _tree(p, 1.31, false)
	# The gardener varies the handedness and yaw of each tree. Bind the flower
	# stems to this tree's forks in that same space, then let gravity pull down.
	var anchors := [Vector3(-1.71, 2.04, 0.28), Vector3(1.56, 2.94, -0.15),
		Vector3(0.48, 2.96, 0.86), Vector3(-0.65, 4.08, -0.28)]
	for anchor: Vector3 in anchors:
		await _pace()
		var start: Vector3 = garden._tree_space * anchor
		garden.hanging(start)
		for i in 5:
			var arc := Vector3((i - 2) * 0.28, 0.11, rng.randf_range(0.05, 0.51))
			var end := start + arc - UP * rng.randf_range(0.78, 1.72)
			var path: Array[Vector3] = [start, start + arc]
			var widths: Array[float] = [0.034, 0.024]
			for j in range(1, 9):
				var bud := (start + arc).lerp(end, j / 8.0)
				bud.x += sin(i + j * 0.83) * 0.074
				path.append(bud)
				widths.append(0.019 - j * 0.0016)
				var hue := Color("78bcfc").lerp(Color("b7f9ff"), rng.randf())
				garden._bloom(bud, rng.randf_range(0.09, 0.16) * (1.15 - j * 0.072), hue)
			garden._tube(path, widths, 1.0, 4, Color("183052"), Color("8bbabb"))
		halo(start + Vector3(0, -0.48, 0.54), Color(0.2, 0.55, 1, 0.42), 2.48)
	_bellflowers(p + Vector3(0.32, 0, 0.61))


func _sun_dial(p: Vector3) -> void:
	_tower(p, 1.87, true)
	var tilt := Vector3(0, 0.88, -0.47).normalized()
	var hub := p + UP * 2.11 + tilt * 1.4
	var depth := tilt.cross(Vector3.RIGHT) * 0.16
	# The arc seats in the column cap. A section at the top has broken away.
	for i in range(17, 56):
		var a := i * TAU / 48.0
		var b := (i + 1) * TAU / 48.0
		var u := Vector3.RIGHT * cos(a) + tilt * sin(a)
		var v := Vector3.RIGHT * cos(b) + tilt * sin(b)
		var metal := Color("775133").lerp(Color("cc9250"), rng.randf())
		var inner_a := hub + u * 1.22
		var inner_b := hub + v * 1.22
		var outer_a := hub + u * 1.52
		var outer_b := hub + v * 1.52
		_quad(hub + u * 1.26, hub + v * 1.26, outer_b, outer_a, metal)
		_quad(inner_a, inner_b, hub + v * 1.26, hub + u * 1.26, Color("fbd07c"), true)
		_quad(outer_a, outer_b, outer_b + depth, outer_a + depth, metal.lightened(0.18))
		_quad(inner_b, inner_a, inner_a + depth, inner_b + depth, metal.darkened(0.32))
		_quad(inner_a + depth, outer_a + depth, outer_b + depth, inner_b + depth, metal)
		if i == 17:
			_quad(inner_a, outer_a, outer_a + depth, inner_a + depth, metal)
		if i == 55:
			_quad(outer_b, inner_b, inner_b + depth, outer_b + depth, metal)
		if i % 3 == 0 and i != 36:
			var ray := (u + v).normalized()
			var tip := hub + ray * (2.24 if i % 6 == 0 else 1.86) + depth * 0.5
			_tri(outer_a, outer_b, tip, metal)
			_tri(outer_a + depth, outer_a, tip, metal.darkened(0.22))
			_tri(outer_b, outer_b + depth, tip, metal.lightened(0.16))
			_tri(outer_b + depth, outer_a + depth, tip, metal)
