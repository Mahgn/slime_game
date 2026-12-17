extends "res://scripts/return/creature.gd"
## The gel, face and sprout share one deforming visual frame. The root is
## always the foot of the drop, independent of the character's collider.

const GEL := preload("res://shaders/return/gel.gdshader")
# Acid, spikes, shell. The two tones ride the same moving layer of gel.
const DEPTH := [Vector3(0.15,0.55,0.22), Vector3(0.38,0.15,0.76), Vector3(0.86,0.28,0.045)]
const CREST := [Vector3(0.82,1.0,0.27), Vector3(0.91,0.66,1.0), Vector3(1.0,0.83,0.32)]
const FORK := Vector3(-0.035, 0.177, -0.02)
const CALYX := FORK + Vector3(0,0.062,0)
const ROSE_SIZE := 0.38
var blossom: MeshInstance3D
var _calyx := CALYX
var _spring: Node3D
var _blade: MeshInstance3D
var _bud_leaf: MeshInstance3D
var _blade_rest: Vector3
var _bud_rest: Vector3
var _flutter := 0.0
var _fold := 0.0
var _gel: ShaderMaterial
var _lean := Vector3.ZERO
var _rate := Vector3.ZERO
var _flow := Vector3.ZERO
var _flow_rate := Vector3.ZERO
var _previous_motion := Vector3.ZERO
var _trail := Vector3.ZERO
var _leaf_lag := Vector3.ZERO
var _crawl := 0.0
var _width := 1.0
var _curl := 0.0
var _land := 0.0
var _land_age := 0.0
var _last_v := 0.0
var _blink_in := 2.45
var eyes_shut := 0.0
var _acidity := 0.0
var _depth: Vector3 = DEPTH[0]
var _crest: Vector3 = CREST[0]
var _incoming := Vector3.ZERO
var _hold := 0.0
var _pull := Vector3.ZERO
var _pull_age := 0.0


func tug(direction: Vector3, lethal: bool) -> void:
	_pull = direction * (0.25 if lethal else 0.16)
	_pull_age = 0.0


func recoil(direction: Vector3, duration: float) -> void:
	_incoming = direction.slide(UP).normalized()
	_hold = duration
	_pull = Vector3.ZERO


func reset_impact() -> void:
	_hold = 0.0
	_incoming = Vector3.ZERO
	_pull = Vector3.ZERO
	_lean = Vector3.ZERO
	_rate = Vector3.ZERO
	_flow = Vector3.ZERO
	_flow_rate = Vector3.ZERO
	if _gel:
		_gel.set_shader_parameter("slosh", _flow)
	_previous_motion = Vector3.ZERO
	_trail = Vector3.ZERO
	_leaf_lag = Vector3.ZERO
	_flutter = 0.0
	_fold = 0.0
	_crawl = 0.0
	_curl = 0.0
	_land = 0.0
	_last_v = 0.0


func foot_offset() -> Vector3:
	return _trail


func foot_width() -> float:
	return _width


