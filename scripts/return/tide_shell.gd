extends "res://scripts/return/sun_prism.gd"
## A scallop marks a spring. Its concentric ripple closes on the moment
## of impact. The same pearl can leave its hinge and follow the slime.

const REACH := 1.53
const RISE := 1.13
const HINGE := Vector3(0,0.14,-1.13)
const SKY := Color("78dcff")
const VIOLET := Color("70558f")
const CORAL := Color("e57671")
const APRICOT := Color("ffbe8e")
var ripple := Node3D.new()
var pearl := Node3D.new()
var charge := 0.0
var _cooldown := 0.0
var _glint := ShaderMaterial.new()
var _foam := StandardMaterial3D.new()


func grow(nacre := {}, pace := Callable()) -> void:
	# Only immutable meshes are shared within the garden. Each spring
	# needs an individual clock, wave material and pearl glow.
	add_child(_crown)
	_crown.position = HINGE
	_crown.rotation.x = 0.33
	_nacre_part(nacre,_crown,_valve)
	if pace.is_valid():
		await pace.call()
	var seat := Node3D.new()
	add_child(seat)
	_nacre_part(nacre,seat,_basin)
	if pace.is_valid():
		await pace.call()
	add_child(ripple)
	ripple.visible = false
	_crest()
	_flush(ripple,_foam)
	_foam.albedo_color = Color("8fded9")
	add_child(pearl)
	pearl.visible = false
	_nacre_part(nacre,pearl,_orb)
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	_glint.shader = preload("res://shaders/return/halo.gdshader")
	_glint.set_shader_parameter("hue",Color(0.27,0.87,1.0,0.68))
	quad.size = Vector2.ONE*2.35
	quad.material = _glint
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pearl.add_child(halo)
	pearl.position = HINGE + Vector3(0,0.72,0.36)


func _nacre_part(nacre: Dictionary, parent: Node3D, build_part: Callable) -> void:
	var key := build_part.get_method()
	if not nacre.has(key):
		build_part.call()
		_flush(parent)
		nacre[key] = parent.get_child(0).mesh
	else:
		var part := MeshInstance3D.new()
		part.mesh = nacre[key]
		parent.add_child(part)


func _valve() -> void:
	# Trace the inside of a rib, roll over its lip, and return on the
	# convex side. Both faces are visible as the empty scallop folds.
	var growth := [0.0,0.13,0.29,0.45,0.55,0.68,0.76,0.81,0.85,0.92,0.959,
		0.992,1.0,0.985,0.94,0.9,0.81,0.75,0.71,0.58,0.43,0.26,0.11,0.0]
	var tones := [INK,VIOLET,Color("9471a6"),Color("dc90aa"),Color("ffa994"),
		Color("ffd1b4"),Color("fff0d4"),Color("ffa784"),CORAL,Color("bb5061"),
		CORAL,APRICOT,PEARL,APRICOT,Color("bc536a"),Color("7d4061"),
		CORAL,APRICOT,Color("e27b77"),Color("a24561"),Color("90527a"),
		Color("b16682"),VIOLET,INK]
	for row in growth.size():
		var v: float = growth[row]
		var outer := smoothstep(11.0,13.0,float(row))
		for i in 89:
			var a := 1.45*(i/44.0-1.0)
			var phase := i*TAU/8.0
			var rib := 0.5-0.5*cos(phase)
			# Intersect each ray from the off-centre hinge with the lower rim.
			var reach := -HINGE.z*cos(a)+sqrt(1.43*1.43-pow(HINGE.z*sin(a),2.0))
			var r := v*(reach+0.13*sqrt(rib)*v+0.021*sin(5*a))
			var bow := sin(PI*v)*(0.38-0.082*a*a)
			var flute := (0.105*rib-0.038)*smoothstep(0.0,0.57,v)
			var p := Vector3(sin(a)*(r+0.33*(1.0-v)),cos(a)*r,
				0.07+v*(0.026*a*a-0.036)-bow-flute-outer*(0.117+0.06*bow))
			var col: Color = tones[row]
			var shade := (1.0-rib)*0.45+0.2*sin(phase)+0.053*sin(14*a)
			col = col.lerp(Color("623462"),clampf(shade,0.0,0.85)*smoothstep(0.0,0.45,v))
			col = col.lerp(Color("fffadc"),0.49*pow(rib,2.0)*v)
			if (row==6 or row==10 or row==16) and i%8==4:
				col = PEARL
			_point(p,col,row,i,89)


