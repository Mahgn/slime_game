extends Node3D
## The flock follows the chapter clock. Birds never claim or consume a berry.
const Pod = preload("res://scripts/return/honey_pod.gd")
const SIDE := [Vector3(-0.49,0,-0.6),Vector3(0.73,0,0.26),Vector3(-0.71,0,0.31)]
const SCATTER := [Vector3(-9,8,-4),Vector3(1,9,-7),Vector3(10,6,-5)]
const BLUE := Color("123056")
const TEAL := Color("0bc2ca")
const MINT := Color("8cfff3")
const GOLD := Color("ffaf25")
const LEMON := Color("fff98d")

class Bird:
	var body := MeshInstance3D.new()
	var wings: Array[MeshInstance3D] = []
	var shade: MeshInstance3D
	var pod: int
	var start: Vector3
	var target: Vector3
	var progress := 1.0
	var duration := 1.0
	var fleeing := false

var _birds: Array[Bird] = []


func build(game) -> void:
	var body := _body()
	var wing := _wing()
	# Two on the western ledge and one across the gap.
	var perches := [game.chase.pods.size()-2,game.chase.pods.size()-1,0]
	for i in SIDE.size():
		var bird := Bird.new()
		bird.pod = perches[i]
		bird.body.mesh = body
		bird.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bird.body)
		bird.target = game.chase.pods[bird.pod].global_position+SIDE[i]+Vector3.UP*0.79
		bird.start = bird.target
		bird.body.global_position = bird.target
		bird.body.rotation.y = atan2(-SIDE[i].x,-SIDE[i].z)
		for side in [-1,1]:
			var feather := MeshInstance3D.new()
			feather.mesh = wing
			feather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			feather.position = Vector3(0.14*side,0.03,-0.04)
			bird.body.add_child(feather)
			bird.wings.append(feather)
		bird.shade = game._shade(0.84)
		bird.shade.reparent(self,false)
		_birds.append(bird)
		_pose(bird,i,0.0,0.0)


func advance(game,dt: float) -> void:
	var chase = game.chase
	if not chase.above():
		hide()
		queue_free()
		return
	var player: Vector3 = game.player.global_position
	for i in _birds.size():
		var bird := _birds[i]
		if not bird.fleeing and chase.phase==chase.Phase.SHADOW and chase.age>0.38+0.12*i:
			bird.fleeing = true
			_fly(bird,bird.body.global_position+SCATTER[i],1.46)
		elif not bird.fleeing and bird.progress>=1.0:
			var fruit: Vector3 = chase.pods[bird.pod].global_position
			if (chase.pulling[bird.pod]>0 or chase.ripe[bird.pod]<0.95
					or player.distance_to(fruit)<1.86 or player.distance_to(bird.target)<1.55):
				var next := _perch(chase,bird,player)
				if next>=0:
					bird.pod = next
					var goal: Vector3 = chase.pods[next].global_position+SIDE[i]+Vector3.UP*0.79
					_fly(bird,goal,0.55+bird.target.distance_to(goal)*0.115)
		bird.progress = minf(1.0,bird.progress+dt/bird.duration)
		_pose(bird,i,game.time,dt)


func _perch(chase,bird: Bird,player: Vector3) -> int:
	var best := -1
	var score := INF
	for i in chase.pods.size():
		var fruit: Vector3 = chase.pods[i].global_position
		if i==bird.pod or fruit.y<3.0 or chase.ripe[i]<0.95 or chase.pulling[i]>0:
			continue
		if player.distance_to(fruit)<2.4:
			continue
		var cost := fruit.distance_to(bird.target)
		if fruit.x<player.x:
			cost += 7.0
		for other in _birds:
			if other.pod==i:
				cost += 12.0
		if cost<score:
			best = i
			score = cost
	return best


func _fly(bird: Bird,goal: Vector3,duration: float) -> void:
	bird.start = bird.body.global_position if bird.fleeing else bird.target
	bird.target = goal
	bird.duration = duration
	bird.progress = 0.0


