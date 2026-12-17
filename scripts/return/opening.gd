extends Node3D
## The same three slimes live above the waterfall and travel through the chapter.
## All timing comes from the route's physics step, including the little light.
const Dawn = preload("res://scripts/return/dawn_garden.gd")
const STRIKE := 2.0
const HOME := Vector3(0.06,2.9,-2.58)
const FOOT := Vector3(-3.43,0,3.40)
const ROOT := Vector3(10.6,1.43,-0.37)
const NEST := [Vector3(-2.87,2.9,-2.67),Vector3(-1.30,2.9,-3.61),Vector3(-1.04,2.9,-2.37)]
const LIP := Vector3(-1.76,2.9,-1.47)
const SHELTER := [Vector3(-2.65,2.9,-2.45),Vector3(1.13,2.9,-3.81),Vector3(-1.71,2.9,-1.92)]
const REUNION := [Vector3(-3.02,2.9,-2.60),Vector3(-1.64,2.9,-4.29),Vector3(-0.49,2.9,-1.97)]
const LEAP_AT := [0.88,1.05,0.43]
var plants: Array[Dawn.Sprig] = []
var leaves := Dawn.foliage()
var petals: ArrayMesh
var gift := preload("res://scripts/return/pollen.gd").new()
var bolt := preload("res://scripts/return/lightning.gd").new()
var struck := false
var restored := false
var helped := false
var gloom := 0.0
var _age := 0.0
var _carry := 0.0
var _since := 0.0
var _send := 0.0
var _from: Vector3


func _init() -> void:
	add_child(bolt)
	add_child(gift)


func build(game) -> void:
	gift.build(game)
	petals = Dawn.petal_form()
	for i in 2:
		var sprig := Dawn.Sprig.new()
		add_child(sprig)
		sprig.grow(game,petals,leaves,4+i)
		sprig.position = HOME if i==0 else FOOT
		plants.append(sprig)
		_flower(i,1.0 if i==0 else 0.06,0.0)
	for i in 3:
		game.family[i].position = NEST[i]
		game.family_shades[i].position = NEST[i]+Vector3.UP*0.022


func _flower(i: int, opened: float, wilt: float) -> void:
	plants[i].revive(4+i,1.49 if i==0 else 1.11,opened,wilt)


func _flight(game, a: Vector3, b: Vector3, t: float, height: float) -> void:
	gift.fly(game,a,b,t,height,1.48 if a.z<0.0 and b.z>0.0 else 0.31)


func advance(game,dt: float) -> void:
	if not restored:
		# A running start brings the storm forward while the bank is in frame.
		var before := _age
		_age += dt*(1.0+0.76*smoothstep(0.25,1.35,game.player.position.x-game.SPAWN.x))
		if before<4.2:
			_storm(game,before,dt)
		if game.acid and game.gates.is_empty():
			_carry += dt
			_flight(game,ROOT,game.slime.flower_point()+Vector3.UP*0.18,minf(1.0,_carry/0.64),1.28)
			if _carry-dt<0.64 and _carry>=0.64:
				game._sound("petal",-5)
				game.fx.burst(gift.position,game.WARM,0.48)
		return
	if _since<1.88:
		_rekindle(game,dt)
	elif not helped:
		_help(game,dt)


func _storm(game,before: float,dt: float) -> void:
	var top := plants[0].head.global_position+Vector3.UP*0.28
	var foot := plants[1].head.global_position+Vector3.UP*0.26
	if before<0.39 and _age>=0.39:
		_from = game.family[2].flower_point()
		game._sound("petal",-5)
	if _age>=0.39 and _age<1.20:
		_flight(game,_from,foot,(_age-0.39)/0.81,1.11)
	elif before<1.20 and _age>=1.20:
		gift.hide()
		game.fx.burst(foot,game.WARM,0.58)
		game._sound("blossom",-7)
	var low := smoothstep(2.42,3.12,_age)
	_flower(1,(0.06+0.94*smoothstep(1.10,1.62,_age))*(1.0-low),low)
	if _age<STRIKE:
		bolt.charge(HOME,HOME,1.0+_age-STRIKE)
		return
	if not struck:
		struck = true
		bolt.strike(false)
		game._sound("thunder",-6)
		game.world.arch_glow.hide()
		game.world.sunheart.hide()
		game.fx.burst(top,Color("beadff"),1.15)
	bolt.advance(dt)
	var wilt := smoothstep(STRIKE,2.58,_age)
	gloom = wilt*0.64
	_flower(0,1.0-wilt,wilt)
	# The light torn from the garden lodges in the second wall of roots.
	if _age>=2.20:
		_flight(game,top,ROOT,smoothstep(2.20,3.94,_age),1.17)
		if before<3.94 and _age>=3.94:
			game.fx.burst(ROOT,game.WARM,0.72)


