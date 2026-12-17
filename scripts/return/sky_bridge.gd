extends Node3D
## Cut the entire span into irregular stones. Each seats on its own temporary
## surface before the completed path takes over as a single continuous floor.

const Shore = preload("res://scripts/return/shoreline.gd")
const WIDTH := 2.0 * Shore.HALF_WIDTH
const EDGE_STEPS := 5
const ORIGIN_OFFSET := 0.16

var ready_to_cross := false
var span := 0.0
var _winding := false
var _bow := 0.0
var _sway := 0.0
var _elapsed := -1.0
var _reverse := false
var _floor := StaticBody3D.new()
var _partial: StaticBody3D
var _courses: Array[Course] = []
var _seated := 0
var _distant := false
var _seed: int


# Use the islands' own cut stone, fireflies and hanging plants, without building
# a second sky, water surface or physics body for each moving piece.
class Course extends "res://scripts/return/islands.gd":
	var rest: Vector3
	var delay: float
	var duration: float
	var lean: Vector3
	var drift: Vector3
	var crest: float
	var lift_curve: float
	var hover: float
	var seated := false
	var wake: MeshInstance3D

	func lay(deck: PackedVector2Array, course_seed: int, side: int, lit: bool, pace: Callable) -> void:
		motes.free()
		add_child(garden)
		rng.seed = course_seed
		cut.seed = course_seed + 37
		var bed := _prepare_bed(deck, Vector2.ZERO, 0, false)
		bank_rims.append(deck)
		# The footprint already forms one boulder. Just a few smaller flags
		# break up its top, aligned independently of the direction of travel.
		var dir := Vector2.from_angle(rng.randf_range(0,PI))
		var pins: Array[Vector2] = [-dir*0.43,dir*0.43]
		if rng.randf() < 0.30:
			pins.append(dir.orthogonal()*0.72)
		for pin in pins:
			if pace.is_valid():
				await pace.call()
			var tint := _pick(STONE).lerp(Color("87928f"),0.26)
			for tile in _slabs(deck,pin,pins):
				_flag(tile,0.0,tint)
		# The region owns the deadline, including while a stone is still hidden.
		if pace.is_valid():
			await pace.call()
		var root := _seat(Vector3(side * 1.12,0,rng.randf_range(-0.25,0.25)),0.43 if lit else 0.13)
		if lit:
			contact_map = Image.create(LIGHT_RES,LIGHT_RES,false,Image.FORMAT_RG8)
			_lamp(root)
		elif rng.randf() < 0.45 and Geometry2D.is_point_in_polygon(Vector2(root.x,root.z),deck):
			_outcrop(root,rng.randf_range(0.13,0.24),0.075,_pick(MOSS),true)
			garden.patch(root + UP * 0.04,rng.randf_range(0.51,0.83),rng.randf() < 0.42)
			garden.vine(root + Vector3(side*0.18,-0.05,0),rng.randf_range(0.68,1.54))
		if pace.is_valid():
			await pace.call()
		bed.call()
		_finish(geo, false)
		if lit:
			if pace.is_valid():
				await pace.call()
			stone.set_shader_parameter("light_origin", LIGHT_ORIGIN)
			stone.set_shader_parameter("light_size", LIGHT_SIZE)
			stone.set_shader_parameter("contacts", ImageTexture.create_from_image(contact_map))
		contact_map = null
		await garden.finish(pace)

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			clock = sky_source.clock if sky_source else clock+delta
			stone.set_shader_parameter("wind", clock)
			if masonry.has(&"chips"):
				masonry[&"chips"].set_shader_parameter("wind",clock)


# Cut the end course against slanted approaches and the round court.
func _fit(deck: PackedVector2Array, shore: Node3D, at_start: bool, edge: int) -> PackedVector2Array:
	var test := deck.duplicate()
	for j in [edge,edge+1]:
		test[j].y += 2.8 if at_start else -2.8
	for rim: PackedVector2Array in shore.bank_rims:
		var bank := PackedVector2Array()
		for q in rim:
			var pos := to_local(shore.to_global(Vector3(q.x,0,q.y)))
			bank.append(Vector2(pos.x,pos.z))
		if Geometry2D.is_point_in_polygon(test[edge],bank) and Geometry2D.is_point_in_polygon(test[edge+1],bank):
			var pieces := Geometry2D.clip_polygons(test,bank)
			if pieces.size() == 1 and pieces[0].size() >= 3:
				return pieces[0]
	return deck


