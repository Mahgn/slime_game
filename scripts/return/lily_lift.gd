extends Node3D
## A return ride along the outside of the cliff. Both berths sit level with
## the stone. The player stands on the moving body and can jump at any time.
const Lily = preload("res://scripts/return/lily.gd")
const LOW := Vector3(-47.58,-4.2,-41)
const HIGH := Vector3(-50.92,0,-43.23)
const RADIUS := 1.77
const TRAVEL := 2.45
const HOLLOW := Rect2(-60,-47,15,13)
const HUE := Color("9ffff0")
var deck := AnimatableBody3D.new()
var _leaf := MeshInstance3D.new()
var _sparks: Array[Node3D] = []
var _age := 0.0
var _phase := 0.0
var _away := 0.0
var rising := false

func build(garden) -> void:
	deck.position = LOW
	deck.collision_mask = 0
	add_child(deck)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS
	cylinder.height = 0.28
	var shape := CollisionShape3D.new()
	shape.position.y = -0.14
	shape.shape = cylinder
	deck.add_child(shape)
	_leaf.mesh = Lily.pad(RADIUS,0.0,true)
	deck.add_child(_leaf)
	for i in 12:
		var spark: Node3D = garden._gem(deck,Vector3.ZERO,Vector3(0.026,0.05,0.026),HUE)
		var glow: Node3D = garden.halo(Vector3.ZERO,Color(HUE,0.7),0.66)
		glow.reparent(spark,false)
		spark.scale = Vector3.ONE
		_sparks.append(spark)
	_animate()

func over_hollow(world: Vector3) -> bool:
	var p := to_local(world)
	return HOLLOW.has_point(Vector2(p.x,p.z))

func frame_garden(world: Vector3, focus: Vector3) -> Vector3:
	var p := to_local(world)
	if p.x > -42 or p.z < -53:
		return focus
	var approach := smoothstep(42,49,-p.x)*smoothstep(-49.6,-45.15,p.z)
	var depth := clampf(p.y/LOW.y,0.0,1.0)
	# Look over the lip before takeoff. Follow the actual descent, leaving
	# the usual damped reaction to jumps on either deck.
	focus.y += approach*0.84*LOW.y*depth
	focus.z += approach*lerpf(5.65,0.75,depth)
	return focus

func riding_step(player: CharacterBody3D, step: Vector3) -> Vector3:
	if rising and _phase<1.0 and player.is_on_floor():
		var offset := to_local(player.global_position)-deck.position
		if absf(offset.y)<0.14 and offset.slide(Vector3.UP).length()<RADIUS:
			# Retain steering while easing sustained input towards the rim.
			step *= 1.0-smoothstep(0.12,0.86,offset.dot(step))
	return step

func advance(game,dt: float) -> void:
	var p := to_local(game.player.global_position)
	if _phase==0.0 and p.distance_squared_to(LOW)>22.0*22.0:
		return
	_age += dt
	var offset := p-deck.position
	var distance := Vector2(offset.x,offset.z).length()
	var aboard: bool = game.player.is_on_floor() and absf(offset.y)<0.13
	if not rising and aboard and distance<1.10:
		rising = true
		_away = 0.0
		game.fx.burst(deck.global_position,HUE,0.48)
		game._sound("absorb",-9)
	if rising:
		if _phase<1.0:
			_phase = minf(1.0,_phase+dt/TRAVEL)
			if _phase==1.0:
				game.fx.burst(deck.global_position,HUE,0.41)
		else:
			# Wait through jumps on the pad. Send it back once the passenger
			# has stepped ashore, fallen, or returned to the lower garden.
			_away = _away+dt if distance>RADIUS+0.42 or p.y< -0.7 else 0.0
			if _away>0.42:
				rising = false
	elif _phase>0.0:
		_phase = maxf(0.0,_phase-dt/1.76)
	var next := LOW.lerp(HIGH,smoothstep(0.23,1.0,_phase))
	next.y = lerpf(LOW.y,HIGH.y,smoothstep(0.0,0.93,_phase))
	deck.position = next
	_animate()

func _animate() -> void:
	_leaf.rotation.z = 0.012*sin(_age*1.83)
	_leaf.rotation.x = 0.011*cos(_age*1.28)
	for i in _sparks.size():
		var u := fposmod(_age*(0.42+0.03*(i%4))+i*0.618,1.0)
		var a := i*2.4+u*1.5+_age*0.54
		var r := 1.46+0.16*sin(i*3.1+u*4.5)
		var spark := _sparks[i]
		spark.position = Vector3(r*cos(a),0.06+u*1.95,r*sin(a))
		spark.scale = Vector3(0.048,0.088,0.048)*maxf(0.001,sin(u*PI))
