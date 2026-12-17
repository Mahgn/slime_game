extends "res://scripts/return/creature.gd"
## Local +Z points towards the target. The two tripods alternate support
## independently of the direction the beetle faces.

const CHITIN := preload("res://shaders/return/chitin.gdshader")
const Bloom := preload("res://scripts/return/bloom.gd")

var terrace := false
var offstage := false
var _mask: ShaderMaterial
var _sac: Node3D
var _vial: Node3D
var _mouth: Node3D
var _acid: ShaderMaterial
var _spit: ShaderMaterial
var _inhale: Bloom.Brush
var _covers: Array[Node3D] = []
var _feelers: Array[Node3D] = []
var _jaws: Array[Node3D] = []
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _steps := PackedVector3Array()
var _phase := 0.5 # At rest the supporting toes are midway through a stride.
var _walk := 0.0
var _focus := 0.0
var _fall := 0.0
var hold := 0.0
var browse := 0.0
var on_bank := false
var pouncing := false
var exposed := 0.0


# Sweep a tapering section around a bent centreline. All paths lie in or
# near the XY plane except the mandibles and feelers, which bend forward.
func _curve(path: Array[Vector3], radii: Array[float]) -> ArrayMesh:
	const N := 10
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	var axis := Vector3.BACK
	for i in path.size():
		var a := maxi(0, i - 1)
		var b := mini(path.size() - 1, i + 1)
		var tangent := path[a].direction_to(path[b])
		var across := axis.cross(tangent).normalized()
		axis = tangent.cross(across)
		var slope := (radii[b] - radii[a]) / path[b].distance_to(path[a])
		for j in N:
			var angle := TAU * float(j)/N
			var out := across * cos(angle) + axis * sin(angle)
			verts.append(path[i] + radii[i] * out)
			normals.append((out - tangent * slope).normalized())
			if i + 1 < path.size():
				var v := i*N + j
				var next := i*N + (j+1)%N
				if radii[i] > 0.0:
					indices.append_array(PackedInt32Array([v, v+N, next]))
				if radii[i+1] > 0.0:
					indices.append_array(PackedInt32Array([next, v+N, next+N]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Rings run up the chin, under the brow and back over the neck. The relief
# and the painted face follow the same coordinates as the head recoils.
func _carapace() -> ArrayMesh:
	# height, half-width, depth, forward offset
	const RINGS := [
		Vector4(-0.175, 0, 0, 0.121), Vector4(-0.147, 0.176, 0.145, 0.105),
		Vector4(-0.078, 0.286, 0.225, 0.087), Vector4(-0.012, 0.317, 0.253, 0.084),
		Vector4(0.048, 0.336, 0.256, 0.072), Vector4(0.113, 0.341, 0.237, 0.064),
		Vector4(0.134, 0.340, 0.233, 0.058), Vector4(0.142, 0.385, 0.265, 0.058),
		Vector4(0.174, 0.397, 0.276, 0.041), Vector4(0.233, 0.393, 0.267, 0.007),
		Vector4(0.293, 0.345, 0.228, -0.024), Vector4(0.344, 0.238, 0.165, -0.044),
		Vector4(0.373, 0.109, 0.082, -0.058), Vector4(0.378, 0, 0, -0.066)
	]
	const SEGMENTS := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in RINGS.size():
		var ring: Vector4 = RINGS[row]
		var slope := smoothstep(1.0, 5.0, row) * (1.0 - smoothstep(8.0, 13.0, row))
		var brow := smoothstep(6.0, 7.0, row) * (1.0 - smoothstep(8.0, 13.0, row))
		for j in SEGMENTS+1:
			var a := TAU*j/SEGMENTS - PI
			var x := sin(a)
			var z := cos(a)
			var ridge := maxf(0.0, 1.0 - absf(x)*3.0) * maxf(z, 0.0)
			var horn := pow(absf(x), 6.0) * brow
			var p := Vector3(ring.y*x, ring.x, ring.w + ring.z*z)
			p.y += slope*(0.075*absf(x) - 0.025) - 0.033*brow*ridge
			p.z += ridge * 0.046*brow - horn*(0.166 if terrace else 0.042)
			p.x += x*horn*(0.083 if terrace else 0.032)
			p.y += horn*(0.091 if terrace else 0.008)
			st.set_uv(Vector2(a, row))
			st.add_vertex(p)
			if row and j:
				var v := row * (SEGMENTS+1) + j
				var prev := v - SEGMENTS-1
				if row > 1:
					st.add_index(prev-1)
					st.add_index(v-1)
					st.add_index(prev)
				if row < RINGS.size()-1:
					st.add_index(prev)
					st.add_index(v-1)
					st.add_index(v)
	st.generate_normals()
	return st.commit()


func _enamel(part: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/return/beetle_mask.gdshader")
	mat.set_shader_parameter("part", part)
	mat.set_shader_parameter("terrace", terrace)
	_materials.append(mat)
	return mat


func build_beetle() -> void:
	_setup()
	var leg := _pigment("100f1c", "29192c", "6b4150", 0.2)
	var plum := _pigment("0e1227", "2b203f", "674477", 0.27) if terrace else _pigment("110f25", "421e35", "85394b", 0.3)
	var gold := _pigment("5e3027", "be8447", "ffe3a2", 0.19)
	_mask = _enamel(0)
	var socks := _enamel(1)
	var ivory := _enamel(2)
	_acid = _pigment("435925", "a6ca39", "eaff81", 0.27)
	_acid.set_shader_parameter("venom", true)
	var thigh := _curve([
		Vector3.ZERO, Vector3(0, 0.08, 0), Vector3(0.01, 0.36, 0),
		Vector3(0.028, 0.83, 0), Vector3(0.012, 1, 0), Vector3(0, 1.12, 0)
	], [0.0, 0.066, 0.076, 0.062, 0.046, 0.0])
	var shin := _curve([
		Vector3(0, -0.205, 0), Vector3(0.007, -0.117, 0), Vector3(0.016, -0.003, 0),
		Vector3(0.031, 0.137, 0), Vector3(0.038, 0.215, 0), Vector3(0.038, 0.266, 0),
		Vector3(0.023, 0.46, 0), Vector3(-0.005, 0.68, 0), Vector3(-0.018, 0.86, 0),
		Vector3(-0.014, 0.937, 0), Vector3(0.023, 1.0, 0)
	], [0.0, 0.054, 0.073, 0.076, 0.066, 0.051, 0.042, 0.026, 0.017, 0.015, 0.0])
	_sac = _joint(_body, Vector3(0, 0.427, -0.183))
	_oval(_sac, Vector3.ZERO, Vector3(0.474, 0.371, 0.504), leg)
	_vial = _joint(_sac, Vector3(0, 0.058, -0.068))
	_oval(_vial, Vector3.ZERO, Vector3(0.388, 0.33, 0.46), _acid)
	_face = _joint(_body, Vector3(0, 0.413, 0.314))
	_shape(_face, _carapace(), Vector3.ZERO, Vector3.ONE, _mask)
	_mouth = _joint(_face, Vector3(0, 0.008, 0.348))
	_spit = _pigment("8c2342", "ff513a", "ffb877", 0.6)
	_spit.set_shader_parameter("venom", true)
	_oval(_mouth, Vector3.ZERO, Vector3.ONE, _spit)
	_mouth.scale = Vector3.ONE * 0.031
	for s: float in SIDES:
		var wine := _pigment("160f31", "612455", "d44465", 0.34) if terrace else _pigment("240f26", "872339", "dc5243", 0.31)
		wine.shader = CHITIN
		wine.set_shader_parameter("side", s)
		wine.set_shader_parameter("terrace", terrace)
		var cover := _joint(_sac, Vector3(0.017*s, 0.214, 0.133))
		_covers.append(cover)
		var wing := _joint(cover, Vector3(s*0.258, -0.041, -0.205))
		wing.rotation = Vector3(0.10, -0.06*s, -0.62*s)
		if terrace:
			wing.scale = Vector3(0.88, 0.94, 1.105)
			wing.rotation = Vector3(0.24, -0.16*s, -0.71*s)
		var shell := preload("res://assets/return/elytron.glb").instantiate() as Node3D
		wing.add_child(shell)
		# Keep hit flashes in sync with this beetle, independent of the shared mesh.
		var piece := shell.find_child("Elytron",true,false) as MeshInstance3D
		var pigments := {"Chitin":wine, "Mantle":plum, "Trim":gold}
		for i in piece.mesh.get_surface_count():
			var pigment := piece.mesh.surface_get_material(i).resource_name
			piece.set_surface_override_material(i,pigments[pigment])
		var jaw := _joint(_face, Vector3(0.211*s, -0.049, 0.174))
		_jaws.append(jaw)
		var fang := _curve([
			Vector3.ZERO, Vector3(0.026*s, 0.014, 0.043), Vector3(0.048*s, 0.005, 0.105),
			Vector3(0.048*s, -0.013, 0.143), Vector3(0.035*s, -0.028, 0.191),
			Vector3(0.001*s, -0.034, 0.243), Vector3(-0.047*s, -0.021, 0.284),
			Vector3(-0.108*s, 0.022, 0.307), Vector3(-0.15*s, 0.068, 0.315)
		], [0.0, 0.066, 0.081, 0.072, 0.052, 0.039, 0.029, 0.015, 0.0])
		_shape(jaw, fang, Vector3.ZERO, Vector3.ONE, ivory)
		var feeler := _joint(_face, Vector3(0.263*s, 0.207, 0.089))
		_feelers.append(feeler)
		var bulb := Vector3(0.332*s, 0.189, 0.438)
		var filament := _curve([
			Vector3.ZERO, Vector3(0.019*s, 0.046, 0.003), Vector3(0.041*s, 0.11, 0.016),
			Vector3(0.076*s, 0.174, 0.052), Vector3(0.124*s, 0.229, 0.103),
			Vector3(0.17*s, 0.254, 0.165), Vector3(0.223*s, 0.259, 0.231),
			Vector3(0.266*s, 0.245, 0.301), Vector3(0.306*s, 0.214, 0.381), bulb
		], [0.0, 0.05, 0.041, 0.027, 0.023, 0.020, 0.018, 0.016, 0.015, 0.009])
		_shape(feeler, filament, Vector3.ZERO, Vector3.ONE, leg)
		var bud := _curve([
			Vector3(-0.034*s, 0.031, -0.076), Vector3(-0.018*s, 0.019, -0.041),
			Vector3.ZERO, Vector3(0.021*s, -0.031, 0.035), Vector3(0.035*s, -0.056, 0.065),
			Vector3(0.067*s, -0.093, 0.119)
		], [0.0, 0.025, 0.039, 0.042, 0.033, 0.0])
		_shape(feeler, bud, bulb, Vector3.ONE, gold)
		if terrace:
			feeler.scale = Vector3(1.17, 1.32, 0.62)
		for j in 3:
			_thighs.append(_shape(_body, thigh, Vector3.ZERO, Vector3.ONE, plum))
			_shins.append(_shape(_body, shin, Vector3.ZERO, Vector3.ONE, socks))
	_steps.resize(_shins.size())
	_legs(0, 0, 0)


# A link's unit Y is the vector between its endpoints. Bend its profile
# outwards on either flank, with no negative scale on the mirrored side.
func _span(link: Node3D, a: Vector3, b: Vector3, side: float) -> void:
	var y := b - a
	var z := Vector3(side, 0, 0).cross(y).normalized()
	var x := y.cross(z).normalized()
	link.transform = Transform3D(Basis(x, y, z), a)


func _rest(i: int) -> Vector3:
	var side := -1.0 if i < 3 else 1.0
	var fore := float(i%3 - 1)
	return Vector3((0.823 - 0.189*absf(fore))*side, 0.008, 0.641*fore - 0.03)


func _gait(delta: float, travel: Vector3, previous_turn: float) -> void:
	if delta <= 0.0:
		return
	var motion := travel.slide(UP).rotated(UP, -_turn)
	var speed := motion.length() / delta
	if speed < 0.04:
		_walk = move_toward(_walk, 0.0, delta * 11.0)
		for i in _steps.size():
			_steps[i] = _steps[i].move_toward(Vector3.ZERO, delta * 2.8)
		if _walk == 0.0:
			_phase = 0.5
		return
	_walk = move_toward(_walk, minf(speed / 1.8, 1.0), delta * 11.0)
	# One unit per change of support. Shorter steps at low speed.
	var stride := clampf(speed * 0.21, 0.16, 0.42)
	var advance := motion.length() / stride
	_phase = fposmod(_phase + advance, 2.0)
	var lead := motion.normalized() * (0.5 * stride)
	for i in _steps.size():
		# Cancel body travel and yaw under a planted toe, limiting reach
		# during a sharp turn. Even legs are L rear, L front and R middle.
		var rest := _rest(i)
		var offset := (rest + _steps[i]).rotated(UP, previous_turn - _turn) - rest - motion
		offset.y = 0.0
		var phase := fposmod(_phase + float(i%2), 2.0)
		if phase < 1.0:
			var start := smoothstep(0.0, 1.0, phase - advance)
			var finish := smoothstep(0.0, 1.0, phase)
			offset = offset.lerp(lead, (finish - start) / maxf(0.00001, 1.0 - start))
			offset.y = 0.145 * sin(PI*phase) * _walk
		elif phase - advance < 1.0:
			offset = lead - motion * ((phase - 1.0) / advance)
		_steps[i] = offset.limit_length(0.26)


func _legs(sway: float, brace: float, kick: float) -> void:
	for i in _shins.size():
		var s := -1.0 if i < 3 else 1.0
		var fore := float(i%3 - 1)
		var spread := 1.0 - absf(fore)
		var hip := Vector3(0.216*s + sway, 0.28 - 0.066*brace + 0.058*kick, 0.219*fore - 0.04)
		var knee := Vector3((0.55 + 0.104*spread)*s, 0.35 + 0.04*fore, 0.406*fore - 0.063)
		knee.y += 0.039*sin(_stride*0.63 + PI*float(i%2)) - 0.079*brace + 0.074*kick
		knee.x += sway*0.71 + s*0.061*brace
		knee.z -= 0.085*kick
		var step := _steps[i] * (1.0 - smoothstep(0.0, 0.35, _fall))
		var toe := _rest(i) + step
		knee += step * Vector3(0.53, 0.68, 0.58)
		knee.x += s*0.105*_fall
		knee.y = lerpf(knee.y, 0.12, _fall)
		toe *= 1.0 - 0.37*_fall
		toe.y += 0.026*_fall
		_span(_thighs[i], hip, knee, s)
		_span(_shins[i], knee, toe, s)


func pose(delta: float, facing: Vector3, charge: float, casting: float, hurt: float,
		travel := Vector3.ZERO, locked := false) -> void:
	_advance(delta, 0.0, hurt)
	var previous_turn := _turn
	if delta > 0.0 and facing.length_squared() > 0.001:
		var aim := atan2(facing.x, facing.z)
		_turn = aim if locked or casting >= 0.99 else lerp_angle(_turn, aim, 1.0 - exp(-delta * 16.0))
	_gait(delta, travel, previous_turn)
	_focus = move_toward(_focus, 1.0 if locked else 0.0, 15.0 * delta)
	if offstage and delta > 0.0:
		return
	_body.rotation.y = _turn
	var pulse := sin(_time*3.1) * (1.0 - _focus)
	var tremor := sin(_time*41.0) * charge*charge * (1.0 - _focus)
	var brace := smoothstep(0.0, 0.69, charge)
	var sniff := browse * smoothstep(0.08, 0.92, sin(_time*2.7)) * (1.0-brace)
	var kick := casting*casting
	# Shift weight to the supporting tripod, then brace on all six feet.
	var lift := -0.024 * cos(TAU*_phase) * _walk
	var flinch := hurt*hurt * cos((1.0 - hurt) * 5.2)
	var sway := (0.028*sin(_time*2.15) + 0.039*sin(PI*_phase)*_walk) * (1.0-brace) * (1.0-kick)
	# The head draws in before the shot. The forelegs stay planted as the
	# thorax snaps forward and the larger rear plates lag behind it.
	_face.position = Vector3(sway, 0.413 + 0.016*pulse - 0.033*brace + 0.056*kick, 0.314 - 0.013*brace + 0.115*kick)
	_face.position.y += lift - 0.066*sniff
	_face.rotation.x = -charge*0.32 + 0.35*kick + 0.24*sniff
	_face.position.z -= 0.21 * flinch
	_face.rotation.x -= 0.49 * flinch
	_sac.position = Vector3(sway, 0.427 + 0.021*pulse + 0.039*brace + 0.067*kick + 0.096*hurt, -0.183 - 0.063*brace)
	_sac.position.y += lift*0.68
	_sac.rotation = Vector3(0.043*pulse + 0.46*brace - 0.29*kick, 0, -sway*1.6)
	_sac.position.z -= 0.12 * flinch
	_sac.rotation.x += 0.25 * flinch
	_sac.scale = Vector3.ONE * (1.0 + 0.021*pulse + 0.116*charge + 0.014*tremor)
	_vial.scale = Vector3.ONE * (1.0 + 0.19*charge)
	if on_bank:
		# Hunker down to ram. A raised green sac belongs only to an
		# opening in the armour, including the short skid after a miss.
		var crouch := brace if pouncing else 0.0
		_face.position.y -= 0.11*crouch + 0.12*exposed
		_face.rotation.x += 0.55*crouch + 0.33*exposed
		_sac.position.y -= 0.09*crouch + 0.064*exposed
		_sac.rotation.x -= 0.35*crouch
		_vial.position.y = 0.058 + exposed*(0.23 + 0.036*sin(_time*9.0))
		_vial.scale = Vector3.ONE * (0.82 + 0.38*exposed)
	_mouth.scale = Vector3.ONE * (0.026 + charge*0.206 + 0.014*tremor + 0.022*_focus*charge)
	_mouth.scale.z *= 1.0 + 0.22*_focus
	_mouth.position.z = 0.296 + 0.073*charge + 0.057*_focus
	_mouth.visible = charge > 0.01 and not pouncing
	# The beetle has stopped tracking. Draw the last drops back along the
	# committed shot, then let the actual projectile take over at release.
	if locked and _mouth.visible:
		var mouth := _body.transform * (_face.transform * _mouth.position)
		if not _inhale:
			var fx := Bloom.new()
			add_child(fx)
			_inhale = fx._spawn(mouth, 0, _draw_inhale)
			_inhale.set_process(false)
		_inhale.position = mouth
		_inhale.age = charge
		_inhale.visible = true
		_inhale.paint()
	elif _inhale:
		_inhale.visible = false
	_mask.set_shader_parameter("alert", charge)
	_spit.set_shader_parameter("flare", charge * (1.0 + 0.54*_focus))
	_spit.set_shader_parameter("pulse", _time*8.0)
	_acid.set_shader_parameter("flare", exposed if on_bank else charge)
	_acid.set_shader_parameter("pulse", _time*5.0)
	var spread := 1.48*exposed if on_bank else smoothstep(0.08, 0.9, charge) + casting
	for i in 2:
		var s := float(i*2 - 1)
		# As the abdomen tips up, slide the hinge back along it. Otherwise
		# the leading edge sweeps through the face and the antenna roots.
		_covers[i].position = Vector3(s*(0.017 + 0.066*brace + 0.082*exposed), 0.214, 0.133 - 0.226*brace - 0.108*flinch)
		_covers[i].rotation.x = -0.164*brace
		_covers[i].rotation.y = -s * (0.036 + 0.52*spread + tremor*0.046 + 0.29*flinch)
		_covers[i].rotation.z = s * (0.025*pulse + 0.36*spread)
		_jaws[i].rotation.y = s * (0.41*charge + 0.16*kick)
		# The feelers open and hold still once the shot direction is fixed.
		var twitch := 0.12*sin(_time*5.2 + float(i)) * (1.0 - _focus)
		_feelers[i].rotation.x = twitch + 0.33*brace - 0.21*_focus - 0.46*kick - 0.52*flinch
		_feelers[i].rotation.y = s * (0.13 + 0.39*_focus + (0.28 if terrace else 0.0) + 0.36*sniff)
		_feelers[i].rotation.z = s * (0.15*pulse + 0.34*charge*(1.0 - _focus))
	_legs(sway, brace, kick)


func _draw_inhale(fx: Bloom.Brush) -> void:
	var t := clampf((fx.age - 0.66) / 0.34, 0.0, 1.0)
	var view := fx.right.cross(fx.up)
	var forward := _body.basis.z
	var flank := view.cross(forward).normalized()
	var coral := Color("ff6745")
	var flash := sin(PI * smoothstep(0.0, 0.62, t))
	var front := view * 0.29
	fx.disc(front, 0.56 + 0.29*flash, Color(coral, 0.39 + 0.27*flash), true, 18)
	if on_bank:
		fx.bead(front+view*0.015, 0.12+0.046*t, Bloom.ACID, forward, 1.08)
	if flash > 0.01:
		fx.glint(front, 0.37 * flash, Bloom.PEARL)
	for i in 4:
		var u := clampf(t * 1.35 - i * 0.115, 0.0, 1.0)
		var side := (0.32 if i%2 else -0.32) * (1.0 - 0.16*i)
		var offset := forward * (1.18 - 0.15*i) + flank * side
		var point := offset * (1.0-u*u) + flank * side * sin(PI*u)*0.43
		var fade := smoothstep(0.0, 0.18, u) * (1.0-smoothstep(0.71, 0.96, u))
		if fade > 0.01:
			fx.drop(point, (0.055 - 0.005*i)*fade, Color(coral, fade), offset * 0.37*fade)


func offer_sap(at: Vector3,size: float,stretch: float) -> void:
	# The thorax flattens under this joint. Keep the exposed sac round
	# as it comes free, then squash it into the slime at the end of a pull.
	_vial.global_transform = Transform3D(Basis().scaled(Vector3(1.0,stretch,1.0)*size),at)

func collapse(delta: float, sip: float) -> void:
	if _inhale:
		_inhale.visible = false
	if hold > 0.0:
		hold = 0.0 if hold <= delta or is_equal_approx(hold, delta) else hold - delta
		return
	var before := _fall
	_fall = minf(1.0, _fall + delta * 3.75)
	_advance(delta, 0.0, 1.0 - _fall)
	if offstage and before >= 1.0:
		return
	var blend := (_fall - before) / maxf(0.0001, 1.0 - before)
	_body.scale = Vector3.ONE.lerp(Vector3(0.82, 0.49, 0.82), _fall) * (1.0 - 0.45*sip)
	_sac.rotation.x = lerpf(_sac.rotation.x, 0.03, blend)
	_sac.position = _sac.position.lerp(Vector3(0, 0.39, -0.16), blend)
	_face.position = _face.position.lerp(Vector3(0, 0.29, 0.31), blend)
	_face.rotation.x = lerpf(_face.rotation.x, 0.22, blend)
	_mouth.scale = _mouth.scale.lerp(Vector3.ONE*0.01, blend)
	_mask.set_shader_parameter("fall", _fall)
	_vial.scale = Vector3.ONE * (1.13 + 0.073*sin(_time*5.0)) * (1.0 - 0.77*sip)
	_acid.set_shader_parameter("pulse", _time*5.0)
	_acid.set_shader_parameter("flare", 0.67 + 0.33*sip)
	for i in 2:
		var s := float(i*2 - 1)
		_covers[i].position = _covers[i].position.lerp(Vector3(s*0.047,0.185,0.016), blend)
		_covers[i].rotation = _covers[i].rotation.lerp(Vector3(0, -s*0.74, -0.12*s), blend)
		_feelers[i].rotation = _feelers[i].rotation.lerp(Vector3(0.32, 0.68*s, -0.09*s), blend)
	_legs(0, 0, 0)
