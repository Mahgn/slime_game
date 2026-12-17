extends "res://scripts/return/bloom.gd"
## Contacts and absorption follow physics. Free droplets live on the scene
## clock, while the projectile controller owns each shot and its entire tail.

const CORAL := Color("ff6745")
const SAP := Color("afff39")
const HONEY := Color("ffb550")
const RECOIL := 0.23
const CONTACT := 0.05

var lash: MeshInstance3D
var stream: Brush
var _gel := ShaderMaterial.new()
var _tube := CylinderMesh.new()
var _goal: Vector3
var _flank: Vector3
var _age: float
var _hit: bool
var _sip_end: Vector3
var _sip: float


func _ready() -> void:
	# One reusable grid for the deforming strand, including its rounded end.
	_gel.shader = preload("res://shaders/return/gel_lash.gdshader")
	_tube.height = 1.0
	_tube.radial_segments = 14
	_tube.rings = 38
	_tube.cap_bottom = false
	_tube.cap_top = false


func reset() -> void:
	lash = null
	stream = null
	for effect in get_children():
		effect.queue_free()


func whip(origin: Vector3, goal: Vector3, extension: float, contact: bool, acid: bool) -> void:
	_goal = goal
	_hit = contact
	if not lash:
		_age = 0.0
		_flank = (goal-origin).cross(Vector3.UP).normalized()
		_gel.set_shader_parameter("acid", acid)
		lash = MeshInstance3D.new()
		lash.mesh = _tube
		lash.material_override = _gel
		lash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lash)
	_swing(origin, extension)


func recover(origin: Vector3, dt: float) -> void:
	if not lash:
		return
	_age += dt
	if _age >= RECOIL:
		lash.queue_free()
		lash = null
	else:
		_swing(origin, 1.0)


func hit(point: Vector3, direction: Vector3, lethal: bool) -> void:
	_spawn(point, 0.34, _spray.bind(direction, ACID if lethal else HONEY, true, lethal))


func splat(point: Vector3, direction: Vector3, hostile: bool, strong := false) -> void:
	_spawn(point, 0.39, _spray.bind(direction, CORAL if hostile else SAP, false, strong))


func shot(at: Vector3, hostile: bool, velocity: Vector3, acid_core := false, receiver: Node3D = null) -> Node3D:
	return _spawn(at, 0, _flight.bind(hostile, velocity, acid_core, receiver))


func siphon(from: Vector3, to: Vector3, progress: float) -> void:
	_sip_end = to
	_sip = progress
	if not stream:
		stream = _spawn(from, 0, _transfer)
		stream.set_process(false)
	else:
		stream.position = from
		stream.paint()


func stop_siphon() -> void:
	if stream:
		stream.queue_free()
		stream = null


func learned(hero: Node3D) -> void:
	_spawn(hero.position, 0.57, _unfurl.bind(hero))


func _swing(origin: Vector3, extension: float) -> void:
	# Leave the lower flank, below the eyes. The tip follows the same world
	# contact as the impact burst, even if the hero moves during the hold.
	lash.position = origin - Vector3.UP*0.225 + _flank*0.16
	var delta := _goal - lash.position
	var snap := smoothstep(0.06, 1.0, extension)
	var pull := smoothstep(CONTACT if _hit else 0.0, RECOIL, _age)
	var stretch := (0.08 + 0.92*snap) * (1.0-pull)
	var coil := sin(PI*pull)
	var throw := sin(PI*snap)
	var span := minf(1.0, delta.length()*0.52)
	var tip := delta*stretch + _flank*span*(0.55*throw - 0.39*coil)
	# Throw from the side, tighten, then let a fold travel back along
	# the strand. Keep the bend small for point-blank hits and walls.
	var size := tip.length()
	lash.visible = size > 0.23
	if not lash.visible:
		return
	var bend := _flank*(0.13 + 0.18*throw + 0.35*coil) - Vector3.UP*0.075
	var ripple := _flank*(0.08*throw - 0.12*coil) + Vector3.UP*(0.07*coil)
	var weight := smoothstep(0.25, 1.96, size)
	_gel.set_shader_parameter("tip", tip)
	_gel.set_shader_parameter("bend", bend*weight)
	_gel.set_shader_parameter("ripple", ripple*weight)
	_gel.set_shader_parameter("squash", 1.0-smoothstep(0.0,0.12,_age) if _hit and extension>=1.0 else 0.0)
	lash.custom_aabb = AABB(Vector3.ZERO,Vector3.ZERO).expand(tip).grow(1.0)