func _pose(bird: Bird,i: int,clock: float,dt: float) -> void:
	var t := bird.progress
	var u := clock*(4.4+0.18*i)+2.4*i
	var beat := pow(maxf(0.0,sin(u)),3.0)*pow(cos(3.0*u-1.6),4.0)
	var arc := sin(PI*t)
	var air := smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.74,1.0,t))
	var look: Vector3 = -SIDE[i]
	var at := bird.start.lerp(bird.target,smoothstep(0.0,1.0,t))
	if bird.fleeing:
		air = 1.0
		look = SCATTER[i]
	else:
		look = look.lerp(bird.target-bird.start,air)
		beat *= 1.0-air
		at += Vector3.UP*(arc*(1.15+0.25*i)+0.04*sin(1.87*u)-0.115*beat)
		at -= SIDE[i]*0.095*beat
		at.z += arc*0.52*(i-1)
	var yaw := lerp_angle(bird.body.rotation.y,atan2(look.x,look.z),1.0-exp(-dt*14.0))
	var pitch := 0.06+0.38*beat-0.31*air*cos(PI*t)
	bird.body.global_position = at
	bird.body.rotation = Vector3(-0.6 if bird.fleeing else pitch,yaw,0.075*sin(u))
	var fold := (1.0-air)*0.98
	var flap := sin(u*8.7)*(0.33+0.83*air)-0.16
	for j in 2:
		var sign_x := float(j*2-1)
		var turn := Basis(Vector3.UP,sign_x*fold)*Basis(Vector3.BACK,sign_x*flap)
		bird.wings[j].basis = turn*Basis.from_scale(Vector3(sign_x,1,1))
	bird.shade.visible = not bird.fleeing and air<0.98
	bird.shade.scale = Vector3.ONE*maxf(0.01,1.0-air)
	bird.shade.global_position = Vector3(at.x,4.023,at.z)


# The body and wings use the same unlit vertex colours as the fruit.
func _body() -> ArrayMesh:
	var skin := Pod.PodMesh.new()
	for row in 11:
		var v := PI*(row/10.0-0.5)
		for col in 17:
			var a := TAU*col/16.0
			var n := Vector3(cos(a)*cos(v),sin(v),sin(a)*cos(v))
			var tint := TEAL.lerp(MINT,smoothstep(-0.9,0.4,n.z-n.y*0.6))
			tint = tint.lerp(BLUE,smoothstep(-0.3,0.87,n.y-n.z*0.74))
			skin.point(n*Vector3(0.203,0.225,0.245),tint,row,col,17)
	for s in [-1,1]:
		var eye := Vector3(s*0.135,0.064,0.156)
		_plume(skin,eye-Vector3.UP*0.057,eye+Vector3.UP*0.057,0.045,0.045,Color("111632"),BLUE)
		_plume(skin,Vector3(0,0,-0.12),Vector3(s*0.115,0.075,-0.47),0.073,0.04,BLUE,TEAL)
	_plume(skin,Vector3(0,0.01,0.18),Vector3(0,-0.042,0.45),0.067,0.052,GOLD,LEMON)
	_plume(skin,Vector3(0,0.12,0.11),Vector3(0,0.36,-0.13),0.089,0.066,GOLD,LEMON)
	return skin.finish()


func _wing() -> ArrayMesh:
	var skin := Pod.PodMesh.new()
	for i in 3:
		var tip := Vector3(0.445-i*0.08,-0.03*i,-0.026-i*0.102)
		_plume(skin,Vector3.ZERO,tip,0.084,0.037,BLUE,MINT if i==0 else TEAL)
	return skin.finish()


func _plume(skin: Pod.PodMesh,root: Vector3,tip: Vector3,width: float,height: float,a: Color,b: Color) -> void:
	var axis := (tip-root).normalized()
	var side := Vector3.RIGHT if absf(axis.y)>0.98 else axis.cross(Vector3.UP).normalized()
	var normal := side.cross(axis)
	for row in 7:
		var t := row/6.0
		var radius := sin(PI*t)*(1.37-0.74*t)
		for col in 9:
			var angle := TAU*col/8.0
			var rim := side*width*cos(angle)+normal*height*sin(angle)
			skin.point(root.lerp(tip,t)+rim*radius,a.lerp(b,t),row,col,9)