func _orb() -> void:
	var view := Vector3(0,0.616,0.788)
	var shine := Vector3(-0.41,0.87,0.28).normalized()
	for row in 23:
		var lat := (row/22.0-0.5)*PI
		for i in 37:
			var a := TAU*(i%36)/36.0
			var n := Vector3(sin(a)*cos(lat),sin(lat),cos(a)*cos(lat))
			var h := n.dot(Vector3(-0.29,0.77,-0.56))
			var col := ICE.lerp(Color("7f71b2"),smoothstep(-0.94,-0.51,h))
			col = col.lerp(SKY,smoothstep(-0.49,-0.06,h))
			col = col.lerp(Color("ffeada"),smoothstep(-0.3,0.58,h))
			col = col.lerp(Color("fff7f2"),0.83*smoothstep(0.7,1.0,n.dot(view)))
			col = col.lerp(PEARL,0.86*pow(1.0-absf(n.dot(view)),3.0))
			col = col.lerp(Color.WHITE,smoothstep(0.94,0.972,n.dot(shine)))
			_point(n*0.31,col,row,i,37)


func _basin() -> void:
	# The ribs of the lower valve show through the water. Start its raised
	# lip outside the playable wave, then bury the foot in the reef.
	var radii := [0.0,0.33,0.76,0.99,1.16,1.24,1.32,1.36,1.4,1.47,1.52,1.55,1.52,1.41]
	var heights := [0.031,0.035,0.034,0.036,0.038,0.038,0.041,0.052,0.095,0.138,0.164,0.138,0.086,-0.028]
	var tints := [Color("252445"),Color("202e56"),Color("234575"),Color("205f85"),
		Color("1d8b98"),Color("3bbdb3"),Color("287f91"),Color("593264"),
		Color("be677e"),APRICOT,PEARL,CORAL,Color("85345d"),INK]
	for row in radii.size():
		for i in 97:
			var a := TAU*(i%96)/96.0
			var phase := 16.0*a+0.41*sin(4.0*a)
			var rib := 0.5+0.5*cos(phase)
			var rim := smoothstep(6.0,10.0,float(row))
			var r: float = radii[row]+rim*(0.147*rib-0.069+0.034*sin(3.0*a))
			var p := Vector3(sin(a)*r,heights[row]+rim*0.075*rib,cos(a)*r)
			var tint: Color = tints[row]
			if row<7:
				tint = tint.lerp(ICE,0.1*rib*minf(1.0,r))
				if row==5 and sin(5*a)+cos(7*a)>0.88:
					tint = ICE
			else:
				tint = tint.lerp(VIOLET,0.58*(1.0-rib))
			tint = tint.darkened(0.38*smoothstep(0.56,1.4,-p.z))
			_point(p,tint,row,i,97)
	# Two lateral hinge wings overlap the wings of the moving fan.
	for side: int in [-1,1]:
		for row in 5:
			var tint: Color = [INK,Color("713867"),CORAL,APRICOT,VIOLET][row]
			for i in 12:
				var u := i/11.0
				var radius := 0.29+u*0.91
				var h: float = [-0.014,0.12,0.24,0.3,0.32][row]
				var z: float = [0.18,0.165,0.11,-0.025,-0.13][row]
				var arch := 0.53+0.65*sin(PI*u)-0.25*u+0.068*sin(22*u)
				var p := Vector3(radius*side,h*arch,HINGE.z+z+0.24*u*u)
				_point(p,tint.lerp(VIOLET,0.49*pow(sin(11*u),2.0)),row,i,12)
	# Flared hinge cupping the pearl.
	for row in 7:
		var radius: float = [0.52,0.54,0.51,0.44,0.38,0.28,0.0][row]
		var tint: Color = [INK,VIOLET,Color("c16488"),CORAL,APRICOT,VIOLET,INK][row]
		for i in 33:
			var a := TAU*(i%32)/32.0
			var h := (0.28+0.046*cos(8*a))*minf(1.0,row*0.25)
			var p := Vector3(radius*sin(a),h-0.022,HINGE.z+0.13+radius*0.48*cos(a))
			_point(p,tint,row,i,33)


