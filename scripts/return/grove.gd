extends Node3D
## Only the bell on the player's island can send a wave. Tuned bells,
## defeated guards and lily pads belong to the route, not to the retry.
const Bell = preload("res://scripts/return/wind_bell.gd")
const Lily = preload("res://scripts/return/lily.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const GuardPost = preload("res://scripts/return/guard_post.gd")
const ENTRY := Vector3(0,0.04,6.65)
const BELLS := [Vector3(0,0,-1),Vector3(-23,0,-1),Vector3(23,0,-1)]
const LEAVES := [Vector3(-9.85,0,0),Vector3(-13.2,0,0),Vector3(9.85,0,1.6),Vector3(13.2,0,-1.6)]
const WIND := 1.30
const CONTACT := 0.86
const OPEN_TIME := 4.5
enum Phase { IDLE, CHARGE, WAVE, OPEN }
var guards: Array[Bug] = []
var cover: StaticBody3D
var bells: Array[Bell] = []
var bodies: Array[StaticBody3D] = []
var lilies: Array[Lily] = []
var _buds: Node3D
var _post: GuardPost
var tuned := [false,false,false]
var opened := [0.0,0.0,0.0]
var active := -1
var phase := Phase.IDLE
var elapsed := 0.0
var distance := 0.0
var second := false
var radius := 0.0
var speed := 5.1
var wave := MeshInstance3D.new()
var ripple := ShaderMaterial.new()
var bank := 0
var breath: AudioStreamPlayer

func build(game,pace := Callable()) -> void:
	add_child(wave)
	for i in BELLS.size():
		if pace.is_valid():
			await pace.call()
		var body := StaticBody3D.new()
		body.position = BELLS[i]
		body.collision_layer = 4
		add_child(body)
		game._hitbox(body,CONTACT,2.52)
		bodies.append(body)
		var bell := Bell.new()
		body.add_child(bell)
		bell.build(i)
		bells.append(bell)
	var surface := PlaneMesh.new()
	surface.size = Vector2.ONE*17.0
	ripple.shader = preload("res://shaders/return/pulse.gdshader")
	surface.material = ripple
	wave.mesh = surface
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.hide()

	# Stage the two branches with the bells. Keep their hitboxes and actors
	# asleep until the first bell actually rings.
	_post = GuardPost.new()
	add_child(_post)
	_buds = Node3D.new()
	_buds.process_mode = PROCESS_MODE_DISABLED
	_buds.hide()
	add_child(_buds)
	for i in LEAVES.size():
		if pace.is_valid():
			await pace.call()
		var lily := Lily.new()
		lily.position = LEAVES[i]
		_buds.add_child(lily)
		lily.build(i)
	if pace.is_valid():
		await pace.call()
	_post.station(game,position+Vector3(-21,0,2.65),Bug.Role.BRIDGE)
	if pace.is_valid():
		await pace.call()
	_post.station(game,position+Vector3(-20.6,0,-3.75),Bug.Role.TERRACE)

func _open_forks(game) -> void:
	_buds.process_mode = PROCESS_MODE_INHERIT
	_buds.show()
	for i in LEAVES.size():
		lilies.append(_buds.get_child(i))
		game.fx.burst(position+LEAVES[i]+game.OFFSET,game.WARM,0.54)
	# Both flanks stay open. The first shot to reach the roots, from either
	# side, is absorbed by cover rather than continuing through to the target.
	game._gate(position+Vector3(-19,0,-0.36),true,true)
	cover = game.gates.back()
	cover.rotation.y -= 0.21
	guards.append_array(_post.waiting)
	_post.activate(game)
	for guard in guards:
		guard.dir = Vector3.RIGHT

func complete() -> bool:
	return tuned[0] and tuned[1] and tuned[2]

func _safe() -> bool:
	return guards.size()==2 and guards[0].life==0 and guards[1].life==0

func visit(game,p: Vector3) -> void:
	# Change the anchor only on firm stone, never while crossing a leaf.
	if absf(p.z)>8.95:
		return
	if p.x< -16.78 and bank!=1:
		bank = 1
		game.checkpoint = position+Vector3(-17.18,0.04,0)
	elif p.x>16.78 and bank!=2:
		bank = 2
		game.checkpoint = position+Vector3(17.18,0.04,-1.6)
	elif absf(p.x)<6.16 and bank!=0 and absf(p.z)<8.7:
		bank = 0
		game.checkpoint = position+Vector3(0,0.04,2.24)

func aim_at(body: Node,p: Vector3,original: Vector3) -> Vector3:
	var i := bodies.find(body) if body is StaticBody3D else -1
	return (position+BELLS[i]-p).slide(Vector3.UP) if i>=0 else original

func contact(game,body: Node) -> bool:
	for i in lilies.size():
		if body==lilies[i].bud:
			lilies[i].bloom()
			game.music.bloom(i%2+1)
			return true
	var i := bodies.find(body) if body is StaticBody3D else -1
	if i<0:
		return false
	if phase==Phase.IDLE and i!=1 and not tuned[i] and bank==i and game.player.position.distance_to(position+BELLS[i])<7.0:
		active = i
		second = false
		wave.position = BELLS[i]+Vector3.UP*0.068
		wave.show()
		_charge(game)
	else:
		game._sound("deflect",-5)
	return true

func _charge(game) -> void:
	phase = Phase.CHARGE
	elapsed = 0.0
	breath = game._sound("flower_warn",-4)
	breath.pitch_scale = 0.94 if second else 0.88

func retry() -> void:
	if is_instance_valid(breath):
		breath.stop()
		breath.queue_free()
	phase = Phase.IDLE
	elapsed = 0.0
	active = -1
	radius = 0.0
	second = false
	wave.hide()

func advance(game,dt: float) -> void:
	if active>=0:
		var gap: Vector3 = game.player.position-position-BELLS[active]
		distance = gap.slide(Vector3.UP).length()
		elapsed += dt
		if radius>0:
			radius += speed*dt
		if distance>7.1:
			retry()
		elif phase==Phase.CHARGE and elapsed>=WIND:
			phase = Phase.WAVE
			elapsed = 0.0
			radius = CONTACT
			game._sound("gust",-4)
		elif phase==Phase.WAVE and radius>=distance:
			if gap.y<0.23:
				var family_here: bool = not game.hunt and active==0 and game.route and game.route.unlocked==2 and game.path and game.path.gathered() and game.route.hops.is_empty()
				var shielded: bool = game.invulnerable<=0 and family_here and game.route.relatives.protect(game)
				retry()
				if game.invulnerable<=0 and not shielded:
					var direction := gap.slide(Vector3.UP).normalized()
					game.fx.splat(game.player.position+game.OFFSET,direction,true,true)
					game.take_hit(direction)
			elif active==2 and not second:
				second = true
				_charge(game)
			else:
				phase = Phase.OPEN
				elapsed = 0.0
				game.music.bloom(active)
		elif phase==Phase.OPEN and elapsed>=OPEN_TIME:
			retry()
	var charge := clampf(elapsed/WIND,0,1) if phase==Phase.CHARGE else 0.0
	if wave.visible:
		ripple.set_shader_parameter("charge",charge)
		ripple.set_shader_parameter("radius",radius)
		ripple.set_shader_parameter("clock",game.time)
		ripple.set_shader_parameter("passed",phase!=Phase.WAVE)
	for i in 3:
		var allowed := _safe() if i==1 else (active==i and phase==Phase.OPEN)
		opened[i] = move_toward(opened[i],1.0 if allowed or tuned[i] else 0.0,dt*4.6)
		var receptive: bool = i==bank and i!=1 and phase==Phase.IDLE and not tuned[i] \
				and game.player.position.distance_to(position+BELLS[i])<7.0
		var aimed := receptive and Lily.in_stream(game,bodies[i],7.0)
		bells[i].pose(dt,charge if active==i else 0.0,opened[i],tuned[i],receptive,aimed)

func strike(game,connect_now: bool) -> Vector3:
	if bank==1 and not _safe():
		return Vector3.INF
	var gap: Vector3 = position+BELLS[bank]-game.player.position
	var direction := gap.slide(Vector3.UP).normalized()
	if tuned[bank] or gap.slide(Vector3.UP).length()>game.REACH+0.46 or direction.dot(game.swipe)<0.64:
		return Vector3.INF
	var point: Vector3 = position+BELLS[bank]+Vector3.UP*0.74-direction*0.44
	if not game._ray(game.player.position+game.OFFSET,point,1).is_empty():
		return Vector3.INF
	if not connect_now:
		return point
	var open := _safe() if bank==1 else (active==bank and phase==Phase.OPEN)
	if not open:
		game._sound("deflect",-3)
		game.fx.burst(point,Color("ffa268"),0.35)
		return point
	tuned[bank] = true
	retry()
	game.slime.tug(direction,true)
	game.fx.hit(point,direction,true)
	game.fx.burst(point,game.TEAL,1.02)
	game.music.bloom(bank)
	if bank==0:
		_open_forks(game)
	return point

func focus(p: Vector3) -> Vector3:
	var side := signf(p.x)
	var reach := smoothstep(2.4,6.2,absf(p.x))*(1.0-smoothstep(8.4,15.2,absf(p.x)))
	var center := Vector3(p.x+side*reach*1.78,0.76+p.y*0.14,p.z-0.65)
	center.z -= 1.26*smoothstep(1.0,6.5,p.z)
	if complete():
		center.z -= 1.55*(1.0-smoothstep(1.0,5.2,absf(p.x)))
	return center
