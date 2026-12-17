extends Node3D
## The first wound wakes the storm. Lightning lands where it was marked,
## even if the player jumps. Side leaves ground the entire volley.
const Flower = preload("res://scripts/return/thunderflower.gd")
const StormLily = preload("res://scripts/return/storm_lily.gd")
const ENTRY := Vector3(0,0.04,5.6)
const HOME := Vector3(0,0,-5.88)
const HEALTH := 3
const CORE := Vector3(0,1.10,0)
const WIND := 1.15
const SPEED := 5.55
const CLEARANCE := 0.23
const WINDOW := 3.40
const CONTACT := 1.18
const HOPS := 5
const HOP := 0.52
const STAGGER := 0.18
const BREATHER := 2.45
const WARNING := 0.96
const AFTERBOLT := 0.48
const STORM_RADIUS := 1.44
const COURT_EDGE := 7.45
enum Phase { BUD, CHARGE, WAVE, OPEN, REST, BLOOM, STORM }

var bulb := StaticBody3D.new()
var flower := Flower.new()
var ripple := ShaderMaterial.new()
var life := HEALTH
var phase := Phase.BUD
var elapsed := 0.0
var radius := 0.0
var speed := SPEED
var second := false
var opened := 0.0
var flash := 0.0
var glow: Node3D
var _dew := 0.0
var distance := 0.0
var breath: AudioStreamPlayer
var west := StormLily.new()
var east := StormLily.new()
var _solo := false
var help_time := 0.0
const Lightning = preload("res://scripts/return/lightning.gd")
var bolt := Lightning.new()
var echo_bolt := Lightning.new()
var echo_mark := MeshInstance3D.new()
var echo_warning := ShaderMaterial.new()
var mark := MeshInstance3D.new()
var warning := ShaderMaterial.new()
var bolts_left := 0
var threatened := false

func build(game,pace := Callable()) -> void:
	_solo = game.hunt
	bulb.collision_layer = 4
	add_child(bulb)
	game._hitbox(bulb,CONTACT,3.8)
	add_child(flower)
	var wave := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2.ONE*21.0
	ripple.shader = preload("res://shaders/return/pulse.gdshader")
	surface.material = ripple
	wave.mesh = surface
	wave.position.y = 0.066
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wave)
	add_child(west)
	add_child(east)
	west.plant(game,Vector3(-3.78,0,2.16),1)
	east.plant(game,Vector3(4.01,0,2.40),2)
	_marker(mark,warning)
	_marker(echo_mark,echo_warning)
	add_child(bolt)
	add_child(echo_bolt)
	await flower.build(pace)
	if not pace.is_valid():
		populate(game)

func populate(game) -> void:
	glow = game.world.halo(position+CORE,Color(1.0,0.60,0.05,0.62),4.4)

func _marker(ring: MeshInstance3D, material: ShaderMaterial) -> void:
	var target := PlaneMesh.new()
	target.size = Vector2.ONE*STORM_RADIUS*2.4
	material.shader = preload("res://shaders/return/storm_mark.gdshader")
	target.material = material
	ring.mesh = target
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.hide()
	add_child(ring)

func sprout(game,target: Node) -> bool:
	if life!=2 and not (_solo and life==1):
		return false
	var pad := west if life==2 else east
	if target!=pad.bud or pad.bud.collision_layer==0:
		return false
	pad.bloom()
	game.music.bloom(HEALTH-life)
	return true

func _prepare_leaf() -> void:
	if life==2 and (not west.visible or west.closing):
		west.grow(true)
	if life==1 and (not east.visible or east.closing):
		east.grow(_solo)
		help_time = 0.0

func focus(p: Vector3) -> Vector3:
	var t := smoothstep(0.0,1.2,elapsed) if life==0 else 0.0
	var combat := Vector3(p.x*0.39,0.62,p.z*0.43-0.60)
	return combat.lerp(Vector3(p.x*0.70,0.7,p.z-1.6),t)

func wake(game) -> void:
	if phase!=Phase.BUD or game.player.position.z>position.z+COURT_EDGE:
		return
	game.battled = true
	second = false
	if life==HEALTH:
		_charge(game)
	else:
		bolts_left = 1+HEALTH-life
		_target(game)

func _target(game) -> void:
	phase = Phase.STORM
	elapsed = 0.0
	_set_spot((game.player.position-position).slide(Vector3.UP))
	# Keep both marks locked. Standing still must never take two hits at once.
	if echo_mark.visible and echo_mark.position.distance_to(mark.position)<0.12:
		echo_mark.hide()
	mark.show()
	threatened = true
	_warn(0.0)
	breath = game._sound("storm_warn",-2)

func _set_spot(spot: Vector3) -> void:
	mark.position = spot
	warning.set_shader_parameter("center",Vector2(spot.x,spot.z))

func _grounded() -> bool:
	var pad := west if life==2 else east
	return pad.grounds(mark.global_position)