func _crest() -> void:
	for row in 5:
		for i in 65:
			var a := TAU*(i%64)/64.0
			var froth := 0.5+0.31*sin(5.0*a)+0.19*cos(11.0*a)
			var r := 0.977+0.023*sin(3.0*a)+0.019*sin(7.0*a)
			r += (row-2)*(0.014+0.029*froth)
			var h := 0.063+(1.0-absf(row-2)*0.5)*(0.012+0.08*froth)
			var p := Vector3(sin(a)*r,h,cos(a)*r)
			var tint: Color = [Color("365376"),SKY,Color.WHITE,PEARL,Color("21979a")][row]
			if row==3:
				tint = ICE.lerp(PEARL,froth)
			_point(p,tint,row,i,65)


func idle() -> void:
	charge = 0.0
	_cooldown = 0.0


func ripple_step(dt: float, p: Vector3, ready: bool, carrying: bool, done: bool, guarded := false) -> bool:
	_clock += dt
	_cooldown = maxf(0.0,_cooldown-dt)
	var pulse := sin(_clock*2.45)
	var gap := p-position
	var distance := gap.slide(UP).length()
	var inside := distance<=REACH and absf(gap.y)<0.15
	if not ready or not inside or carrying or done:
		charge = 0.0
	elif _cooldown<=0.0:
		charge = minf(1.0,charge+dt/RISE)
	var far := smoothstep(2.0,5.5,distance)
	var angle := (-0.11 if ready else 0.08)+0.25*far+0.044*pulse+0.34*charge
	if done or carrying:
		# Fold only after the slime has cleared the mouth.
		angle = lerpf(0.21,1.53,smoothstep(1.7,3.3,distance))
	# Keep the slime in view when approaching the hinge from behind.
	var behind := smoothstep(1.23,1.96,-gap.z)*(1.0-smoothstep(1.46,2.1,absf(gap.x)))
	angle = lerpf(angle,1.53,behind*(1.0-smoothstep(3.9,5.2,-gap.z)))
	_crown.rotation.x = lerp_angle(_crown.rotation.x,angle,1.0-exp(-5.4*dt))
	ripple.visible = not done and not carrying and ready
	var tint := Color("40f4de") if guarded else Color("ffc44e")
	_foam.albedo_color = tint if charge>0 else Color("8fded9")
	_glint.set_shader_parameter("hue",Color(tint,0.95) if charge>0 else Color(0.27,0.87,1.0,0.68))
	var radius := 1.29-1.11*charge if charge>0 else 1.01+0.16*pulse
	ripple.scale = Vector3(radius,1,radius)
	ripple.rotation.y = _clock*0.57
	pearl.visible = not done and (ready or carrying)
	if carrying:
		var offset := Vector3(0.78*cos(_clock*2.2),1.27+pulse*0.14,0.5*sin(_clock*2.2))
		pearl.position = pearl.position.lerp(gap+offset,1.0-exp(-11.0*dt))
	elif pearl.visible:
		var perch := HINGE+Vector3(0,0.84+0.096*pulse,0.48)
		pearl.position = perch.lerp(Vector3(0,0.2,0),charge) + UP*sin(PI*charge)*1.69
	if charge<1.0:
		return false
	charge = 0.0
	_cooldown = 0.38
	return true
