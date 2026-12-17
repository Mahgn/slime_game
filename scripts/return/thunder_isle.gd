extends "res://scripts/return/islands.gd"
## The old rose court. One solid floor from the first stone to the far edge.

var lookout := false

func _lighting() -> void:
	super._lighting()
	sky.set_shader_parameter("evening", 0.68)
	var env := get_world_3d().environment
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 44.0
	env.fog_light_color = Color("ac91a3")
	halo(Vector3(-7.3, 0.65, -7.5), Color(1.0, 0.62, 0.32, 0.74), 10.6)


func _first_garden() -> void:
	spring_sites = []
	tapered = true
	# Stretch the northern bank to cradle the gate. The same convex contour
	# clips the paving and the cliff, with no collision seams under the wave.
	var rim := PackedVector2Array()
	const SIDES := 36
	for i in SIDES:
		var a := TAU * (i + rng.randf_range(-0.19, 0.19)) / SIDES
		var depth := 9.18 if sin(a) < 0 else 7.72
		rim.append(Vector2(7.55 * cos(a), depth * sin(a)))
	_solid(rim,0)
	var bed := _prepare_bed(rim, Vector2.ZERO, 0, true)
	_rosette(rim)
	bed.call()
	_reserve(Vector3(0,0,7.72),1.85)
	_hanging_garden(rim)
	_contact(Vector3.ZERO, 1.66)
	if lookout:
		_tree(Vector3(4.48, 0, -6.68), 0.94, false)
	else:
		_arch(Vector3(0, 0, -6.8))
		_tree(Vector3(-3.64, 0, -7.02), 0.93)
		_tree(Vector3(3.92, 0, -6.68), 1.12, false)
	# Leave room for a full dodge around the flower and roots inside the rim.
	_tree(Vector3(-6.99, 0, -0.75), 0.82, false)
	_tree(Vector3(6.65, 0, -2.35), 0.96)
	_tower(Vector3(-5.67, 0, -4.46), 1.26)
	_tower(Vector3(6.86, 0, 1.24), 1.95)
	_tower(Vector3(-6.05, 0, 3.26), 0.77)
	_tower(Vector3(4.21, 0, 5.52), 0.54)
	_lamp(Vector3(-3.17, 0, -5.33))
	_lamp(Vector3(6.31, 0, -0.02))
	_lamp(Vector3(-3.55, 0, 6.04))
	# Stray petals under the trees, outside the rose and the helper blossoms.
	const ROSE := Color("ff9c73")
	_meadow(Vector2(-5.5,-3.4),Vector2(-2.6,-3.6),ROSE)
	_meadow(Vector2(3.1,-5.7),Vector2(4.9,-2.7),ROSE)
	_meadow(Vector2(-5.9,1.2),Vector2(-5.3,3.8),ROSE)
	_meadow(Vector2(3.5,5.1),Vector2(1.9,3.8),ROSE)


func _rosette(rim: PackedVector2Array) -> void:
	# Staggered courses of fitted slabs. A slight swirl in the colour of the
	# stone carries the shape of the flower outwards without a hard outline.
	var seeds: Array[Vector2] = [Vector2.ZERO]
	for band in range(1, 9):
		var count := roundi(TAU * band * 0.9)
		var turn := rng.randf()
		for i in count:
			var a := TAU * (i + turn + rng.randf_range(-0.14, 0.14)) / count
			seeds.append(Vector2.from_angle(a) * (band * 1.14 + rng.randf_range(-0.16, 0.16)))
	for p in seeds:
		var tile := _cell(rim, p, seeds)
		if tile.size() < 3:
			continue
		var r := p.length()
		var petal := cos(7.0 * p.angle() - r * 0.65)
		var border := 6.43 + 0.31 * petal + rng.randf_range(-0.28, 0.22)
		if p.y < -5.0 and absf(p.x) < 2.45:
			border = 8.04
		var col := _pick(STONE).lerp(Color("83838a"), 0.45)
		col = col.lerp(Color("b8a689"), 0.13 + 0.13 * petal)
		if r > border:
			col = _pick(MOSS)
		elif r > 5.24 + 0.36 * petal:
			col = col.lerp(Color("46635f"), 0.56)
		_flag(tile, 0, col)


func _hanging_garden(rim: PackedVector2Array) -> void:
	for i in rim.size():
		var start := rim[i - 1]
		var end := rim[i]
		var out := (end - start).normalized().orthogonal()
		for j in 2:
			var p := start.lerp(end, (j + rng.randf_range(0.23, 0.77)) * 0.5)
			var root := _at(p - out * 0.34, 0)
			var size := rng.randf_range(0.56, 1.42)
			_outcrop(root - UP * 0.12, rng.randf_range(0.51, 0.83), rng.randf_range(3.7, 8.4), _pick(ROCK))
			_edging.append(_tuft.bind(root, size, rng.randf() < 0.58))
			if rng.randf() < 0.59:
				_edging.append(_trail.bind(_at(p + out * 0.07, -0.05), rng.randf_range(0.56, 2.39)))
			if rng.randf() < 0.46:
				_edging.append(_cushion.bind(root, 0.31 * size, 0.088 * size, _pick(MOSS)))
			if rng.randf() < 0.28:
				# Looser clusters of fallen petals in the grass below the canopy.
				for k in rng.randi_range(4, 9):
					var leaf := root + Vector3.RIGHT.rotated(UP, rng.randf() * TAU) * rng.randf_range(0.05, 0.47)
					leaf -= _at(out, 0) * 0.41
					leaf.y = rng.randf_range(0.012, 0.032)
					var length := Vector3.RIGHT.rotated(UP, rng.randf() * TAU) * rng.randf_range(0.065, 0.13)
					var curl := length.cross(UP) * 0.36
					_quad(leaf, leaf + length + curl, leaf + length * 1.47 + UP * 0.03,
							leaf + length - curl, _pick(["f4ba6d", "ed9160", "ffd89a"]), true)