func _warn(progress: float) -> void:
	var pad := west if life==2 else east
	if not _grounded() and pad.occupied():
		# A last-moment landing can still divert a bolt that has begun to form.
		bolt.cancel_warning()
		_set_spot(pad.position)
	var sheltered := _grounded()
	if sheltered and echo_mark.visible:
		echo_mark.hide()
		echo_bolt.cancel_warning()
	if echo_mark.visible:
		echo_warning.set_shader_parameter("charge",progress)
		echo_bolt.charge(echo_mark.position,echo_mark.position-Vector3.UP*0.65,minf(progress,0.999))
	mark.position.y = StormLily.HEIGHT+0.08 if sheltered else 0.065
	warning.set_shader_parameter("charge",progress)
	warning.set_shader_parameter("sheltered",sheltered)
	# The leader ends on the marked surface, not on the fleeing slime.
	if progress>=0.49:
		bolt.charge(mark.position,mark.position-Vector3.UP*0.65,minf(progress,0.999))

func _storm(game,p: Vector3) -> void:
	if mark.visible:
		_warn(elapsed/WARNING)
		threatened = p.y>=-0.1 and ((p-mark.position).slide(Vector3.UP).length()<=STORM_RADIUS \
				or (echo_mark.visible and (p-echo_mark.position).slide(Vector3.UP).length()<=STORM_RADIUS))
		if elapsed<WARNING:
			return
		mark.hide()
		var grounded := _grounded()
		bolts_left = 0 if grounded else bolts_left-1
		var insulated: bool = grounded or (threatened and game.skills.guard>0)
		game._sound("thunder",-6 if insulated else -1)
		bolt.strike(insulated)
		if echo_mark.visible:
			echo_bolt.strike(insulated)
			echo_mark.hide()
		# In the final volley, lightning also returns to its last impact.
		# The faded ring persists between strikes, then charges in sync.
		if life==1 and bolts_left>0:
			echo_mark.position = mark.position
			echo_warning.set_shader_parameter("center",Vector2(mark.position.x,mark.position.z))
			echo_warning.set_shader_parameter("charge",0.0)
			echo_mark.show()
		if grounded:
			game.music.bloom(2)
			game.fx.burst(position+mark.position,game.TEAL,1.18)
		elif threatened and game.invulnerable<=0:
			game.take_hit(p.slide(Vector3.UP).normalized())
	elif elapsed>=WARNING+AFTERBOLT:
		if bolts_left>0:
			_target(game)
		else:
			_charge(game)

func _charge(game) -> void:
	phase = Phase.CHARGE
	elapsed = 0.0
	speed = SPEED + (HEALTH-life)*0.46
	breath = game._sound("flower_warn",-2)
	breath.pitch_scale = 1.08 if second else 1.0

func _release(game) -> void:
	phase = Phase.WAVE
	elapsed = 0.0
	radius = CONTACT
	game._sound("gust")
	game.fx.burst(position+Vector3.UP*0.24,Color("ff8368"),1.13)

func _rest() -> void:
	elapsed = 0.0
	phase = Phase.REST

func advance(game,dt: float) -> void:
	var p: Vector3 = game.player.position-position
	distance = p.slide(Vector3.UP).length()
	if life>0 and p.z>COURT_EDGE:
		if phase!=Phase.BUD:
			retry(false)
		elapsed = 0.0
	elapsed += dt
	bolt.advance(dt)
	echo_bolt.advance(dt)
	flash = maxf(0.0,flash-dt*2.5)
	if not _solo and life==1 and help_time<2*HOP:
		help_time += dt
		if help_time>=HOP and help_time-dt<HOP:
			east.bloom()
			game.music.bloom(2)
			game.fx.burst(east.global_position+game.OFFSET,game.WARM,0.84)
	if radius>0:
		radius += dt*speed
		if radius>10.2:
			radius = 0.0
	match phase:
		Phase.BUD:
			if life<HEALTH and elapsed>=BREATHER:
				wake(game)
		Phase.STORM:
			_storm(game,p)
		Phase.CHARGE:
			if elapsed>=WIND:
				_release(game)
		Phase.WAVE:
			if radius==0.0:
				_rest()
			elif radius>=distance:
				# The first pulse folds the leaf. The echo still needs a
				# leap or a shell, even when the first pulse passed below us.
				west.wilt()
				east.wilt()
				if p.y<CLEARANCE and game.skills.guard<=0:
					_rest()
					if game.invulnerable<=0:
						game.fx.splat(position+p+game.OFFSET,p.slide(Vector3.UP).normalized(),true,true)
						if game.take_hit(p.slide(Vector3.UP).normalized()):
							return
				elif life==1 and not second:
					if p.y<CLEARANCE:
						game.skills.block(p.slide(Vector3.UP).normalized())
					second = true
					_charge(game)
				else:
					elapsed = 0.0
					if p.y<CLEARANCE:
						game.skills.block(p.slide(Vector3.UP).normalized())
					phase = Phase.OPEN
					game.music.bloom(HEALTH-life)
					game.fx.burst(position+CORE,game.WARM,0.62)
		Phase.OPEN:
			if elapsed>=WINDOW:
				_rest()
		Phase.REST:
			if elapsed>0.67:
				_prepare_leaf()
				elapsed = 0.0
				phase = Phase.BUD
		Phase.BLOOM:
			var sink := smoothstep(0.48,1.56,elapsed)
			flower.scale = Vector3.ONE.lerp(Vector3(0.70,0.24,0.70),sink)
			if elapsed<1.6 and int(elapsed*10)!=int((elapsed-dt)*10):
				var angle := elapsed*13.8
				game.fx.burst(position+Vector3(cos(angle),0.36,sin(angle))*elapsed*2.9,game.WARM,0.70)
	var charge := clampf(elapsed/WIND,0,1) if phase==Phase.CHARGE else 0.0
	# The three lights reach the heart between 0.75 and 0.99 seconds.
	var healed := smoothstep(0.52,1.08,elapsed) if life==0 else 0.0
	opened = move_toward(opened,1.0 if phase in [Phase.OPEN,Phase.BLOOM] else 0.0,dt*4.25)
	flower.set_focus(game.player.position+game.OFFSET)
	var waiting := phase==Phase.BUD and life==HEALTH and p.z<=COURT_EDGE
	var aimed := waiting and StormLily.in_stream(game,bulb,12.0)
	var beat := 0.5+0.5*sin(game.time*3.8)
	_dew = move_toward(_dew,(1.0 if aimed else beat*0.58) if waiting else 0.0,dt*5.0)
	flower.pose(dt,charge,opened,flash,healed,_dew)
	glow.visible = opened>0 and healed<1
	glow.scale = Vector3.ONE*maxf(0.01,opened*(1.0-healed))
	ripple.set_shader_parameter("charge",charge)
	ripple.set_shader_parameter("radius",radius)
	ripple.set_shader_parameter("clock",game.time)
	ripple.set_shader_parameter("passed",phase!=Phase.WAVE)
	ripple.set_shader_parameter("warm",life==0)