# Local negative Z points towards the other bank. The same curved axis is
# used to place the joints, the wear along both sides and the centre stones.
func axis(t: float) -> float:
	return sin(PI*t) * (_bow + _sway*cos(PI*t))


# Preserve a straight central strip for players running between checkpoints.
func _width(t: float, side: int, width: float) -> float:
	return width if _winding else maxf(width, 0.75-axis(t)*side)


func _joint(t: float, rng: RandomNumberGenerator, clip_bank := false) -> PackedVector2Array:
	var p := Vector2(axis(t), -ORIGIN_OFFSET - t*span)
	var right := Vector2.RIGHT * (WIDTH * 0.5)
	if t <= 0.0 or t >= 1.0:
		if clip_bank:
			return PackedVector2Array([p-right,p+right])
		var world := to_global(Vector3(0,0,p.y))
		var cut := Shore.joint(Vector2(world.x,world.z))
		if t >= 1.0:
			cut.reverse()
		for i in cut.size():
			cut[i] = p+cut[i]*(Vector2(1,-1) if t <= 0.0 else Vector2(-1,1))
		return cut
	var skew := rng.randf_range(-0.32,0.32) * minf(1.0,span/8.0)
	var a := p + Vector2(-_width(t,-1,rng.randf_range(1.55,1.96)),skew)
	var b := p + Vector2(_width(t,1,rng.randf_range(1.57,1.94)),-skew)
	return PackedVector2Array([a,b])


