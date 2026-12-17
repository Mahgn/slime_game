extends "res://scripts/return/bloom.gd"
## After the first meal the slime echoes the hunter's intake. Only the two
## thickets on this bank answer it. The regular projectile still owns the hit.

var aimed: StaticBody3D
var pulse := 0.0
var _sap := ShaderMaterial.new()
var _wood: MeshInstance3D
var _mouth: Brush
var _age := 0.0
var _echo := 0.0
var _focus := 0.0
var _size := 0.0
var _dir := Vector3.RIGHT


func _init() -> void:
	super()
	_sap.shader = preload("res://shaders/return/sap.gdshader")


func rebuff(game, at: Vector3) -> void:
	game._sound("deflect",-6,at)
	game.fx.burst(at,game.WARM,0.42)
	_echo = 1.0


func _target(game, at: Vector3) -> StaticBody3D:
	if not game.mouse_active:
		return null
	var hit: Dictionary = game._ray(at,at+game.facing*11.0,13)
	if hit.is_empty() or not hit.collider.has_meta("cover"):
		return null
	if game.chase._first_pod(at,hit.position,game.chase.SHOT_RADIUS)>=0:
		return null
	return hit.collider


func _light(gate: StaticBody3D) -> void:
	if is_instance_valid(_wood):
		if gate and gate.is_ancestor_of(_wood):
			return
		_wood.material_overlay = null
		_wood = null
	if gate:
		_wood = gate.find_child("Amber Thicket",true,false)
		_wood.material_overlay = _sap


func advance(game, dt: float, travel: Vector3) -> void:
	var at: Vector3 = game.player.position+game.OFFSET
	var ready := 1.0-smoothstep(0.0,0.54,game.shot_cd)
	if _age<0.32 and _age+dt>=0.32 and game.shot_cd<=0.0:
		game._sound("enemy_charge",-12,at).pitch_scale = 1.38
	_age += dt
	_echo = move_toward(_echo,0.0,dt*1.35)
	var breath := fmod(_age,3.8)
	var inhale := smoothstep(0.15,0.59,breath)*(1.0-smoothstep(0.63,1.36,breath))
	aimed = _target(game,at) if ready>0 and game.fall<=0 else null
	var roots: StaticBody3D = game.chase.roots if is_instance_valid(game.chase.roots) else null
	var gate := aimed
	if not gate and roots and roots in game.gates:
		gate = roots
	_light(gate)
	# Don't keep asking for a second shot when the path is already open.
	if not gate and _age>1.4:
		pulse = 0.0
		_focus = 0.0
		_mouth.hide()
		return
	pulse = maxf(inhale,_echo)*ready
	_focus = move_toward(_focus,1.0 if aimed else 0.0,dt*5.0)
	if gate:
		var answer := smoothstep(0.55,0.98,breath)*(1.0-smoothstep(1.0,1.78,breath))
		_sap.set_shader_parameter("sap_time",_age)
		_sap.set_shader_parameter("strength",maxf(maxf(answer*0.68,_echo),_focus)*ready)

	if travel.length()<=0.18 and game.player.is_on_floor() and game.cast<=0 and game.charge<=0:
		if aimed:
			game.gaze = game.facing
		elif _age<1.22 and gate:
			game.gaze = (gate.position-at).slide(Vector3.UP).normalized()
	_dir = game.gaze
	_size = smoothstep(0.1,0.49,_age)*ready*(0.058+0.12*maxf(pulse,_focus))
	if not _mouth:
		_mouth = _spawn(at,0,_draw_acid)
		_mouth.set_process(false)
	_mouth.visible = _size>0.01 and game.fall<=0 and (gate!=null or game.shot_cd<=0)
	if _mouth.visible:
		_mouth.position = at
		_mouth.paint()


func _draw_acid(fx: Brush) -> void:
	var view := fx.right.cross(fx.up)
	var center := view*0.72+_dir.slide(view)*(0.36+0.22*_focus)-fx.up*0.07
	center += fx.up*0.025*sin(8.0*_age)
	fx.disc(center,3.2*_size,Color(ACID,0.49),true,18)
	fx.bead(center,_size,ACID,_dir,1.08)
	fx.glint(center+(fx.up-fx.right)*_size*0.51,_size*0.54,PEARL)
	for i in 3:
		var u := fmod(_age*1.58+i*0.33,1.0)
		var offset := (_dir*0.78+fx.up*(0.46 if i%2 else -0.39))*(1.0-u*u)
		var t := sin(PI*u)*maxf(pulse,_focus)
		if t>0.05:
			fx.drop(center+offset,_size*t*0.32,Color(ACID,t),offset*0.29)


func finish() -> void:
	_light(null)
	aimed = null
	pulse = 0.0
	if _mouth:
		_mouth.queue_free()
		_mouth = null