# A broad contact patch, an asymmetric crown and a slowly narrowing neck.
func _jelly_mesh() -> ArrayMesh:
	var profile := [
		Vector2(0.0, 0.0), Vector2(0.005, 0.38), Vector2(0.013, 0.465),
		Vector2(0.028, 0.522), Vector2(0.054, 0.559), Vector2(0.087, 0.578),
		Vector2(0.122, 0.582), Vector2(0.169, 0.572), Vector2(0.231, 0.558),
		Vector2(0.306, 0.552), Vector2(0.390, 0.549), Vector2(0.467, 0.539),
		Vector2(0.546, 0.517), Vector2(0.623, 0.482), Vector2(0.694, 0.432),
		Vector2(0.756, 0.369), Vector2(0.806, 0.300), Vector2(0.845, 0.229),
		Vector2(0.877, 0.153), Vector2(0.900, 0.104), Vector2(0.923, 0.069),
		Vector2(0.941, 0.038), Vector2(0.949, 0.0)
	]
	const N := 64
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for row: Vector2 in profile:
		var foot := 1.0 - smoothstep(0.07, 0.37, row.x)
		for j in N:
			var a := TAU * float(j) / N
			var x := sin(a)
			var z := cos(a)
			var r := row.y
			# A few round pools of uneven width merge into the bell.
			var ridge := cos(5.0*a + 0.7*sin(2.0*a + 0.6) - 0.91)
			r *= 1.0 + foot * (0.099*ridge + 0.038*sin(3.0*a - 0.72) - 0.018*ridge*ridge)
			var bend := smoothstep(0.57, 0.98, row.x)
			vertices.append(Vector3(r*x + 0.075*bend, row.x, r*z*0.94 - 0.10*bend))
	for i in profile.size():
		for j in N:
			var k := i * N + j
			var right := i * N + (j + 1) % N
			if i == 0:
				normals.append(Vector3.DOWN)
			elif i == profile.size() - 1:
				normals.append(UP)
			else:
				var du := vertices[right] - vertices[i*N + (j+N-1)%N]
				var dv := vertices[k + N] - vertices[k - N]
				normals.append(du.cross(dv).normalized())
			if i < profile.size() - 1:
				if i > 0:
					indices.append_array(PackedInt32Array([k, k+N, right]))
				if i < profile.size() - 2:
					indices.append_array(PackedInt32Array([right, k+N, right+N]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Fold a blade around a bowed midrib. The back is modelled too, so both
# sides catch the light when the sprout tips over during a jump.
func _leaf_mesh() -> ArrayMesh:
	const LENGTH := 20
	const SIDES_PER_RING := 16
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in LENGTH+1:
		var t := float(row) / LENGTH
		var arc := 0.41*sin(PI*t) - 0.14*sin(TAU*t)
		var width := pow(maxf(0.0, sin(PI*t)), 0.83) * (1.22 - 0.51*t)
		for j in SIDES_PER_RING:
			var angle := TAU*j/SIDES_PER_RING
			var across := sin(angle)*width
			var fold := (0.32 - 0.14*t)*absf(across) + (0.21 - 0.62*t)*across
			var height := arc - fold + 0.083*width*cos(angle)
			surface.set_uv(Vector2(t, across))
			surface.add_vertex(Vector3(t, height, across + 0.46*t*t))
			if row == LENGTH:
				continue
			var k := row*SIDES_PER_RING + j
			var next := row*SIDES_PER_RING + (j + 1)%SIDES_PER_RING
			if row > 0:
				for index in [k, k+SIDES_PER_RING, next]:
					surface.add_index(index)
			if row < LENGTH-1:
				for index in [next, k+SIDES_PER_RING, next+SIDES_PER_RING]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


func _sprout(variety: int) -> void:
	_spring = _joint(_body, Vector3(0.062, 0.886, -0.084))
	var leaf := _pigment("0b504d", "59c672", "ecff88", 0.15)
	var gold := _pigment("9f4b24", "ffb735", "fff7a4", 0.16)
	var stem := _pigment("244444", "afae58", "f9e491", 0.1)
	leaf.set_shader_parameter("blade", true)
	gold.set_shader_parameter("blade", true)
	var blade := _leaf_mesh()
	var fork := FORK
	_stroke(_spring, Vector3.ZERO, fork, 0.024, stem)
	_blade = _shape(_spring, blade, fork, Vector3(0.451,0.174,0.148), gold if variety == 1 else leaf)
	_blade_rest = Vector3(0.66, -0.06, 0.66)
	if variety == 3:
		_blade_rest = Vector3(0.66, 3.14, 0.84)
		_blade.rotation = _blade_rest
		return
	_bud_leaf = _shape(_spring, blade, fork, Vector3(0.307,0.124,0.103), gold if variety == 0 else leaf)
	_bud_rest = Vector3(-0.47, 3.04, 0.21)
	if variety == 1:
		_blade_rest = Vector3(-0.55, 3.25, 0.32)
		_bud_rest = Vector3(0.82, -0.15, 0.72)
		_bud_leaf.scale *= 1.31
	_blade.rotation = _blade_rest
	_bud_leaf.rotation = _bud_rest
	if variety == 2:
		_blade.scale *= 0.73
		var tip := fork + Vector3(-0.093, 0.195, -0.05)
		_calyx = tip
		_stroke(_spring, fork, tip, 0.019, stem)
		var bud := _pigment("b75a37", "ffa648", "fff9b6", 0.4)
		_oval(_spring, tip, Vector3(0.084,0.119,0.085), bud).rotation.z = 0.30


func flower_point() -> Vector3:
	return _spring.to_global(_calyx)


func wear_flower(flower: MeshInstance3D) -> void:
	blossom = flower
	if flower.get_parent():
		flower.reparent(_spring,false)
	else:
		_spring.add_child(flower)
	flower.position = _calyx
	flower.scale = Vector3.ONE*ROSE_SIZE
	flower.rotation = Vector3(0.18,0.1,0.1)


func sprout_flower(petals: Mesh, delay: float) -> void:
	var gift := MeshInstance3D.new()
	gift.mesh = petals
	gift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wear_flower(gift)
	gift.scale = Vector3.ONE*0.001
	var opening := gift.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	opening.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	opening.tween_property(gift,"scale",Vector3.ONE*0.31,0.44).set_delay(delay)


func build_slime(tint: Color = Color("1bcbb4"), variety := 0) -> void:
	_setup()
	_time = variety * 1.83
	_blink_in += variety * 0.63
	_gel = _pigment(Color("06132c").lerp(tint, 0.054), tint, tint.lerp(Color("f3ffef"), 0.49), 0.3, GEL)
	_gel.set_shader_parameter("acidity", _acidity)
	_shape(_body, _jelly_mesh(), Vector3.ZERO, Vector3.ONE, _gel)
	_sprout(variety)


func _infuse(delta: float, acid: bool, active: int, source: int, sip: float) -> void:
	# A sip previews the new colour. If interrupted or queued in combat,
	# the equipped skill stays visible until the slot actually changes.
	var depth: Vector3 = DEPTH[active]
	var crest: Vector3 = CREST[active]
	if source >= 0:
		var amount := smoothstep(0.0,0.92,sip)
		depth = depth.lerp(DEPTH[source],amount)
		crest = crest.lerp(CREST[source],amount)
	var level := 1.0 if acid or active > 0 else sip*0.85
	if _acidity == level and _depth == depth and _crest == crest:
		return
	_acidity = move_toward(_acidity, level, delta*4.8)
	_depth = _depth.move_toward(depth, delta*4.8)
	_crest = _crest.move_toward(crest, delta*4.8)
	_gel.set_shader_parameter("acidity", _acidity)
	_gel.set_shader_parameter("pool_depth", _depth)
	_gel.set_shader_parameter("pool_crest", _crest)


func pose(delta: float, facing: Vector3, speed: float, vertical: float, charge: float,
		casting: float, hurt: float, acid: bool, velocity := Vector3.ZERO, sip := 0.0,
		grounded := true, active := 0, source := -1) -> void:
	# Stamp the compressed pose once. The parent still moves with the collider.
	if _hold > 0.0:
		_hold = 0.0 if _hold <= delta or is_equal_approx(_hold, delta) else _hold - delta
		if _last_hit == 1.0 and hurt > 0.0:
			return
	_advance(delta, speed, hurt)
	_infuse(delta, acid, active, source, sip)
	_gel.set_shader_parameter("pulse", _time*2.7)
	_gel.set_shader_parameter("flare", maxf(charge*0.56, casting))
	_blink_in -= delta
	if _blink_in < -0.085:
		_blink_in = 3.8 + 1.24*sin(_time*1.76)
	var blink := 1.0 - smoothstep(0.018, 0.085, absf(_blink_in))
	var focus := maxf(charge, casting)
	var wince := smoothstep(0.32, 0.85, hurt)
	var lift := smoothstep(0.0, 5.0, vertical)
	var openness := (1.0 - maxf(maxf(blink, wince), eyes_shut)) * (1.0 - 0.35*focus + 0.17*lift)
	_gel.set_shader_parameter("expression", Vector4(openness, sip, focus, lift))

	# A landing displaces gel outward, then returns some of it to the crown.
	var on_floor := grounded and absf(vertical) < 0.08
	if _last_v < -1.0 and on_floor:
		_land = smoothstep(0.7, 9.5, -_last_v)
		_land_age = 0.0
	var vertical_delta := vertical - _last_v
	_last_v = vertical
	if not on_floor:
		_land = 0.0
	var rebound := _land * exp(-_land_age*10.0) * cos(_land_age*24.0)
	_land_age += delta
	var air := smoothstep(0.0, 7.0, absf(vertical))
	var breath := sin(_time*3.85)
	# The foot gathers and spreads with distance. Stopping or pushing into
	# scenery halts this wave, but the mass above keeps travelling briefly.
	var run := speed if on_floor else 0.0
	var toward := velocity.slide(UP).normalized() * speed
	if on_floor:
		_crawl = fmod(_crawl + velocity.slide(UP).length()*delta*TAU/2.05, 2.0*TAU)
	var wave := sin(_crawl)
	var side := UP.cross(toward) * cos(_crawl*0.5)
	var skirt := -toward*(0.17+0.115*wave) + side*0.045 if on_floor else Vector3.ZERO
	_trail = _trail.lerp(skirt, 1.0-exp(-delta*23.0))
	var target := toward*(0.18 if on_floor else 0.062) + facing*(casting*0.23 + sip*0.11)
	if on_floor:
		target += toward*0.072*wave + side*0.058
	target.x += 0.018*sin(_time*1.82)
	_rate -= (toward-_previous_motion)*4.0*(1.0-hurt)
	# Fluid lags behind the skin. Integrate in world axes so turning the
	# head doesn't rotate the momentum, then project into the gel below.
	if delta > 0.0:
		var dt := minf(delta, 0.04)
		var tide := -0.085*toward + 0.065*side + 0.075*wave*toward
		_flow_rate -= (toward - _previous_motion)*3.65
		_flow_rate.y -= clampf(vertical_delta*0.52, -4.1, 4.1)
		_flow_rate += (tide - _flow)*119.0*dt
		_flow_rate *= exp(-dt*8.6)
		_flow = (_flow + _flow_rate*dt).limit_length(0.38)
	_previous_motion = toward
	_rate += (target-_lean) * 370.0*delta
	_rate *= exp(-delta*18.0)
	_lean = (_lean + _rate*delta).limit_length(0.35)
	if not facing.is_zero_approx():
		# The eyes are on local +Z. Take the short arc across the rear seam.
		var turn_rate := 35.0 if casting > 0 else 17.0
		_turn = lerp_angle(_turn, atan2(facing.x, facing.z), 1.0 - exp(-delta*turn_rate))
	var stretch := 1.0 + 0.033*breath - (0.058+0.097*wave)*run + air*0.24
	var strain := Vector3.ZERO
	if not _pull.is_zero_approx():
		# The crown follows the connected lash and springs back as it peels off.
		strain = _pull * cos(27.0*_pull_age) * exp(-12.0*_pull_age)
		_pull_age += delta
		if _pull_age >= 0.25:
			_pull = Vector3.ZERO
	var recoil_phase := 1.0 - hurt
	var squash := 1.0 - smoothstep(0.16, 0.41, recoil_phase)
	squash -= 0.32 * smoothstep(0.35, 0.54, recoil_phase) * (1.0 - smoothstep(0.54, 0.91, recoil_phase))
	strain += _incoming * (0.31 * squash)
	stretch -= 0.335*charge + 0.34*rebound + 0.13*casting + 0.16*squash + 0.125*sip
	stretch = maxf(0.575, stretch)
	var wide := 1.0 / sqrt(stretch)
	_body.basis = Basis(Vector3.RIGHT*wide, UP*stretch + _lean + strain, Vector3.BACK*wide) * Basis(UP, _turn)
	if hurt > 0.0 and not _incoming.is_zero_approx():
		# Squeeze along the flight path in world space, compensating across
		# it to preserve volume even while the player turns or charges.
		var axes := Basis(UP.cross(_incoming), UP, _incoming)
		var c := 1.0 - 0.235*squash
		_body.basis = axes * Basis.from_scale(Vector3(1.0/c, 1, c)) * axes.transposed() * _body.basis
		_gel.set_shader_parameter("contact", Basis(UP, -_turn) * -_incoming)
	# Face and sprout stay attached above the skirt. Convert the trail to
	# mesh space so it still points down the path while aiming sideways.
	var local := _body.basis.inverse()
	var offset := local * _trail
	_curl = 0.0 if on_floor else move_toward(_curl,1.0,delta*11.0)
	var spread := 0.11*rebound + 0.075*charge + run*0.07*cos(_crawl) - 0.17*_curl
	_width = wide * (1.0+spread)
	_gel.set_shader_parameter("trail", Vector2(offset.x,offset.z))
	_gel.set_shader_parameter("curl", _curl)
	_gel.set_shader_parameter("spread", spread)
	_gel.set_shader_parameter("slosh", Basis(UP, -_turn) * _flow)
	_leaf_lag = _leaf_lag.lerp(toward*0.45 + _rate*0.135, 1.0-exp(-delta*14.0))
	var lag := Basis(UP, -_turn) * (_leaf_lag + strain*1.68)
	_spring.rotation = Vector3(0.14*breath - 0.36*air + 0.58*rebound - lag.z,
		0.19*breath, 0.12*sin(_time*2.3) + lag.x + 0.32*casting)
	# The thin tips catch up later than the stem and briefly overshoot it.
	var bend := 0.07*breath + 0.14*charge - 0.27*rebound - 0.21*air + lag.z*0.24
	var dt := minf(0.035, delta)
	_flutter = (_flutter + (bend - _fold)*178.0*dt)*exp(-9.0*dt)
	_fold = clampf(_fold + _flutter*dt, -0.38, 0.38)
	_blade.rotation = _blade_rest + Vector3(_fold*0.55, 0, _fold)
	if _bud_leaf:
		_bud_leaf.rotation = _bud_rest + Vector3(-_fold, 0, _fold*0.73)
