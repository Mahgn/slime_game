extends Node3D
## The orchard, reversal and first hunt share the chapter's player and beetle.
## Only the snatch and the fall take control away.
const Garden = preload("res://scripts/return/hunt_garden.gd")
const Pod = preload("res://scripts/return/honey_pod.gd")
const Maw = preload("res://scripts/return/sky_maw.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const ORIGIN := Vector3(-24,0,0)
const START := Vector3(-40,4.04,4.45)
const LANDING := Vector3(-30.45,4.04,4.45)
const GRAZER := Vector3(-36.84,4,4.12)
const DROP := Vector3(-16.65,0.04,4.36)
const PERCH := Vector3(-11.98,0,4.36)
const PIN := Vector3(-23.18,4,4.31)
const UP := Vector3.UP
const TINY := 0.62
const BANK_FRUIT := 7
const FEEDING_FRUIT := 9
const RUSH_SPEED := 9.1
const RUSH_TIME := 0.58
const RUSH_RADIUS := 0.84
const SHOT_RADIUS := 0.47
const LOCK := 0.44
const BLAST_RADIUS := 2.35
# The orchard is fixed, the mixed patrols arrive with their islands.
const COURT_FRUIT := {
	"nursery": Vector3(1.34,0,-27.52),
	"tide": Vector3(-28,0,-26.22),
}
const BERRIES := [
	Vector3(-27.34,4,4.47),Vector3(-25.05,4,3.55),Vector3(-23.56,4,5.25),
	Vector3(-27.79,4,2.1),Vector3(-26.48,4,6.42),Vector3(-21.86,4,3.56),
	Vector3(-14.55,0,2.1),Vector3(-14.07,0,6.28),Vector3(-16.3,0,2.52),
	Vector3(9.44,0,5.02),Vector3(12.54,0,2.72),Vector3(10.47,1.36,-7.64),
	Vector3(-38.3,4,4.36),Vector3(-36.39,4,3.54),Vector3(-35.48,4,5.23)]
enum Phase { FEAST, SHADOW, SNATCH, FALL, TURN, PROWL, BEYOND }
var phase := Phase.FEAST
var age := 0.0
var meals := 0
var hunter: Bug
var grazer: Bug
var _last_bite := 1.15
var _planted_zones := 0
var maw := Maw.new()
var flight := preload("res://scripts/return/whale_pass.gd").new()
var sound := preload("res://scripts/return/whale_sound.gd").new()
var signs := preload("res://scripts/return/hunt_signs.gd").new()
var venom := preload("res://scripts/return/first_acid.gd").new()
var close_age := 0.0
var explored_bank := false
var _emerging := 0.0
var _pull := 0.0
var orchard := Garden.new()
var life := preload("res://scripts/return/orchard_life.gd").new()
var panorama := preload("res://scripts/return/hunt_vista.gd").new()
var shadow := MeshInstance3D.new()
var cast_shadow_mat := ShaderMaterial.new()
var sun: DirectionalLight3D
var light := 0.0
var pods: Array[Pod] = []
var ripe := PackedFloat32Array()
var pulling := PackedFloat32Array()
var _takeoff: Vector3
var _mass := 1.53
var _rush := 0.0
var _wind := 0.0
var _rest := 0.0
var _stun := 0.0
var _wait := 0.0
var resting := false
var _returning := false
var _held_walk := Vector2.ZERO
var _held_lash := false
var _bitten := false
var _spit := true
var _leap := 0.0
var shelter: StaticBody3D
var roots: StaticBody3D
var _vista := 0.0
var _pass := 0.0
var _wide := 0.0
var _sightings := 0
var _crossing := -1
var _glide := 0.0
var ending := preload("res://scripts/return/whale_return.gd").new()
var _blend := 0.0

func build(game) -> void:
	add_child(signs)
	add_child(venom)
	game.route._garden(orchard,ORIGIN,false)
	for child in game.world.get_children():
		if child is DirectionalLight3D and child.shadow_enabled:
			sun = child
			light = sun.light_energy
			break
	game.checkpoint = START
	game.player.position = START
	game.target = focus(game,START)
	game.eye.position = game.target+game.eye.basis.z*26
	game.slime.scale = Vector3.ONE*_mass
	hunter = game._make_bug(GRAZER,Bug.Role.BRIDGE)
	var mark := preload("res://scripts/return/honey_mark.gd").new()
	hunter.model._covers[1].add_child(mark)
	mark.build(game)
	grazer = game.bugs[0]
	hunter.body.collision_layer = 0
	game.bugs.append(hunter)
	for p: Vector3 in BERRIES:
		_plant(game,p)
	_plant(game,game.Route.BANK+Vector3(9.55,0,3.35))
	_plant(game,game.Route.GLADE+Vector3(-19.33,0,3.22))
	_plant(game,game.Route.SUN+Vector3(23.24,0,-25.1))
	add_child(life)
	life.build(game)
	add_child(panorama)
	panorama.build(game)
	game._gate(Vector3(-9.43,0,4.31),true,true)
	roots = game.gates.back()
	game._gate(Vector3(-14.18,0,4.29),true,true)
	shelter = game.gates.back()
	add_child(maw)
	maw.build()
	maw.hide()
	add_child(flight)
	add_child(sound)
	sound.build(game)
	add_child(ending)
	ending.build(game)
	_shadow()

func _plant(game,at: Vector3) -> void:
	var pod := Pod.new()
	add_child(pod)
	pod.position = at
	pod.build(game)
	pods.append(pod)
	ripe.append(1.0)
	pulling.append(0.0)

func _shadow() -> void:
	# Clip the passing shadow to the exact shoreline. A rectangular decal
	# would show up in the clouds below the ledge.
	var rim := Garden.Shore.trace(Garden.ORCHARD)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Geometry2D.triangulate_polygon(rim):
		var at := ORIGIN+Vector3(rim[index].x,4.044,rim[index].y)
		surface.set_uv(Vector2(at.x,at.z))
		surface.add_vertex(at)
	shadow.mesh = surface.commit()
	cast_shadow_mat.shader = preload("res://shaders/return/maw_shadow.gdshader")
	shadow.material_override = cast_shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	shadow.hide()

func above() -> bool:
	return phase<=Phase.SHADOW

func cinematic() -> bool:
	return phase==Phase.SNATCH or phase==Phase.FALL

func controls(bug: Bug) -> bool:
	return bug==hunter and bug.life>0

# Give the player first move at the next thicket. The beetle follows the
# swaying fruit until something disturbs it. It cannot forget an ambush.
func graze(game,bug: Bug,dt: float) -> bool:
	if bug!=grazer:
		return false
	var p: Vector3 = game.player.position
	if not is_instance_valid(game.bridge_roots):
		_last_bite -= dt
	if bug.life<bug.max_life or ripe[FEEDING_FRUIT]<=0 or _last_bite<=0 or p.distance_squared_to(bug.body.position)<4.4*4.4:
		grazer = null
		return false
	if p.distance_squared_to(bug.post)>18.0*18.0:
		return true
	var fruit := pods[FEEDING_FRUIT]
	var clock: float = game.time
	var bite := smoothstep(0.13,0.93,sin(2.48*clock))
	var target := fruit.position + Vector3(1.33-0.27*bite,0,-0.48+0.32*sin(clock*1.27))
	var step := (target-bug.body.position).limit_length(dt*1.53)
	bug.body.position += step
	bug.shade.position = bug.body.position+UP*0.022
	bug.glint.position = bug.body.position+UP*0.41
	bug.dir = (fruit.position-bug.body.position).normalized()
	bug.model.pose(dt,bug.dir,bite*0.21,0.46*bite,0.0,step,false)
	fruit.tick(clock,1.0,(-bug.dir*0.13-UP*0.12)*bite)
	return true

func escaping(bug: Bug) -> bool:
	return bug==hunter and phase<Phase.TURN

func _next(value: Phase) -> void:
	phase = value
	age = 0.0

func advance(game,dt: float) -> bool:
	age += dt
	var p: Vector3 = game.player.position
	_fruit(game,p,dt)
	if phase==Phase.FEAST:
		_flee(p,dt)
		if p.x> -31.8 and game.player.is_on_floor():
			game.checkpoint = LANDING
		if ((meals>=4 and p.x> -26.8) or p.x> -22.35 or (p.x> -30 and age>24.0)) and game.player.is_on_floor():
			_next(Phase.SHADOW)
			shadow.show()
			sound.advance(0.0)
	elif phase==Phase.SHADOW:
		_flee(p,dt)
		sound.advance(minf(age,2.999))
		_dark(game,smoothstep(0.0,2.4,age),Vector2(p.x-10.0+minf(age,3.0)*3.95,p.z))
		if age>=3.0 and p.y>=3.98:
			_takeoff = hunter.body.position
			_next(Phase.SNATCH)
			game._clear()
			game.charge = 0
			game.cast = 0
			game.impact = 0
			game.jump_buffer = 0
			game.player.velocity = Vector3.ZERO
			flight.begin(game,DROP,_mass,TINY)
			_flight(game,dt)
			maw.show()
	elif cinematic():
		_flight(game,dt)
		return true
	elif phase==Phase.TURN:
		if game.acid:
			resting = false
			_next(Phase.PROWL)
			game.slime.tug(Vector3.RIGHT,true)
		elif resting and (p.x>=DROP.x+0.92 or game.cast>0.0):
			resting = false
			_returning = true
			game.battled = true
	if hunter.life>0 and phase>=Phase.TURN:
		# A player can jump around the thorn wall and acquire acid farther
		# on. Keep the original hunter on its bank if they come back.
		if resting:
			if not explored_bank and (p-DROP).slide(UP).length_squared()>=0.92*0.92:
				explored_bank = true
			_feed(game,dt)
			_signal_attack(game,hunter.body.position)
		elif p.distance_squared_to(PERCH)<8.6*8.6 and p.x< -7.3:
			_hunt(game,p,dt)
		else:
			hunter.glint.hide()
			signs.hide()
			_wind = 0
			_rush = 0
			_wait = 0.62
			_pose(hunter.body.position,PERCH-hunter.body.position,dt,0)
	if phase==Phase.PROWL:
		game.slime.scale = Vector3.ONE*lerpf(TINY,1.0,smoothstep(0.0,0.49,age))
		if p.x> -6.75 and game.player.is_on_floor():
			game.checkpoint = game.SPAWN
			game.slime.scale = Vector3.ONE
			venom.finish()
			_next(Phase.BEYOND)
	if is_instance_valid(life):
		life.advance(game,dt)
	# Start on the last jump across the lilies. Finish a pass even if the
	# player turns back, and only circle again near the lookout.
	if phase==Phase.BEYOND:
		if _pass>0.0 or (p.z< -28.45 and p.z> -38.0):
			if _pass==0.0:
				sound.distant()
			_pass = _pass+dt if _pass<11.2 else 0.0
		_track(game,p,dt)
		if not game.heart or game.heart.life>0:
			ending.taste(game,dt)
	return cinematic()

func _track(game,p: Vector3,dt: float) -> void:
	if _crossing>=0:
		_glide += dt
		if _glide>6.0:
			_crossing = -1
		return
	var i: int = game.route.unlocked-4
	if i<0 or i>=game.Route.REGIONS.size() or _sightings & (1<<i):
		return
	var distance: float = p.z-game.route.zones[i].position.z
	# Wait until the player steps onto the crossing. Building the bridge or
	# looking for seeds on the previous shore must not use up a sighting.
	if distance<16.7 and distance>8.0:
		_sightings |= 1<<i
		_crossing = i
		_glide = 0.0
		sound.distant()

func _fly_by(game) -> void:
	# Fly behind the crossing in world space even if the player turns back.
	var side := -1.0 if _crossing==1 else 1.0
	var t := _glide-2.6
	var anchor: Vector3 = game.route.zones[_crossing].position+Vector3.BACK*14.0
	var across := side*7.1*t
	var height := 5.8+3.1*t+0.36*sin(2.4*t)
	if _crossing==1:
		height = 5.7+1.6*t+0.78*cos(t*1.6)
	elif _crossing==2:
		height = 5.7+2.6*t+0.95*sin(t*1.8+1.1)
	maw.show()
	maw.position = anchor+game.eye.basis*Vector3(across,height,-11.2)
	maw.scale = Vector3.ONE*(0.96+0.22*_crossing)
	maw.rotation = Vector3(0.13*sin(t),-0.44 if side>0 else PI+0.44,0.42+0.15*cos(2.4*t))
	maw.pose(_glide,0.05,1.0)

func reclaim(game,dt: float) -> bool:
	return ending.advance(game,dt,_mass,sound)

func _flee(p: Vector3,dt: float) -> void:
	var at := hunter.body.position
	if at.x< -34.85 or _leap>0:
		if _leap==0 and at.x< -35.39:
			var step := at.move_toward(Vector3(-35.21,4,4.16),dt*4.85) if p.distance_to(at)<3.15 else at
			_pose(step,step-at if at!=step else p-at,dt,0)
		else:
			_leap = minf(1.0,_leap+dt/1.03)
			var arc := Vector3(-35.35,4,4.16).lerp(Vector3(-29.45,4,4.4),_leap)
			_pose(arc+UP*1.76*sin(PI*_leap),Vector3.RIGHT,dt,0)
			hunter.shade.visible = _leap==1.0
			if _leap==1.0:
				_leap = 0.0
		return
	var goal := PIN if p.x< -25.4 else Vector3(-21.25,4,4.14)
	goal.z += 0.73*sin(age*2.7)
	var distance := p.distance_to(at)
	var flee := distance<3.12 or phase==Phase.SHADOW
	var next := at.move_toward(goal,dt*4.85) if flee else at
	var turn := next-at if at!=next else p-at
	_pose(next,turn,dt,0)

func _pose(at: Vector3,turn: Vector3,dt: float,charge: float) -> void:
	var motion := at-hunter.body.position
	hunter.body.position = at
	hunter.shade.position = at+UP*0.022
	hunter.glint.position = at+UP*0.41
	if turn.slide(UP).length_squared()>0.00001:
		hunter.dir = turn.slide(UP).normalized()
	hunter.hurt = maxf(0,hunter.hurt-dt*3.6)
	hunter.cast = maxf(0,hunter.cast-dt*3.25)
	hunter.model.on_bank = phase>=Phase.TURN
	hunter.model.pouncing = _pouncing()
	hunter.model.exposed = smoothstep(0.0,0.18,maxf(_rest,_stun))
	hunter.model.pose(dt,hunter.dir,charge,hunter.cast,hunter.hurt,motion,_wind>=LOCK)

func _pouncing() -> bool:
	return _rush>0.0 or (_wind>0.0 and not _spit)

func _dark(game,strength: float,track: Vector2) -> void:
	game.route.gloom = strength*0.83
	sun.light_energy = light*(1.0-0.8*strength)
	cast_shadow_mat.set_shader_parameter("track",track)
	cast_shadow_mat.set_shader_parameter("density",0.58*strength)

func _flight(game,dt: float) -> void:
	var t := minf(flight.READY,age+(3.0 if phase==Phase.SNATCH else 10.6))
	sound.advance(t)
	flight.advance(game,maw,t)
	var escape := smoothstep(3.21,5.86,t)
	if escape<1.0:
		_pose(_takeoff.lerp(PERCH,escape)+UP*1.65*sin(escape*PI),Vector3.RIGHT,dt,0)
	else:
		_feed(game,dt)
	hunter.shade.visible = escape>=1.0 or escape<=0.0
	var tracked: Vector3 = game.player.position
	var sweep := smoothstep(3.0,6.6,t)
	_dark(game,1.0-smoothstep(7.33,12.25,t),Vector2(
			lerpf(tracked.x+1.85,maw.position.x+5.0,sweep),tracked.z))
	if t>=10.6 and phase==Phase.SNATCH:
		_next(Phase.FALL)
		shadow.hide()
	if t>=flight.LAND and t-dt<flight.LAND:
		game.fx.burst(DROP,game.TEAL,0.62)
	if t>=flight.READY:
		maw.hide()
		flight.hide()
		game.checkpoint = DROP
		game.player.position = DROP
		game.slime.scale = Vector3.ONE*TINY
		game.player.velocity = Vector3.ZERO
		game.coyote = 0.0
		game.wait_for_jump_release = Input.is_action_pressed("garden_jump")
		hunter.body.collision_layer = 4
		hunter.post = PERCH
		_next(Phase.TURN)
		_wait = 1.04
		_rest_on_bank(game)

func _feed(game,dt: float) -> void:
	var fruit := pods[BANK_FRUIT]
	var bite := smoothstep(0.25,0.96,sin(game.time*2.35))
	var perch := fruit.position+Vector3(1.37-0.18*bite,0,-0.52+0.13*sin(game.time*1.44))
	var at := hunter.body.position.move_toward(perch,dt*1.62)
	var turn := fruit.position-at
	hunter.glint.hide()
	_pose(at,turn,dt,bite*0.19)
	fruit.tick(game.time,ripe[BANK_FRUIT],(-turn.normalized()*0.13-UP*0.10)*bite)

func _rest_on_bank(game) -> void:
	signs.hide()
	resting = true
	explored_bank = false
	_returning = false
	hunter.glint.hide()
	game.battled = false
	# Don't treat a key carried through the cutscene as the first move.
	_held_walk = Input.get_vector("garden_left","garden_right","garden_up","garden_down")
	_held_lash = Input.is_action_pressed("garden_whip")

func can_walk(direction: Vector2) -> bool:
	if direction!=_held_walk:
		_held_walk = Vector2.ZERO
	return _held_walk.is_zero_approx()

func can_lash() -> bool:
	_held_lash = _held_lash and Input.is_action_pressed("garden_whip")
	return not _held_lash

func parry(game,bug: Bug,point: Vector3) -> bool:
	if not controls(bug) or _rest>0.0 or _stun>0.0:
		return false
	game.fx.burst(point,game.WARM,0.49)
	game._sound("deflect",-2,point)
	return true

func _hunt(game,p: Vector3,dt: float) -> void:
	var at := hunter.body.position
	var towards := (p-at).slide(UP)
	var next := at
	_wait = maxf(0.0,_wait-dt)
	_rest = maxf(0.0,_rest-dt)
	_stun = maxf(0.0,_stun-dt)
	if _returning:
		next = at.move_toward(PERCH,dt*2.68)
		_returning = next!=PERCH
	elif _stun>0 or _rest>0:
		towards = hunter.dir
	elif _rush>0:
		towards = hunter.dir
		var q := at+hunter.dir*minf(dt,_rush)*RUSH_SPEED
		# Stop short of the scalloped bank. No recovery can leave the corpse
		# over empty sky or inside the next gate.
		if _on_bank(q) and game._ray(at+game.OFFSET,q+hunter.dir*0.56+game.OFFSET,1).is_empty():
			next = q
		else:
			_rush = 0.0
		_rush = maxf(0.0,_rush-dt)
		if hit_pod(game,at+Pod.CENTER,next+Pod.CENTER,RUSH_RADIUS):
			next = at
			if hunter.life==0:
				return
		elif not _bitten and next.distance_to(p)<1.02 and game.invulnerable<=0:
			_bitten = true
			if game.take_hit(towards):
				return
		if _rush==0.0 and _stun<=0:
			_rest = 0.89
			game._sound("skid",-6,next)
	elif _wind>0:
		_wind += dt
		if _wind>LOCK:
			towards = hunter.dir
		if _wind>=0.92:
			_wind = 0.0
			hunter.cast = 1.0
			if _spit:
				game._fire(hunter.body,hunter.dir)
				_wait = 0.86
				_rest = 0.64
			else:
				_rush = RUSH_TIME
				_bitten = false
				game._sound("rush",-4,at)
			_spit = not _spit
	elif _wait<=0:
		if is_instance_valid(shelter) and shelter in game.gates and not game._ray(at+game.OFFSET,p+game.OFFSET,1).is_empty():
			_spit = true
		_wind = dt
		game._sound("enemy_charge" if _spit else "rush_warn",-3,at)
	_pose(next,towards,dt,_wind/0.92)
	hunter.glint.visible = _rest>0 or _stun>0 or (_wind>0 and _spit)
	_signal_attack(game,next)

func _on_bank(at: Vector3) -> bool:
	var local := at-Vector3(-14,0,4.3)
	return Vector2(local.x/3.69,local.z/3.03).length_squared()<1.0

func _signal_attack(game,at: Vector3) -> void:
	if _stun>0:
		signs.stuck(at,age,_stun)
	else:
		signs.hide()
	var aimed := _whip_target(game,game.facing) if game.mouse_active else -1
	var threatened := -1
	if _wind>0 or _rush>0:
		var rush := _pouncing()
		var strength := 1.0 if _rush>0 else smoothstep(0.0,0.67,_wind)
		var reach := RUSH_SPEED*(_rush if _rush>0 else RUSH_TIME) if rush else 8.6
		var origin: Vector3 = at+game.OFFSET
		var wall: Dictionary = game._ray(origin,origin+hunter.dir*reach,1 if rush else 3)
		if not wall.is_empty():
			reach = maxf(0,origin.distance_to(wall.position)-(0.56 if rush else 0.0))
		if rush:
			while reach>0 and not _on_bank(at+hunter.dir*reach):
				reach = maxf(0,reach-0.1)
		threatened = _first_pod(origin,origin+hunter.dir*reach,RUSH_RADIUS if rush else SHOT_RADIUS)
		if threatened>=0:
			pods[threatened].warn(hunter.dir,strength)
			reach = minf(reach,origin.distance_to(pods[threatened].position+Pod.CENTER))
		if rush:
			signs.charge(at,age,hunter.dir,reach,strength)
	if aimed>=0 and aimed!=threatened:
		pods[aimed].warn(game.facing,0.38)

func _fruit(game,p: Vector3,dt: float) -> void:
	while _planted_zones<game.route.zones.size():
		# Practice routes can open the tide or crown first.
		var zone = game.route.zones[_planted_zones]
		var region: String = game.Route.REGIONS[game.Route.REGION_SCRIPTS.find(zone.get_script())]
		if COURT_FRUIT.has(region):
			_plant(game,zone.position+COURT_FRUIT[region])
		_planted_zones += 1
	for i in pods.size():
		var pod := pods[i]
		var offset := p-pod.position
		if offset.length_squared()>16.0*16.0:
			continue
		var pull := Vector3.ZERO
		if above() and ripe[i]>0 and pod.position.y==4.0:
			var radius := 2.45 if Input.is_action_pressed("garden_absorb") else 1.37
			if pulling[i]>0 or offset.length_squared()<radius*radius:
				pulling[i] = minf(1.0,pulling[i]+dt/0.31)
				var t := pulling[i]
				pull = (offset+UP*0.31)*t*t+UP*0.45*sin(PI*t)
				ripe[i] = 1.0-smoothstep(0.63,1.0,t)
				if t>=1.0:
					meals += 1
					game.fx.burst(p+game.OFFSET,Pod.HONEY,0.42)
					game._sound("absorb",-6).pitch_scale = 1.11+0.06*meals
					game.slime.tug(offset.slide(UP).normalized(),false)
		pod.tick(game.time,ripe[i],pull)
	if above():
		_mass = move_toward(_mass,1.53+0.088*meals,dt*0.68)
		game.slime.scale = Vector3.ONE*_mass
	elif phase==Phase.BEYOND and game.mouse_active:
		var aimed := _whip_target(game,game.facing)
		if aimed>=0:
			pods[aimed].warn(game.facing,0.38)

# Only an aimed lash should take precedence over the normal broad arc.
# A beetle or wall between the slime and the berry blocks the lash.
func _whip_target(game,dir: Vector3) -> int:
	var origin: Vector3 = game.player.position+game.OFFSET
	if phase<Phase.TURN:
		return -1
	var index := _first_pod(origin,origin+dir*game.REACH,0.44)
	if index<0 or not game._ray(origin,pods[index].position+Pod.CENTER,5).is_empty():
		return -1
	return index

func lash_fruit(game,connect_now: bool) -> Vector3:
	var i := _whip_target(game,game.swipe)
	if i<0:
		return Vector3.INF
	if connect_now:
		_burst_pod(game,i)
		game.slime.tug(game.swipe,false)
	return pods[i].position+Pod.CENTER

func _first_pod(a: Vector3,b: Vector3,radius: float) -> int:
	var first := -1
	var best := INF
	var line := b-a
	var reach := line.length()+radius
	for i in pods.size():
		if ripe[i]<=0 or pods[i].position.y>3:
			continue
		var center := pods[i].position+Pod.CENTER
		var distance := a.distance_squared_to(center)
		if distance>=best or distance>reach*reach or line.dot(center-a)<0:
			continue
		var closest := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(center,a,b)
		if center.distance_squared_to(closest)<=radius*radius:
			first = i
			best = distance
	return first

func hit_pod(game,a: Vector3,b: Vector3,radius := SHOT_RADIUS) -> bool:
	var i := _first_pod(a,b,radius)
	# The swept radius can otherwise touch a berry on the far side of a wall.
	if i<0 or not game._ray(a,pods[i].position+Pod.CENTER,1).is_empty():
		return false
	_burst_pod(game,i)
	return true

func thorn_fruit(game,at: Vector3,dir: Vector3,span: float,warning := false) -> int:
	# Check the actual line again at impact. A lash or pounce can get there first.
	for i in pods.size():
		if ripe[i]<=0 or pods[i].position.distance_squared_to(at)>pow(span+1.0,2):
			continue
		if game.skills.reaches(at,dir,pods[i].position,span):
			if not warning:
				_burst_pod(game,i)
			return i
	return -1

func _burst_pod(game,i: int) -> void:
	var center := pods[i].position+Pod.CENTER
	ripe[i] = 0
	pods[i].rupture()
	pods[i].tick(game.time,0,Vector3.ZERO)
	game.fx.burst(center,Pod.HONEY,1.34)
	game._sound("rupture",-4,center)
	for bug in game.bugs:
		var hit: Vector3 = bug.body.position+Pod.CENTER
		if bug.life<=0 or center.distance_to(hit)>BLAST_RADIUS or not game._ray(center,hit,1).is_empty():
			continue
		if bug.kind:
			game.skills.disrupt(bug,1.48)
		else:
			bug.stop_windup()
			bug.delay = 1.82
		if controls(bug):
			_stun = 2.54
			_returning = false
			_wind = 0
			_rush = 0
			_rest = 0
		elif not bug.kind:
			bug.cancel_pounce()
			bug.stagger = 1.48
			bug.pounce_next = false
		game._damage(bug,1,true,center)

func finish_pull() -> void:
	signs.hide()
	close_age = 0.0
	_pull = 0.0

# Draw the very same green sac that the shell exposed on impact. Its
# little reach repeats the orchard arc without spending the actual prize.
func offer(game,dt: float,available: bool) -> void:
	close_age = close_age+dt if available else 0.0
	if hunter.model.hold>0.0:
		return
	_emerging = minf(1.0,_emerging+dt/0.55)
	_pull = game.sip if game.absorbing==hunter else move_toward(_pull,0.0,dt*4.6)
	var home := hunter.body.position-hunter.dir*0.16
	var hero: Vector3 = game.player.position+game.OFFSET
	var up := smoothstep(0.0,1.0,_emerging)
	var bob := sin(age*5.1)
	var height := 0.52+up*(0.39+0.07*bob)+0.20*sin(PI*up)
	var tug := sin(PI*clampf(close_age/1.35,0,1))*0.16
	var at := home+UP*height+(hero-home).slide(UP)*tug
	var t := _pull*_pull
	at = at.lerp(hero,t)+UP*0.45*sin(PI*_pull)
	var size := (0.83+0.056*bob)*(1.0-0.89*t)
	hunter.model.offer_sap(at,size,1.0+0.17*sin(PI*up)-0.25*t)
	if _pull>0 or _emerging<0.44:
		signs.hide()
	else:
		signs.float_sap(at,age,hero,close_age)

func retry(game,defeated := false) -> void:
	finish_pull()
	ending.cancel(game)
	if defeated:
		# Only reset traps at posts with a living guard. A fall or a visit
		# to a cleared island cannot replenish the fruit.
		for i in range(FEEDING_FRUIT,pods.size()):
			if ripe[i]>0 or pods[i].position.y>3:
				continue
			for bug in game.bugs:
				if bug.life>0 and bug.post.distance_to(pods[i].position)<=BLAST_RADIUS:
					ripe[i] = 1.0
					pods[i].tick(game.time,1.0,Vector3.ZERO)
					break
	if above():
		_leap = 0
		game.target = focus(game,game.checkpoint)
		hunter.body.position = GRAZER if game.checkpoint==START else PIN
		hunter.shade.show()
	elif phase==Phase.TURN and hunter.life>0:
		hunter.body.position = PERCH
		_spit = true
		_stun = 0
		_rush = 0
		_wind = 0
		_rest = 0
		_wait = 1.08
		_rest_on_bank(game)
		for i in pods.size():
			if pods[i].position.x< -9 and pods[i].position.y<1:
				ripe[i] = 1.0

func focus(game,normal: Vector3) -> Vector3:
	var p: Vector3 = game.player.position
	_blend = (1.0-smoothstep(-9.5,-4.7,p.x)) if p.z> -13.0 else 0.0
	_vista = smoothstep(28.0,33.2,-p.z)*(1.0-smoothstep(35.6,41.8,-p.z))
	if above():
		return Vector3(p.x+1.63,5.03,p.z-0.36)
	if cinematic():
		return flight.target
	if _blend>0:
		return normal.lerp(Vector3(lerpf(p.x,-13.7,0.38)+0.87,0.67,p.z-0.43),_blend)
	# Open the horizon gradually on the two northern leaves. The landing
	# stays in view on the left as the animal climbs through the right.
	_wide = smoothstep(23.4,31.45,-p.z)*(1.0-smoothstep(35.6,42.5,-p.z))
	if game.heart and game.heart.life==0:
		return normal+Vector3(-0.88,0.48,-0.46)*smoothstep(0.5,2.7,game.heart.elapsed)*smoothstep(-2.0,4.0,game.Route.COURT.z-p.z)
	return normal+Vector3(5.8*_wide+1.3*_vista,0.32*_vista,-0.29*_vista)

func zoom(normal: float) -> float:
	if above():
		return 13.5+game_shadow()
	if cinematic():
		return flight.size
	return lerpf(normal+_wide*5.3,11.67,_blend)

func game_shadow() -> float:
	return smoothstep(0.0,2.0,age)*1.64 if phase==Phase.SHADOW else 0.0

func frame(game) -> void:
	panorama.frame(game,_wide,flight.altitude if cinematic() else 0.0)
	if phase!=Phase.BEYOND:
		return
	if game.heart and game.heart.life==0:
		ending.frame(game,maw)
		return
	if _crossing>=0:
		_fly_by(game)
		ending.passing(game,maw,2<<_crossing if _glide>0.56 and _glide<4.65 else 0,
				_glide,game.route.zones[_crossing].position)
		return
	maw.visible = _pass>0.0 and _pass<9.5
	if not maw.visible:
		ending.passing(game,maw,0)
		return
	# A fixed flight path beside the arch. Rise out of the clouds, glide
	# past the landing and turn away beyond the right edge of the frame.
	var rise := maxf(0.0,2.4-_pass)
	var away := maxf(0.0,_pass-5.0)
	var gliding := _pass-3.5
	var east := 12.88+0.94*gliding+0.71*away*away
	var height := -2.0+1.12*gliding-1.8*rise*rise+0.12*away*away+0.33*sin(2.94*_pass)
	var depth := -4.15-0.22*gliding*gliding
	maw.position = game.Route.BANK+game.Crossing.HOME+game.eye.basis*Vector3(east,height,depth)
	maw.scale = Vector3.ONE*1.08
	maw.rotation = Vector3(0.12*cos(_pass*1.37),lerpf(-0.31,0.24,smoothstep(3.5,7.8,_pass)),
			0.33+0.44*smoothstep(0.0,2.4,rise)+0.08*cos(2.94*_pass)-0.25*smoothstep(0.0,3.0,away))
	maw.pose(_pass,0.045,1.0)
	ending.passing(game,maw,1 if _pass>2.45 and _pass<6.2 else 0)
