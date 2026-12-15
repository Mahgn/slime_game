extends Node3D
## Followers travel on known safe footholds. They cannot push the player or
## block shots, and only leave the first bank when the clearing is safe.
const Lily = preload("res://scripts/return/lily.gd")
const HOME := Vector3(11.45,0,-11.94)
const CLEARING := Vector3(7.5,0.04,4.3)
const BUDS := [Vector3(2.95,0,4.3),Vector3(10.15,0,-3.0),Vector3(12.1,0,-6.55)]
const PATH := [
	Vector3(-3.95,0,4.3),Vector3(-0.63,0,4.3),BUDS[0],Vector3(6.52,0,4.3),
	Vector3(8.46,0,3.8),Vector3(10.15,0,2.64),BUDS[1],BUDS[2],
	Vector3(12.1,0,-10.07),HOME
]
const BANK := 5
const LEAF := 6
const END := 9
const HOP := 0.53
const STAGGER := 0.27
const PREPARE := 0.32

var lilies: Array[Lily] = []
var cleared := false
var limit := 0
var steps := [0.0,0.0,0.0]
var delay := [0.0,0.0,0.0]
var preview := 0.0


func _ready() -> void:
	for i in BUDS.size():
		var lily := Lily.new()
		lily.position = BUDS[i]
		add_child(lily)
		lily.build(i)
		lilies.append(lily)


func open_bud(body: Node) -> int:
	for i in lilies.size():
		if lilies[i].bud==body:
			lilies[i].bloom()
			return i
	return -1


func advance(p: Vector3, safe: bool) -> void:
	if not safe or not lilies[0].opened:
		return
	if p.x>=6.28 and p.z<7.7 and p.z>0.0:
		cleared = true
	if not cleared:
		return
	var next := BANK
	if lilies[1].opened and lilies[2].opened:
		if p.z < -9.45:
			next = END
		elif p.z < -5.0:
			next = LEAF
	if next<=limit:
		return
	for i in steps.size():
		if steps[i]>=limit:
			delay[i] = i*STAGGER
	limit = next


func gathered() -> bool:
	return steps.back()>=END


func waypoint(i: int, step: int) -> Vector3:
	var at: Vector3 = PATH[step]
	var lane := float(i-1)
	if step<=3:
		at.z += lane*(1.09 if step==0 else 0.76)
	elif step==BANK:
		at.x += [-1.46,0.12,1.38][i]
		at.z += 0.25 if i==1 else 0.0
	elif step==END:
		at.x += [-1.34,1.09,1.99][i]
		at.z += 0.19 if i==1 else -0.05
	else:
		at.x += lane*0.78
	return position+at


func _leaf_ahead(step: int) -> bool:
	return (step==1 and lilies[0].opened) or (step==BANK and lilies[1].opened) \
			or (step==LEAF and lilies[2].opened)


func follow(game,dt: float) -> void:
	for i in steps.size():
		delay[i] = maxf(0.0,delay[i]-dt)
		if delay[i]<=0.0:
			var next := minf(limit,steps[i]+dt/HOP)
			var landing := floori(next)
			# If the hero already went ahead, pause on the foothold instead
			# of passing straight through the take-off pose.
			if i==2 and steps[i]<landing and landing<limit and _leaf_ahead(landing):
				delay[i] = PREPARE
				next = landing
			steps[i] = next
		var step := floori(steps[i])
		var t: float = steps[i]-step
		var from := waypoint(i,step)
		var to := waypoint(i,mini(step+1,END))
		var ready_jump := 0.0
		if i==2:
			if t==0.0 and _leaf_ahead(step):
				# Invite the player once, then stay turned to the open leaf.
				preview += dt
				var dip := smoothstep(0.08,0.36,preview)*(1.0-smoothstep(0.43,0.82,preview))
				ready_jump = 0.10+0.73*dip
				if step<limit:
					ready_jump = maxf(ready_jump,smoothstep(0.0,PREPARE,PREPARE-delay[i]))
			else:
				preview = 0.0
		game.family_hop(i,from,to,t,dt,ready_jump)
