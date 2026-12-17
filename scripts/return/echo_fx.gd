extends "res://scripts/return/bloom.gd"
## Warnings and eruptions use the combat clock and the same footprint.

const EMBER := Color("ff5d34")
const SUN := Color("ffc44e")
const FOAM := Color("78dcff")
const LILAC := Color("c188ff")
const UP := Vector3.UP
const WIND := 0.65
const HALF_WIDTH := 0.9

var _shell: Brush
var _wearer: Node3D


func setup() -> void:
	_ink.render_priority = 1


func _effect(at: Vector3, duration: float, painter: Callable) -> Brush:
	var fx := _spawn(to_local(at), duration, painter)
	fx.set_process(false)
	return fx


# EchoSkills.reaches tests the same layer and floor samples for each target.
# Clip the painted centreline once when each warning or eruption starts.
func _span(at: Vector3, dir: Vector3, limit := 5.0) -> float:
	var space := get_world_3d().direct_space_state
	var head := at + UP*0.53
	var ray := PhysicsRayQueryParameters3D.create(head, head + dir*limit, 1)
	var hit := space.intersect_ray(ray)
	var span := limit if hit.is_empty() else head.distance_to(hit.position)
	for i in ceili(span*2.0):
		var point := at + dir*(i*0.5 + 0.24)
		ray.from = point + UP*0.26
		ray.to = point - UP*0.26
		if space.intersect_ray(ray).is_empty():
			return i*0.5
	return span


func line(at: Vector3, dir: Vector3, enemy: bool, telegraph: bool, limit := 5.0) -> void:
	var span := _span(at, dir, limit)
	if span < 0.05:
		return
	var pigment := EMBER if enemy else LILAC
	if telegraph:
		var path := _effect(at + UP*0.046, WIND if enemy else 0.35, _rift.bind(dir, pigment, span))
		if enemy:
			path.set_meta(&"caster", at)
	else:
		_effect(at + UP*0.036, 0.51, _eruption.bind(dir, pigment, enemy, span))


func lane(at: Vector3,dir: Vector3,span: float) -> void:
	var path := _effect(at+UP*0.05,WIND,_charge.bind(dir,span))
	path.set_meta(&"caster",at)

func _charge(fx: Brush,dir: Vector3,span: float) -> void:
	var t := fx.age/fx.duration
	var side := UP.cross(dir)
	var reach := dir*span
	var edge := side*1.04
	var fill := Color(EMBER,0.12+0.12*t)
	fx.band(-edge,edge,reach-edge,reach+edge,fill,fill)
	for s in [-1,1]:
		var a: Vector3 = edge*s
		fx.band(a,a*0.93,reach+a,reach+a*0.93,Color(EMBER,0.24),EMBER)
		# A pair of amber chevrons runs down the path of the rush.
		for i in 2:
			var tip := reach*(0.62+0.38*t)-dir*(0.61*i)
			var wing := tip-dir*0.42+a*0.59
			fx.band(tip,tip-dir*0.15,wing,wing-dir*0.08,SUN.lerp(PEARL,t),EMBER)

func wave(at: Vector3, radius: float, telegraph: bool) -> void:
	var ring := _effect(at + UP*0.05, WIND if telegraph else 0.37, _surf.bind(radius, telegraph))
	if telegraph:
		ring.set_meta(&"caster", at)


func rebound(at: Vector3, dir: Vector3, span: float) -> void:
	var reach := _span(at, dir, span)
	if reach >= 0.05:
		_effect(at + UP*0.05, 0.36, _backwash.bind(dir, reach))