# Give a broken stone a shoulder, a small missing flake and a second facet.
# Both sides have independent wear. Keep a clear 2.8 m walking lane.
func _edge(a: Vector2, b: Vector2, side: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	var split := rng.randf_range(0.31,0.72)
	var shoulder := rng.randf_range(1.75,2.04)
	var worn := rng.randf_range(1.48,1.58) if rng.randf() < 0.64 else shoulder-0.09
	for part in [Vector2(split-0.18,shoulder),Vector2(split,worn),
			Vector2(split+0.12,lerpf(worn,shoulder,0.32)),Vector2(split+0.23,rng.randf_range(1.68,1.93))]:
		var z := lerpf(a.y,b.y,part.x)
		var t := (-z-ORIGIN_OFFSET)/span
		points.append(Vector2(axis(t)+_width(t,side,part.y)*side,z))
	return points


func build(center_x: float, south_z: float, north_z: float, height: float, shore: Node3D = null,
		bend_side := 0, pace := Callable(), winding := false) -> void:
	position = Vector3(center_x, height, south_z + ORIGIN_OFFSET)
	_floor.collision_layer = 0
	_floor.collision_mask = 0
	add_child(_floor)
	var rng := RandomNumberGenerator.new()
	# Several bridges have identical local transforms under different pivots.
	_seed = hash(global_position.snapped(Vector3.ONE*0.01))
	rng.seed = _seed
	span = south_z - north_z
	var strength := clampf(span/9.0,0.54,1.15)
	var direction := bend_side if bend_side else (1 if rng.randi()%2 else -1)
	_bow = direction*rng.randf_range(0.82,1.19)*strength
	_sway = rng.randf_range(-0.82,0.82)*strength
	_winding = winding
	if winding:
		_bow = direction * 2.45
		_sway = -1.26
	var diagonal := absf(global_basis.z.x)>0.01 and absf(global_basis.z.z)>0.01
	var near := _joint(0.0,rng,diagonal)
	var right := PackedVector2Array()
	var left := PackedVector2Array()
	var start := near.duplicate()
	for i in EDGE_STEPS:
		var end := (i+1+rng.randf_range(-0.11,0.11))/EDGE_STEPS if i < EDGE_STEPS-1 else 1.0
		var far := _joint(end,rng,shore != null)
		left.append(near[0])
		left.append_array(_edge(near[0],far[0],-1,rng))
		right.append(near[-1])
		var edge := _edge(far[-1],near[-1],1,rng)
		edge.reverse()
		right.append_array(edge)
		near = far
	# Trace the chipped perimeter once. Only the two tips of the slanted
	# causeway and the round court need clipping against the adjacent bank.
	var outline := near.duplicate()
	right.reverse()
	outline.append_array(right)
	var heel := outline.size()-1
	start.reverse()
	outline.append_array(start.slice(1,start.size()-1))
	outline.append_array(left)
	if shore:
		if diagonal:
			if shore._chips:
				shore._chips.channel(shore.to_local(global_position),shore.to_local(to_global(Vector3.FORWARD*span)))
			outline = _fit(outline,shore,true,heel)
			# Clipping can rotate the start of the polygon.
			for j in outline.size():
				if outline[j].distance_squared_to(near[0]) < 0.00001:
					outline = outline.slice(j) + outline.slice(0,j)
					break
		outline = _fit(outline,shore,false,0)
	_floor.add_child(Course.floor_shape(outline,0.0,0.6))
	await _quarry(outline,rng,pace)


func _quarry(outline: PackedVector2Array, rng: RandomNumberGenerator, pace: Callable) -> void:
	# Two displaced chains of sites, with different spacing and widths.
	# Bisect against every neighbour, including across the bend. The result
	# has Y junctions and no transverse joints spanning the entire bridge.
	var pins: Array[Vector2] = []
	var sides: Array[int] = []
	var count := maxi(3,roundi(span / 1.97))
	var first := 1 if rng.randi()%2 else -1
	var lights: Array[int] = []
	for side: int in [first,-first]:
		var steps := count if side == first else count + rng.randi_range(0,1)
		if side == first or (span >= 6.0 and rng.randf() < 0.52):
			var pick := rng.randi_range(1,steps-2)
			if side != first:
				pick = steps-2 if lights[0] < count/2.0 else 1
			lights.append(pins.size()+pick)
		for i in steps:
			var t := (i + rng.randf_range(0.27,0.73))/steps
			var x := axis(t)+side*rng.randf_range(0.59,1.13)
			pins.append(Vector2(x,-ORIGIN_OFFSET-span*t))
			sides.append(side)
	var bounds := PackedVector2Array([Vector2(-6,-span-4), Vector2(6,-span-4),
		Vector2(6,4), Vector2(-6,4)])
	for i in pins.size():
		if pace.is_valid():
			await pace.call()
		var piece := Course.new()
		var pin := pins[i]
		var cell := piece._cell(bounds,pin,pins,INF)
		var cuts := Geometry2D.intersect_polygons(cell,outline)
		assert(cuts.size() == 1, "Broken stone at %s / %s" % [global_position,pin])
		var deck := cuts[0]
		for j in deck.size():
			deck[j] -= pin
		piece.rest = Vector3(pin.x,0,pin.y)
		piece.position = piece.rest
		piece.hide()
		add_child(piece)
		await piece.lay(deck,rng.randi(),sides[i],lights.has(i),pace)
		_courses.append(piece)
	# Each cluster stays hidden until its own stone rises, even when
	# building from the other bank. Favour the near side in the camera.
	var groups := 1 if span < 9.99 else (3 if span > 14.0 else 2)
	var front := signf(global_basis.x.z)
	for i in groups:
		if pace.is_valid():
			await pace.call()
		var side := front if absf(front) > 0.0 else float(first)*(-1.0 if i%2 else 1.0)
		var t := (i+rng.randf_range(0.34,0.66))/groups
		var origin := Vector3(axis(t)+side*rng.randf_range(2.78,3.29),0,-ORIGIN_OFFSET-span*t)
		var source := _courses[0]
		for part in _courses:
			if part.rest.distance_squared_to(origin) < source.rest.distance_squared_to(origin):
				source = part
		var offset := origin-source.rest
		var chips := Course.Chips.new()
		chips.fringe(Vector2(offset.x,offset.z),Vector2.RIGHT*side,0,rng.randi(),Course.ROCK)
		await chips.finish(source,Course.ROCK,[],pace)


func activate(reverse := false) -> void:
	if _elapsed >= 0.0:
		return
	_reverse = reverse
	_elapsed = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 37
	var travel := clampf(0.83+0.078*span,1.16,1.88)
	# A wave from the opened end, with overlapping starts, occasional
	# overtaking and a longer suspension for some of the heavier stones.
	for piece in _courses:
		var t := (-piece.rest.z-ORIGIN_OFFSET)/span
		var distance := 1.0-t if reverse else t
		var side := signf(piece.rest.x-axis(t))
		piece.delay = maxf(0.0,(distance-0.13)*travel+rng.randf_range(-0.14,0.24))
		piece.duration = rng.randf_range(0.95,1.37) - 0.17*(1.0-smoothstep(0.08,0.48,distance))
		piece.lean = Vector3(rng.randf_range(-0.32,0.24),rng.randf_range(-0.38,0.38),
			side*rng.randf_range(0.16,0.46))
		piece.drift = Vector3(side*rng.randf_range(0.38,1.26),0,rng.randf_range(-0.46,0.46))
		piece.crest = rng.randf_range(0.085,0.27)
		piece.lift_curve = rng.randf_range(1.32,2.52)
		piece.hover = rng.randf_range(0.64,0.83)


func advance(dt: float, rider: CharacterBody3D = null) -> void:
	if ready_to_cross:
		# A settled bridge can have dozens of independently lit stones.
		# Leave the physical deck in place. Reconnect stone uniforms to
		# the shared sky clock well outside the orthographic view on return.
		var distant := rider != null and global_position.distance_squared_to(rider.global_position) > (span+36.0)*(span+36.0)
		if _distant != distant:
			_distant = distant
			for piece in _courses:
				if piece.sky_source:
					piece.set_process(not distant)
					piece.garden.distant_bridge = distant
		return
	if _elapsed < 0.0:
		return
	_elapsed += dt
	for piece in _courses:
		if piece.seated or _elapsed <= piece.delay:
			continue
		var rising := _elapsed < piece.delay + piece.duration
		if rising:
			_lift(piece,(_elapsed-piece.delay)/piece.duration)
			# A footfall can press a hovering stone into place, but never
			# creates a floor while the slab is tilted or below the deck.
			if not rider or piece.position.y < 0.0 or not piece.rotation.is_zero_approx():
				continue
		var catches := rider != null and _underfoot(piece,rider)
		if rising and not catches:
			continue
		piece.seated = true
		piece.transform = Transform3D(Basis.IDENTITY,piece.rest)
		piece.show()
		if catches and rider.global_position.y < piece.global_position.y:
			rider.global_position.y = piece.global_position.y + rider.safe_margin
			rider.velocity.y = maxf(rider.velocity.y,0.0)
		if piece.wake:
			piece.wake.queue_free()
		_seated += 1
		if _seated < _courses.size():
			_support(piece)
	if _seated == _courses.size():
		_partial.collision_layer = 0
		_partial.queue_free()
		_floor.collision_layer = 1
		ready_to_cross = true


func _underfoot(piece: Course, rider: CharacterBody3D) -> bool:
	# A new one-sided floor cannot resolve a cylinder already straddling
	# its plane. Resolve only that overlap, before enabling the surface.
	var local := to_local(rider.global_position) - piece.rest
	if local.y > rider.safe_margin*2:
		return false
	var shape := rider.shape_owner_get_shape(rider.get_shape_owners()[0],0) as CylinderShape3D
	if not shape or local.y <= -shape.height:
		return false
	var foot := Vector2(local.x,local.z)
	var rim := piece.bank_rims[0]
	return Geometry2D.is_point_in_polygon(foot,rim) or Shore.distance_to_edge(foot,rim)<shape.radius


func _support(piece: Node3D) -> void:
	# Only landed stones carry the player. Omit temporary internal walls.
	if not _partial:
		_partial = StaticBody3D.new()
		_partial.collision_mask = 0
		add_child(_partial)
	var top := Course.floor_shape(piece.bank_rims[0],0.0,0.0)
	top.position = piece.position
	_partial.add_child(top)


func _lift(piece: Course, t: float) -> void:
	# Arc out of the mist, turn in towards the joint, then hover and drop.
	# Lateral motion stops below the deck, before a neighbour can be seated.
	var up := minf(1.0,t/piece.hover)
	var lift := pow(1.0-up,piece.lift_curve)
	var settle := smoothstep(piece.hover,1.0,t)
	var bend := 1.0-smoothstep(0.06,0.85,up)
	var depth := maxf(0.0,1.0-up/0.61)
	piece.position = piece.rest + piece.drift*bend
	piece.position.y = piece.crest*(1.0-settle) - 5.4*lift - 10.0*depth*depth*depth
	piece.rotation = piece.lean*bend
	piece.show()
	if not piece.wake:
		piece.wake = MeshInstance3D.new()
		var sparks := QuadMesh.new()
		sparks.size = Vector2(2.6,3.8)
		var light := ShaderMaterial.new()
		light.shader = preload("res://shaders/return/bridge_wake.gdshader")
		light.set_shader_parameter("seed_phase",piece.rest.x*17.0+piece.rest.z)
		sparks.material = light
		piece.wake.mesh = sparks
		piece.wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.add_child(piece.wake)
	piece.wake.mesh.material.set_shader_parameter("progress",t)