func strike(game,connect_now: bool) -> Vector3:
	var p: Vector3 = game.player.position-position
	var inward := -p.slide(Vector3.UP).normalized()
	if life==0 or p.slide(Vector3.UP).length()>game.REACH+0.54 or inward.dot(game.swipe)<0.64:
		return Vector3.INF
	if not game._ray(game.player.position+game.OFFSET,position+CORE,1).is_empty():
		return Vector3.INF
	var vulnerable := phase==Phase.OPEN
	var point := position+CORE-inward*(0.46 if vulnerable else CONTACT)
	if not connect_now:
		return point
	if not vulnerable:
		game._sound("deflect")
		game.fx.burst(point,Color("ffa268"),0.36)
		return point
	_damage(game,point,inward)
	return point

func pierce(game,inward: Vector3) -> void:
	if phase==Phase.OPEN:
		_damage(game,position+CORE,inward)
	elif life>0:
		game._sound("deflect")

func _damage(game,point: Vector3,inward: Vector3) -> void:
	life -= 1
	flash = 1.0
	game.slime.tug(inward,life==0)
	game.fx.hit(point,inward,life==0)
	game._sound("blossom" if life==0 else "petal")
	_rest()
	_prepare_leaf()
	if life==0:
		bulb.collision_layer = 0
		phase = Phase.BLOOM
		game.fx.burst(position+CORE,game.WARM,1.52)
		radius = CONTACT
		speed = 5.1

func retry(defeated: bool) -> void:
	if life==0:
		return
	if is_instance_valid(breath):
		breath.stop()
		breath.queue_free()
	if defeated:
		life = HEALTH
	mark.hide()
	threatened = false
	bolt.clear()
	echo_bolt.clear()
	echo_mark.hide()
	bolts_left = 0
	west.clear()
	east.clear()
	_prepare_leaf()
	radius = 0.0
	elapsed = 0.0
	flash = 0.0
	opened = 0.0
	second = false
	phase = Phase.BUD
	ripple.set_shader_parameter("charge",0.0)
	ripple.set_shader_parameter("radius",0.0)

func waypoint(i: int, step: int) -> Vector3:
	var t := float(step)/HOPS
	var lane: float = [-1.34,1.09,1.99][i]
	var z := lerpf(6.39,HOME.z,t)+(0.18 if i==1 else -0.07)
	return position+Vector3(lane+signf(lane)*sin(t*PI)*1.25,0,z)

func follow(game,dt: float) -> void:
	for i in 3:
		if i==2 and life==1 and help_time<2*HOP:
			var start := waypoint(i,0)
			var bud := position+east.position.slide(Vector3.UP)
			if help_time<HOP:
				game.family_hop(i,start,bud,help_time/HOP,dt)
			else:
				game.family_hop(i,bud,start,help_time/HOP-1.0,dt)
			continue
		var t := clampf((elapsed-0.52-i*STAGGER)/HOP,0,HOPS) if life==0 else 0.0
		var step := floori(t)
		game.family_hop(i,waypoint(i,step),waypoint(i,mini(step+1,HOPS)),t-step,dt)

func gathered() -> bool:
	return life==0 and elapsed>=0.52+2*STAGGER+HOP*HOPS