func _spray(fx: Brush, direction: Vector3, color: Color, melee: bool, strong: bool) -> void:
	var view := fx.right.cross(fx.up)
	var t := fx.age / fx.duration
	# Hold the first open fan against the compressed pose. The end time
	# stays fixed so the spray clears before the next swing.
	if strong:
		t = 0.075 + 0.925 * maxf(0.0, fx.age - CONTACT) / (fx.duration - CONTACT)
	var fade := 1.0 - smoothstep(0.29, 1.0, t)
	var flash := 1.0 - smoothstep(0.0, 0.42, t)
	var p := view * (0.65 if melee else 0.32)
	var along := direction.slide(view).normalized()
	var side := view.cross(along)
	var speed := 1.0 - pow(1.0 - t, 3)
	if flash > 0.0:
		fx.disc(p, 0.81, Color(color, flash * 0.79), true, 18)
		# Two slanted slivers of light break on the shell.
		var slash := (side*0.84 + along*0.54) * flash
		var cross_slash := view.cross(slash)
		var size := 1.0 if melee else 0.61
		fx.band(p+slash*0.81*size, p-cross_slash*0.12, p+cross_slash*0.12, p-slash*0.49*size, PEARL, PEARL)
		fx.band(p+slash*0.095, p-cross_slash*0.31*size, p+cross_slash*0.54*size, p-slash*0.095, PEARL, PEARL)
	for i in 10:
		var a := i*2.39996 + 0.26 + 0.23*sin(i*7.6)
		var ray := side * sin(a) + along * (cos(a) - (0.16 if melee else 0.49))
		ray *= 0.47 + 0.42 * absf(cos(i*3.93))
		var at := p + ray * speed + fx.up * (0.84*t - 1.14*t*t)
		var radius := (0.032 + 0.046*absf(sin(i*3.9))) * fade
		var ink := JELLY if melee and i%3==1 else color
		var tail := ray * (0.39 * (1.0 - t)) + fx.up * (0.05 - t * 0.11)
		var wing := view.cross(tail).normalized() * radius
		fx.band(at-wing, at+wing, at-tail, at-tail, Color(ink, fade), Color(PEARL, 0.67*fade))
		fx.bead(at, radius, Color(ink, fade), tail, 1.0 + 1.13*(1.0-t))


func _flight(fx: Brush, hostile: bool, velocity: Vector3, acid_core: bool, receiver: Node3D) -> void:
	var view := fx.right.cross(fx.up)
	var side := view.cross(velocity).normalized()
	var tint := CORAL if hostile else SAP
	var base := Color("b82e5a") if hostile else Color("00978b")
	var pulse := fx.age * 20.0
	var radius := (0.222 if hostile else 0.151) + sin(pulse)*0.009
	# The physics ray starts at the body's centre. Keep the rendered bead
	# at the mouth until the ray has caught up with it.
	var distance := velocity.length() * fx.age
	var lead := maxf(0.0, (0.68 if hostile else 0.41) - distance)
	var head := velocity.normalized() * lead
	var tail := -velocity.normalized() * clampf(distance - 0.38, 0.0, 0.91 if hostile else 1.58)
	var last := head
	var edge := side * radius
	for i in range(1, 13):
		var s := i / 12.0
		var at := head + tail*s + side*sin(s*9.0 - pulse)*s*0.074
		var next := side * radius * (1.0-s) * (0.8 + 0.18*cos(s*10.0 - pulse))
		fx.band(last-edge, last+edge, at-next, at+next, Color(base, 0.85*(1.0-s)), Color(tint, 1.0-s))
		fx.band(last-edge*0.25, last+edge*0.25, at-next*0.25, at+next*0.25,
			Color(tint, 1.0-s), Color(PEARL, 1.0-s))
		last = at
		edge = next
	for i in 4:
		var s := fmod(fx.age*4.3 + i*0.264, 1.0)
		var at := head + tail * (0.34 + 0.7*s) + side * (0.08 + s*0.17) * sin(4.21*i + s)
		fx.bead(at, 0.085 * (1.0-s), Color(tint, 1.0-s), velocity, 1.37)
	fx.disc(head, radius*2.9, Color(tint, 0.56), true, 18)
	fx.bead(head, radius, tint, velocity, 1.04 if hostile else 1.86)
	if acid_core:
		fx.bead(head+view*0.018, radius*0.71, ACID, velocity, 1.08)
	if is_instance_valid(receiver):
		var gap := receiver.position+Vector3.UP*0.53-fx.position
		if gap.dot(velocity)>0 and gap.length_squared()<3.35*3.35:
			# The glint leads the lash by its extension time.
			var flash := smoothstep(3.35,2.52,gap.length())*smoothstep(0.7,1.52,gap.length())
			fx.disc(head,radius*3.6,Color(ACID,flash*0.69),true,14)
			fx.bead(head+view*0.04,radius*0.71,Color(PEARL,flash),side,1.18)


