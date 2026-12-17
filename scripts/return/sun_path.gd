extends Node3D
## The outer route is for the player. The inner route opens from the far
## side, letting the family catch up and keeping the secret accessible.
const Dial = preload("res://scripts/return/sun_dial.gd")
const Ferry = preload("res://scripts/return/leaf_ferry.gd")
const Moth = preload("res://scripts/return/sun_moth.gd")
const SkyBridge = preload("res://scripts/return/sky_bridge.gd")
const Lily = preload("res://scripts/return/lily.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const ENTRY := Vector3(0,0.04,5.8)
const SunGarden = preload("res://scripts/return/sun_garden.gd")
const PERCH_HEIGHT := SunGarden.PERCH_HEIGHT
const ROOST := Vector3(-3.64,PERCH_HEIGHT+1.08,-24.34)
const SEATS := [Vector3(-1.65,0,3.2),Vector3(1.2,0,4.0),Vector3(2.35,0,3.2)]
const CENTERS := [Vector3.ZERO,Vector3(25,0,0),Vector3(25,0,-25),Vector3(25,0,-48),Vector3(0,0,-48),Vector3(0,0,-24)]
const ANCHORS := [ENTRY,Vector3(17.65,0.04,0),Vector3(25,0.04,-19.8),Vector3(25,0.04,-40.2),Vector3(3.2,0.04,-48),Vector3(3.45,0.04,-24)]
const HALF_SIZE := [Vector2(7.5,7.5),Vector2(8.5,8.5),Vector2(6.5,6.45),Vector2(9.4,8.45),Vector2(7.45,7.45),Vector2(5.5,6.45)]
var dials: Array[Dial] = []
var links: Array[SkyBridge] = []
var guards: Array[Bug] = []
var ferry: Ferry
var moth: Moth
var lily: Lily
var side: Lily
var complete := false
var rescued := false
var spent := false
var together := false
var bank := 0
var _march := 0.0
var _solved := 0
var _post := preload("res://scripts/return/guard_post.gd").new()

func build(game,pace := Callable()) -> void:
	add_child(_post)
	for i in 3:
		if pace.is_valid():
			await pace.call()
		var dial := Dial.new()
		add_child(dial)
		await dial.build(game,i,pace)
		dials.append(dial)
	await _east(8,16,0,pace)
	await _east(8,15,-48,pace)
	await _east(6,18,-24,pace)
	for z in [-8.0,-31.0]:
		var link := SkyBridge.new()
		add_child(link)
		await link.build(0,z,z-9.0,0,null,0,pace)
		links.append(link)
	if pace.is_valid():
		await pace.call()
	ferry = Ferry.new()
	ferry.position.x = 25
	add_child(ferry)
	ferry.build()
	if pace.is_valid():
		await pace.call()
	moth = Moth.new()
	add_child(moth)
	moth.position = ROOST
	moth.build()
	moth.scale = Vector3.ONE*1.35
	for i in 2:
		if pace.is_valid():
			await pace.call()
		var at := Vector3(22.25,0,-26.8) if i==0 else Vector3(28,0,-27.5)
		guards.append(_post.station(game,position+at,Bug.Role.BRIDGE if i==0 else Bug.Role.TERRACE))
		guards[i].dir = Vector3.BACK
	if not pace.is_valid():
		populate(game)

func populate(game) -> void:
	_post.activate(game)

func _east(left: float,right: float,z: float,pace: Callable) -> void:
	var pivot := Node3D.new()
	pivot.rotation.y = -PI/2
	pivot.position = Vector3(left,0,z)
	add_child(pivot)
	var link := SkyBridge.new()
	pivot.add_child(link)
	await link.build(0,0,left-right,0,null,0,pace)
	links.append(link)

func _bud(at: Vector3,i: int,rooted := false) -> Lily:
	var bud := Lily.new()
	bud.position = at
	add_child(bud)
	bud.build(i,rooted)
	return bud

func advance(game,dt: float) -> void:
	for dial in dials:
		dial.advance(dt)
		dial.preview(game)
	for link in links:
		link.advance(dt,game.player)
	if _solved<3 and dials[_solved].complete:
		match _solved:
			0:
				links[0].activate()
			1:
				ferry.reveal()
			2:
				complete = true
				# The return path rises towards the waiting family from the far bank.
				_march = -0.5
				for i in [1,3,4]:
					links[i].activate(true)
		_solved += 1
	if not lily and guards[0].life==0 and guards[1].life==0:
		lily = _bud(Vector3(25,0,-35.5),0)
		side = _bud(SunGarden.SIDE_BUD,1,true)
		game.fx.burst(lily.global_position+game.OFFSET,game.WARM,0.85)
	if not spent:
		flutter(game,dt)

func flutter(game,dt: float) -> void:
	var p: Vector3 = game.player.position-position
	var t: float = game.time
	moth.pose(dt,rescued)
	if not rescued:
		moth.position = ROOST+Vector3(0.35*sin(t),0.22*sin(2.4*t),0.25*cos(t))
		moth.rotation.y = 0.82+0.38*cos(t)
		# Let the moth settle on the hero only after a successful landing.
		if game.player.is_on_floor() and absf(p.y-PERCH_HEIGHT)<0.06 and p.distance_to(ROOST)<2.0:
			rescued = true
			game.music.bloom(2)
			game.fx.burst(moth.global_position,game.TEAL,1.0)
	else:
		var target := p+Vector3(1.11*cos(t*1.6),1.46+0.17*sin(t*4.0),-0.60+0.35*sin(t*1.6))
		if moth.position.distance_to(p)>5:
			moth.position = target
		var v := target-moth.position
		moth.position += v*(1.0-exp(-5.4*dt))
		moth.scale = moth.scale.lerp(Vector3.ONE*0.65,1.0-exp(-4.0*dt))
		moth.rotation.y = lerp_angle(moth.rotation.y,atan2(v.x,v.z),1.0-exp(-8.0*dt))

func shield(game) -> bool:
	if not rescued or spent:
		return false
	spent = true
	moth.hide()
	game.invulnerable = 1.08
	game.fx.burst(game.player.position+game.OFFSET,game.TEAL,1.36)
	game.music.bloom(0)
	return true

func visit(game,p: Vector3) -> void:
	if absf(p.y)>0.1:
		return
	for i in CENTERS.size():
		var v: Vector3 = p-CENTERS[i]
		var size: Vector2 = HALF_SIZE[i]
		if absf(v.x)<size.x and absf(v.z)<size.y and Geometry2D.is_point_in_polygon(
				Vector2(p.x,p.z),game.route.gardens[2].bank_rims[i]):
			if i!=bank:
				bank = i
				game.checkpoint = position+ANCHORS[i]
			return

func follow(game,dt: float) -> void:
	if complete:
		_march += dt
	const STEPS := 24
	for i in 3:
		var t := clampf((_march-0.18*i)/0.38,0,STEPS)
		var n := floori(t)
		game.family_hop(i,_waypoint(i,n),_waypoint(i,mini(n+1,STEPS)),t-n,dt)
		if i==2 and n==STEPS:
			together = true

func _waypoint(i: int,n: int) -> Vector3:
	if n==0:
		return position+SEATS[i]
	var x := (i-1)*0.84
	if n<=3:
		x = [-1.76,1.25,2.24][i]
	elif n==24:
		x *= 1.85
	return position+Vector3(x,0,3.2-n*49.2/24.0)

func aim_at(body: Node,p: Vector3,original: Vector3) -> Vector3:
	if body is StaticBody3D:
		for dial in dials:
			if body in dial.mirrors or (body==dial.source and dial.can_reset()):
				return (body.global_position-p).slide(Vector3.UP)
		if lily and body in [lily.bud,side.bud]:
			return (body.global_position-p).slide(Vector3.UP)
	return original

func strike(game,connect_now: bool) -> Vector3:
	for dial in dials:
		var point := dial.strike(game,connect_now)
		if point.is_finite():
			return point
	return Vector3.INF

func contact(game,body: Node) -> bool:
	if lily and body==lily.bud:
		lily.bloom()
		game.music.bloom(1)
		return true
	if side and body==side.bud:
		side.bloom()
		links[2].activate(true)
		game.music.bloom(2)
		return true
	return false

func focus(p: Vector3) -> Vector3:
	var at := Vector3(p.x,0.78+0.14*p.y,p.z-1.0)
	for i in [0,1,3]:
		var center: Vector3 = CENTERS[i]
		var weight := 0.52*(1.0-smoothstep(4.0,10.5,p.distance_to(center)))
		at = at.lerp(center+Vector3(0,at.y,-2.35 if i==3 else -0.65),weight)
	return at