func _backwash(fx: Brush, dir: Vector3, span: float) -> void:
	var t := fx.age / fx.duration
	var flank := UP.cross(dir)*HALF_WIDTH
	# The hit is immediate. Light the full lane before the foam rolls out.
	var glow := Color(SUN, 0.36*(1.0 - smoothstep(0.0, 0.8, t)))
	for side: float in [-1.0, 1.0]:
		var edge := flank*side
		fx.band(Vector3.ZERO, edge, dir*span, dir*span+edge, glow, Color(SUN, 0.0))
	var count := ceili(span/1.85)
	var stride := span/count
	for i in count:
		var beat := clampf((t - 0.12*i/count)/0.88, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.22, 1.0, beat)
		var front := stride*(i + 1.0 - 0.74*(1.0-beat)*(1.0-beat))
		var foam := Color(FOAM, 0.95*fade)
		var gold := Color(SUN, 0.84*fade)
		var tip := Vector3.ZERO
		var lip := Vector3.ZERO
		var tail := Vector3.ZERO
		for j in 13:
			var x := (j-6)/6.0
			var z := front - minf(front*0.7, 0.52)*x*x
			var p := dir*z + flank*x
			var height := (0.25 - 0.16*x*x + 0.04*sin(j*1.6+i+beat*6.0))*fade
			var q := p - dir*minf(z, 0.11) + UP*height
			var r := p - dir*minf(z, 0.68*stride)
			if j > 0:
				fx.band(lip, tail, q, r, gold, Color(SUN, 0.0))
				fx.band(lip, tip, q, p, Color(PEARL, fade), foam)
			if (j+i)%5 == 2:
				fx.glint(q+UP*height*beat, 0.115*fade, Color(PEARL, fade))
			tip = p
			lip = q
			tail = r


func cancel_warning(at: Vector3) -> void:
	# Casters stay planted during the warning.
	for fx: Brush in get_children():
		if fx.has_meta(&"caster") and at.is_equal_approx(fx.get_meta(&"caster")):
			fx.hide()
			fx.queue_free()


func guard(body: Node3D, enabled: bool) -> void:
	if is_instance_valid(_shell):
		_shell.hide()
		_shell.queue_free()
		_shell = null
	_wearer = body if enabled else null
	if is_instance_valid(_wearer):
		_shell = _effect(_wearer.global_position + UP*0.47, 0.0, _plates)


# A broken arc only covers the face that turned towards the first hit.
func brace(bug) -> void:
	if not is_instance_valid(bug.guard_arc) or bug.guard_arc.is_queued_for_deletion():
		bug.guard_arc = _effect(bug.body.position,0.0,_arc.bind(bug))


func _arc(fx: Brush,bug) -> void:
	if bug.brace<=0 or bug.life<=0 or not is_instance_valid(bug.body):
		fx.hide()
		fx.queue_free()
		# Close the ImmediateMesh surface opened by Brush.paint.
		fx.disc(Vector3.ZERO,0.001,Color.TRANSPARENT,false,3)
		return
	fx.global_position = bug.body.global_position
	var strength := minf(1.0,bug.brace*4.0)
	var reach := 1.05+0.12*exp(-fx.age*9.0)
	var center := UP*(0.66+0.045*sin(fx.age*5.0))
	for side in [-1,0,1]:
		var last := Vector3.ZERO
		var bottom := Vector3.ZERO
		for i in 7:
			var a := float(side)*0.55+(i-3)*0.081
			var n: Vector3 = bug.guard_dir.rotated(UP,a)
			var h := 0.38-0.18*absf(a)-absf(i-3)*0.032
			var lip := center+n*reach+UP*h
			var foot := center+n*(reach-0.09)-UP*h
			if i:
				fx.band(last,bottom,lip,foot,Color(SUN,0.39*strength),Color(SUN,0.035*strength))
				fx.band(last,last-UP*0.045,lip,lip-UP*0.045,Color(PEARL,strength),Color(SUN,strength))
			if i==3 and side==0:
				fx.glint(lip-UP*0.13,0.16,Color(PEARL,strength))
			last = lip
			bottom = foot