func _transfer(fx: Brush) -> void:
	var span := _sip_end - fx.position
	var bow := Vector3.UP * (0.83 + 0.08*sin(_sip*TAU)) + fx.right*0.13
	var fade := smoothstep(0.0, 0.13, _sip) * (1.0 - smoothstep(0.89, 1.0, _sip))
	var last := Vector3.ZERO
	var edge := Vector3.ZERO
	for i in 25:
		var s := i / 24.0
		var at := span*s + bow*sin(s*PI)
		var normal := fx.right.cross(fx.up).cross(span + bow*PI*cos(s*PI)).normalized()
		# Taper the stream into the crown before it intersects the gel.
		var taper := 1.0 - smoothstep(0.52, 0.81, s)
		var next := normal * (0.044 + 0.026*sin(s*16.0 - _sip*TAU*3.0)) * fade * taper
		if i > 0:
			var tint := ACID.lerp(JELLY, s)
			var strength := fade * (1.0 - smoothstep(0.59, 0.79, s))
			fx.band(last-edge, last+edge, at-next, at+next, Color(tint, 0.13*strength), Color(tint, 0.93*strength))
		if taper <= 0.0:
			break
		last = at
		edge = next
	for i in 3:
		var t := fmod(_sip * 1.64 + i*0.319, 1.0)
		var s := t * (0.58 + 0.42*t)
		var at := span*s + bow*sin(s*PI)
		var tangent := span + bow*PI*cos(s*PI)
		var tint := ACID.lerp(JELLY, s*s)
		var r := (0.069 + 0.042*sin(PI*t)) * (1.0 - 0.17*i) * fade
		r *= 1.0 - smoothstep(0.62, 0.83, s)
		if r <= 0.0:
			continue
		fx.disc(at, r*3.4, Color(tint, 0.49*fade), true)
		fx.bead(at, r, Color(tint, fade), tangent, 1.42)


func _unfurl(fx: Brush, hero: Node3D) -> void:
	fx.position = hero.position
	var t := fx.age / fx.duration
	var fade := 1.0 - smoothstep(0.31, 1.0, t)
	# The leading bud winds up from ground level. The body itself hides the
	# back half, leaving the eyes and leaf visible through the gaps.
	for j in 2:
		var last := Vector3.ZERO
		var edge := Vector3.ZERO
		for i in 17:
			var s := i / 16.0
			var a := j*3.42 + t*7.9 + s*2.66
			var radius := 0.44 + 0.32*sin(PI*minf(1.0, t*1.35+s*0.23))
			var at := Vector3(cos(a)*radius, 0.03+t*1.33+s*0.30+j*0.09, sin(a)*radius)
			var next := fx.up * (s * 0.055 * fade)
			if i > 0:
				var opacity := s*fade * (1.0 - 0.65 * smoothstep(0.35, 0.59, at.z))
				fx.band(last-edge, last+edge, at-next, at+next, Color(JELLY, opacity), Color(ACID, opacity))
			last = at
			edge = next
		fx.disc(last, 0.31, Color(ACID, 0.52 * fade), true)
		fx.glint(last, (0.17 + 0.04*sin(19.0*t)) * fade, Color(PEARL, fade))