func follow(game,dt: float) -> void:
	# The little one bounds forward, the big one shelters it, the pink one
	# runs to the far landing to watch for the player.
	var retreat := clampf((_age-STRIKE)/0.46,0.0,1.0)
	var watch := clampf((_age-2.37)/0.69,0.0,1.0)
	var hop := clampf(_age/0.39,0.0,1.0)
	_hop(game,0,NEST[0],SHELTER[0],retreat,dt)
	_hop(game,1,NEST[1],SHELTER[1],watch,dt)
	if struck:
		_hop(game,2,LIP,SHELTER[2],retreat,dt)
	else:
		_hop(game,2,NEST[2],LIP,hop,dt)


func _hop(game,i: int,a: Vector3,b: Vector3,t: float,dt: float) -> void:
	if t>=1.0:
		game.family_hop(i,b,b,0.0,dt)
	else:
		game.family_hop(i,a,b,t,dt)


func reunite(game) -> void:
	restored = true
	bolt.clear()
	if not struck:
		gift.hide()
		_flower(1,1.0,0.0)
		_since = 1.9
		return
	_from = game.slime.flower_point()
	_flight(game,_from,_from,0.0,0.0)


func greet(game,dt: float) -> bool:
	# Wait beside the flowers if the player comes down to visit the family.
	if not struck or (_since>=1.8 and game.player.position.z< -5.3):
		return false
	for i in 3:
		var t := clampf((_since-LEAP_AT[i])/(0.54 if i==1 else 0.39),0.0,1.0)
		_hop(game,i,SHELTER[i],REUNION[i],t,dt)
	return true


func _rekindle(game,dt: float) -> void:
	_since += dt
	var little: Vector3 = game.family[2].flower_point()
	var top := plants[0].head.global_position+Vector3.UP*0.28
	if _since<0.46:
		_flight(game,_from,little,_since/0.46,1.08)
	elif _since<0.85:
		_flight(game,little,top,(_since-0.46)/0.39,0.84)
	elif _since-dt<0.85:
		game.fx.burst(top,game.WARM,1.18)
		game._sound("blossom",-4)
	if _since>=0.85:
		var crest: Vector3 = game.world.arch_glow.global_position
		if _since<1.60:
			_flight(game,top,crest,smoothstep(0.85,1.60,_since),0.66)
		elif gift.visible:
			gift.hide()
			game.world.arch_glow.show()
			game.world.sunheart.show()
			game.fx.burst(crest,game.WARM,0.75)
	var opened := smoothstep(0.64,1.33,_since)
	gloom = 0.64*(1.0-opened) if struck else 0.0
	_flower(0,opened,1.0-opened)
	var low := smoothstep(1.12,1.83,_since)
	_flower(1,low,1.0-low)


func _help(game,dt: float) -> void:
	var path = game.path
	if not path.cleared or path.steps[2]<path.BANK or not path.lilies[1].opened:
		return
	var far_leaf = path.lilies[2]
	if far_leaf.opened or far_leaf.blooming:
		gift.hide()
		return
	if _send==0.0:
		_from = game.family[2].flower_point()
		game._sound("petal",-5)
	_send += dt
	var end: Vector3 = far_leaf.global_position+Vector3.UP*0.65
	_flight(game,_from,end,minf(_send/0.82,1.0),1.75)
	if _send>=0.82:
		gift.hide()
		helped = true
		far_leaf.bloom()
		game.fx.burst(end,game.WARM,0.71)
		game._sound("blossom",-4)