func advance(dt: float) -> void:
	if dt <= 0.0:
		return
	if is_instance_valid(_shell):
		if is_instance_valid(_wearer):
			_shell.global_position = _wearer.global_position + UP*0.47
		else:
			guard(null, false)
	for fx: Brush in get_children():
		if not fx.is_queued_for_deletion():
			fx._process(dt)


func clear() -> void:
	_wearer = null
	_shell = null
	for fx in get_children():
		fx.hide()
		fx.queue_free()


func _rift(fx: Brush, dir: Vector3, tint: Color, span: float) -> void:
	var t := fx.age / fx.duration
	var flank := UP.cross(dir)
	var edge := flank*HALF_WIDTH
	var reach := dir*span
	var fill := Color(tint, 0.19 + t*0.15)
	fx.band(-edge, edge, reach-edge, reach+edge, fill, fill)
	for s: float in [-1.0, 1.0]:
		var a := edge*s
		var b := a - s*flank*0.086
		fx.band(a, b, a+reach, b+reach, tint, Color(tint, 0.0))
		var inner := a*(1.0-t)
		fx.band(inner, inner*0.77, inner+reach, inner*0.77+reach, Color(SUN, t), Color(tint, 0))
	fx.band(reach-edge, reach-edge-dir*0.085, reach+edge, reach+edge-dir*0.085, tint, Color(tint, 0))
	# Follow the crooked seam with light from the caster to the last tooth.
	var p := Vector3.ZERO
	for i in range(1, 21):
		var q := reach*(i*0.05) + flank*(0.122*sin(i*2.35))
		var width := flank*(0.029 + 0.065*t)
		var hot := tint.lerp(PEARL, smoothstep(i*0.041, i*0.041+0.18, t))
		fx.band(p-width, p+width, q-width, q+width, hot, hot)
		if i % 4 == 2:
			fx.glint(q, 0.085+0.13*t, hot)
		p = q


func _eruption(fx: Brush, dir: Vector3, tint: Color, enemy: bool, span: float) -> void:
	var flank := UP.cross(dir)
	var root := Color("762538") if enemy else Color("423478")
	var shine := Color("ffec94") if enemy else Color("fae3ff")
	for i in ceili(span-0.18):
		var segment := minf(1.0,span-i)
		var t := clampf((fx.age - 0.013*i*minf(1.0,5.0/span)) / 0.45, 0.0, 1.0)
		var rise := 1.0 - pow(1.0 - minf(1.0, t*4.3), 3)
		var fade := 1.0 - smoothstep(0.34 + 0.072*sin(i), 1.0, t)
		var base := dir*(i+segment*0.5) + flank*(0.12*sin(i*2.3))
		var height := segment*rise*fade*(1.27 + 0.226*sin(i*2.65))
		var tip := base + (UP + dir*0.22 + flank*(0.21*sin(i*4.36)))*height
		var size := 0.415*fade*segment
		var crest := Color(shine, fade)
		var body := Color(tint, fade)
		fx.disc(base+UP*0.05, 0.76*fade*segment, Color(tint, 0.65*fade), true)
		for j in 6:
			var a := TAU*j/6 + i
			var b := a + TAU/6
			var first := base + (dir*cos(a) + flank*sin(a))*size
			var second := base + (dir*cos(b) + flank*sin(b))*size
			var mid_a := first.lerp(tip, 0.3) + (first-base)*0.15
			var mid_b := second.lerp(tip, 0.3) + (second-base)*0.15
			var face := body.lerp(Color(root, fade), 0.33 + 0.28*cos(a*3.0))
			fx.band(first, mid_a, second, mid_b, Color(root, fade), face)
			fx.band(mid_a, tip, mid_b, tip, face, crest)
		fx.glint(tip, 0.19*fade, crest)
		for s: float in [-1.0, 1.0]:
			var drift := flank*s*(0.38 + 0.42*t)
			var p := base + drift + UP*(2.68*t*(1.0-t))
			fx.drop(p, 0.062*fade, body, -drift*0.23 + UP*((t-0.42)*0.51))


