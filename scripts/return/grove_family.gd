extends Node3D
## Only the family moves here. The bell owns the attempt and each lily still
## needs a real shot, even when the scout has spotted the next flower.
const Bloom = preload("res://scripts/return/bloom.gd")
const AMBER := Color("ffb540")
const ROSE := Color("ff86ba")
const COVER := Vector3(1.42,0,3.10)
var spent := false
var side := 0
var noticed := 0
var _from: Array[Vector3] = []
var _to: Array[Vector3] = []
var _progress := [1.0,1.0,1.0]
var _catch := 0.0
var _cheer := 0.0


func build(game) -> void:
	for seat in game.route.SEATS:
		_from.append(seat)
		_to.append(seat)


func protect(game) -> bool:
	if spent or game.grove.active!=0:
		return false
	spent = true
	_catch = 0.55
	var origin: Vector3 = game.family[0].flower_point()
	var center: Vector3 = game.player.position+game.OFFSET
	var incoming: Vector3 = game.route.GLADE+game.grove.BELLS[0]-center
	game.fx.burst(origin,AMBER,0.82)
	game.fx._spawn(center,0.68,_shield.bind(origin-center,incoming.slide(Vector3.UP).normalized()))
	game._sound("guard",-4)
	return true


func follow(game,dt: float) -> void:
	var grove = game.grove
	var seats: Array = game.route.SEATS
	var shelter: bool = grove.active==0 and not grove.tuned[0]
	var brace := 0.0
	if shelter and grove.phase==grove.Phase.CHARGE:
		brace = smoothstep(0.44,1.0,grove.elapsed/grove.WIND)*0.84
	_catch = maxf(0.0,_catch-dt)
	_hop(game,0,COVER if shelter or _catch>0.0 else seats[0],grove.BELLS[0],brace,dt)
	_hop(game,2,seats[2],COVER,0.46 if shelter else 0.0,dt)

	var p: Vector3 = game.player.position-game.route.GLADE
	if grove.complete():
		side = 0
	elif grove.tuned[0] and grove.bank==0:
		if grove.tuned[1] or grove.tuned[2]:
			side = 1 if grove.tuned[1] else -1
		elif absf(p.x)>1.8:
			side = signi(roundi(p.x))
	_cheer = maxf(0.0,_cheer-dt)
	if side==0:
		_hop(game,1,seats[1],grove.BELLS[0],0.0,dt)
		return

	var first := 0 if side<0 else 2
	var bud: Vector3 = grove.LEAVES[first]
	var next: Vector3 = grove.LEAVES[first+1]
	# Stay behind the landing arrow, away from the jumping lane.
	var perch := Vector3(side*5.49,0,bud.z-1.11)
	var look := bud
	for i in range(first,first+2):
		var lily = grove.lilies[i]
		if not lily.opened and not lily.blooming:
			continue
		if i==first:
			look = next
		if noticed & (1<<i):
			continue
		noticed |= 1<<i
		_cheer = 0.38
		game.fx.burst(game.family[1].flower_point(),ROSE,0.56)
		var far = grove.lilies[first+1]
		if i==first and not far.opened and not far.blooming:
			game.fx._spawn(game.route.GLADE+bud+Vector3.UP*0.68,0.82,_pollen.bind(next-bud))
	_hop(game,1,perch,look,0.12+0.07*sin(game.time*4.6) if _cheer<=0.0 else 0.0,dt)


# Finish a leap before turning, including when the player changes their mind.
func _hop(game,i: int,goal: Vector3,look: Vector3,brace: float,dt: float) -> void:
	var base: Vector3 = game.route.GLADE
	if _progress[i]>=1.0:
		_from[i] = _to[i]
		if _from[i].is_equal_approx(goal):
			var bounce := 0.0
			if i==0 and _catch>0.0:
				bounce = 1.0-_catch/0.55
			elif i==1 and _cheer>0.0:
				bounce = 1.0-_cheer/0.38
			game.family_hop(i,base+goal,base+(goal if bounce>0.0 else look),bounce,dt,brace)
			return
		# A shortcut between the banks would go right through the bell.
		var target := goal
		if i==1 and _from[i].x*goal.x<0.0 and _from[i].z<1.3 and goal.z<1.3:
			target = Vector3(0,0,1.35)
		var legs := ceili(_from[i].distance_to(target)/2.75)
		_to[i] = _from[i].lerp(target,1.0/maxi(1,legs))
		_progress[i] = 0.0
	_progress[i] = minf(1.0,_progress[i]+dt/(0.34 if i==1 else 0.41))
	game.family_hop(i,base+_from[i],base+_to[i],_progress[i],dt)


func _shield(fx: Bloom.Brush,source: Vector3,towards: Vector3) -> void:
	var t := fx.age/fx.duration
	var fade := 1.0-smoothstep(0.39,1.0,t)
	var reach := 0.76+0.35*smoothstep(0.0,0.34,t)
	var last := Vector3.ZERO
	var foot := Vector3.ZERO
	for i in 25:
		var a := (i-12)*0.104
		var ray := towards.rotated(Vector3.UP,a)
		var tip := ray*reach+Vector3.UP*(0.62-0.34*a*a)
		var low := ray*(reach-0.09)-Vector3.UP*0.45
		if i:
			fx.band(last,foot,tip,low,Color(AMBER,0.52*fade),Color(AMBER,0.0))
			fx.band(last,last-Vector3.UP*0.065,tip,tip-Vector3.UP*0.065,
					Color(Bloom.PEARL,fade),Color(AMBER,fade))
		if i%6==0:
			fx.glint(tip,fade*(0.26 if i==12 else 0.13),Color(Bloom.PEARL,fade))
		last = tip
		foot = low
	# A brief trail connects the intercepted wave to the older slime.
	for i in 19:
		var u := clampf(t*3.1-i*0.041,0.0,1.0)
		var point := source.lerp(towards*reach,u)+Vector3.UP*3.2*u*(1.0-u)
		fx.disc(point,0.115,Color(AMBER,sin(PI*u)*0.85),true)


func _pollen(fx: Bloom.Brush,span: Vector3) -> void:
	for i in 10:
		var t := clampf(fx.age/fx.duration*1.35-i*0.038,0.0,1.0)
		var glow := sin(PI*t)
		var point := span*t+Vector3.UP*(0.86+0.18*cos(i*2.7))*glow
		fx.disc(point,0.17,Color(ROSE,glow),true)
		fx.glint(point,0.09*glow,Bloom.PEARL)