func _surf(fx: Brush, radius: float, warning: bool) -> void:
	var t := fx.age / fx.duration
	var fade := 1.0 if warning else 1.0 - smoothstep(0.02, 1.0, t)
	var light := Color(SUN.lerp(PEARL, t if warning else 1.0), fade)
	var heat := Color(EMBER, fade)
	for i in 64:
		var a := Vector3.BACK.rotated(UP, TAU*i/64)
		var b := Vector3.BACK.rotated(UP, TAU*(i+1)/64)
		var p := a*radius
		var q := b*radius
		var inner := 0.14 if warning else 0.64
		fx.band(p, p-a*inner, q, q-b*inner, heat, Color(EMBER, 0))
		if warning:
			var veil := Color(EMBER, 0.125 + 0.102*t)
			fx.band(p, Vector3.ZERO, q, Vector3.ZERO, veil, Color(EMBER, 0.052))
			fx.band(p*t, p*t-a*0.084*t, q*t, q*t-b*0.084*t, light, Color(SUN, 0.07))
		else:
			var crest := UP*0.34*fade
			fx.band(p, p+crest, q, q+crest, light, Color(EMBER, 0))
			if i % 4 == 0:
				fx.glint(p+crest*(0.69+0.59*sin(i*2.5)), 0.158*fade, light)


# Translucent scalloped plates sweep up over the slime. Only the outside
# lip and two glints are opaque, leaving the face and aiming direction clear.
# An incomplete reflection of the carapace on the rim of a spring or a socket.
# Never surrounds the slime, so only the real guard can look like protection.
func shell_echo(at: Vector3) -> void:
	_effect(at+UP*0.095,0.72,_rim)

func _rim(fx: Brush) -> void:
	var t := fx.age/fx.duration
	var fade := sin(PI*t)
	for i in 8:
		var angle := i*TAU/8 + t*0.5
		var height := 0.66*fade*(0.83+0.17*cos(angle*3.0))
		var a := Vector3.BACK.rotated(UP,angle-0.31)*1.3
		var b := Vector3.BACK.rotated(UP,angle+0.31)*1.3
		var c := Vector3.BACK.rotated(UP,angle)*1.07+UP*height
		var hot := Color(SUN.lerp(PEARL,0.62),0.9*fade)
		fx.band(c,a,c,b,Color(SUN,0.66*fade),Color(SUN,0.07*fade))
		for p in [a,b]:
			fx.band(c,c-UP*0.063,p,p-UP*0.023,hot,Color(SUN,0.28*fade))
		if i%2==0:
			fx.glint(c,0.092*fade,hot)

func _plates(fx: Brush) -> void:
	var open := smoothstep(0.0, 0.145, fx.age)
	var radius := 0.64 + 0.243*open + 0.025*sin(fx.age*8.0)
	var turn := fx.age*1.35
	for i in 8:
		var angle := i*TAU/8 + turn
		var hue := SUN.lerp(PEARL, 0.49 + 0.39*cos(angle*2.0))
		var first := Vector3.ZERO
		var last := Vector3.ZERO
		for j in 9:
			var t := j/8.0
			var width := 0.365 - 0.233*t*t*t
			var lift := t*1.68*open - 0.43
			var r := radius*cos(lift)
			var arc := UP*(radius*sin(lift))
			var a := arc + Vector3.BACK.rotated(UP, angle-width)*r
			var b := arc + Vector3.BACK.rotated(UP, angle+width)*r
			if j > 0:
				var opacity := 0.19 if j < 8 else 0.72
				fx.band(first, last, a, b, Color(SUN, opacity), Color(hue, opacity*0.46))
				fx.band(first, first.lerp(last, 0.063), a, a.lerp(b, 0.063), Color(hue, 0.75), Color(hue, 0.09))
			if j == 2 and i%4 == 0:
				fx.glint(a, 0.138, PEARL)
			first = a
			last = b
