extends Node3D
## Runtime belongs to this slime. Cooldowns are indexed by species, never by slot.
signal harvested(at: Vector3)

const Bug = preload("res://scripts/return/beetle_enemy.gd")
const NAMES := ["Кислота","Каменные шипы","Панцирь"]
const DELAYS := [0.93,2.2,3.0]
const AMBER := Color("ffcb69")
const VIOLET := Color("ceacff")
var game
var fx := preload("res://scripts/return/echo_fx.gd").new()
var core := false
var known := 0
var active := 0
var pending := 0
var guard := 0.0
var spent := 0
var found := 0
var combos := 0
var cooldowns := [0.0,0.0,0.0]
var winding := 0.0
var origin := Vector3.ZERO
var direction := Vector3.FORWARD
var learned_at := -INF

func setup(owner_game) -> void:
	game = owner_game
	add_child(fx)
	fx.setup()

func has(kind: int) -> bool:
	return game.acid if kind==0 else known>=kind

func unlock() -> void:
	core = true
	game.fx.learned(game.player)
	game.music.learned()
	game._sound("absorb", -8)

func learn(kind: int) -> void:
	learned_at = game.time
	if kind==0:
		game.acid = true
		return
	known = maxi(known,kind)
	if active==0 or not danger():
		equip(kind)
	else:
		pending = kind

func equip(kind: int) -> void:
	if pending==kind:
		learned_at = game.time
	active = kind
	pending = 0

func harvest(at: Vector3) -> void:
	found += 1
	game.health = mini(game.health+1,game.HEARTS)
	harvested.emit(at)
	game.fx.burst(at,AMBER,1.1)
	game.music.harvest()

func danger() -> bool:
	if winding>0 or guard>0:
		return true
	if game.heart and game.heart.life>0 and game.heart.phase!=game.heart.Phase.BUD:
		return true
	for bug in game.bugs:
		if bug.life>0 and _threat(bug):
			return true
	for bolt in game.bolts:
		if bolt.shooter!=game.player and bolt.node.position.distance_to(game.player.position)<9:
			return true
	return false

func _threat(bug: Bug) -> bool:
	if bug.wind>0 or bug.rush>0:
		return true
	var p: Vector3 = game.player.position
	var at := bug.body.position
	if not bug.in_range(p) or not game._ray(at+game.OFFSET,p+game.OFFSET,1).is_empty():
		return false
	if not bug.kind:
		return true
	var gap := (p-at).slide(Vector3.UP)
	if bug.kind==1:
		return reaches(at,gap.normalized(),p,11.0)
	return absf(p.y-at.y)<0.42 and (gap.length()<=4.2 or _runway(bug,gap.normalized(),gap.length())>0)

func advance(dt: float) -> void:
	if fx:
		fx.advance(dt)
	for i in [1,2]:
		cooldowns[i] = maxf(0,cooldowns[i]-dt)
	if guard>0:
		guard = maxf(guard-dt,0)
		if guard==0 and fx:
			fx.guard(game.player,false)
			game._sound("unguard",-3)
	if winding>0:
		winding = maxf(0,winding-dt)
		if winding==0:
			_erupt()
	if not active:
		return
	if pending and not danger():
		equip(pending)
	elif known==2 and Input.is_action_just_pressed("garden_swap"):
		if not danger():
			equip(3-active)
			game._sound("change",-2)
	if not Input.is_action_just_pressed("garden_skill") or game.sip>0 or cooldowns[active]>0 or winding>0:
		return
	if active==1 and not game.player.is_on_floor():
		return
	cooldowns[active] = DELAYS[active]
	if active==2:
		guard = 1.2
		if fx:
			fx.guard(game.player,true)
		game._sound("guard")
	else:
		winding = 0.35
		origin = game.player.position
		direction = game.facing
		fx.line(origin,direction,false,true)
		game.gaze = direction
		game.cast = 1
		game.fx.burst(origin+direction*0.68,VIOLET,0.48)
		game._sound("thorn_cast")

func block(incoming: Vector3, contact_db := 0.0) -> bool:
	if guard<=0:
		return false
	guard = 0.0
	spent += 1
	if fx:
		fx.guard(game.player,false)
	game.fx.burst(game.player.position+game.OFFSET-incoming*0.54,AMBER,1.14)
	game._sound("block",contact_db)
	return true

func reaches(at: Vector3,dir: Vector3,end: Vector3,limit := 5.0) -> bool:
	var v := end-at
	var length := v.dot(dir)
	if length<0 or length>limit or absf(v.y)>0.42 or absf(v.dot(dir.cross(Vector3.UP)))>0.90:
		return false
	if not game._ray(at+game.OFFSET,end+game.OFFSET,1).is_empty():
		return false
	for i in ceili(length*2.0):
		var spot := at+dir*(i*0.5+0.24)
		if game._ray(spot+Vector3.UP*0.26,spot-Vector3.UP*0.26,1).is_empty():
			return false
	return true

func _erupt() -> void:
	if fx:
		fx.line(origin,direction,false,false)
	var hit := false
	var consumed := false
	var killed := false
	for bug in game.bugs:
		if bug.life<=0 or not reaches(origin,direction,bug.body.position):
			continue
		var combo: bool = bug.sticky>0
		if combo:
			combos += 1
			bug.sticky = 0
			game.fx.burst(bug.body.position+game.OFFSET,Color("d4ff63"),1.15)
		game._damage(bug,3 if combo else 2,false,Vector3.INF,false)
		hit = true
		consumed = consumed or combo
		killed = killed or bug.life==0
		game.fx.hit(bug.body.position+game.OFFSET,direction,bug.life==0)
	# Resolve damage for each target, play the strongest result only once.
	var on_heart: bool = game.heart != null and reaches(origin,direction,game.heart.position)
	if hit:
		game._sound("combo" if consumed else ("split" if killed else "carapace"))
	elif not on_heart:
		game._sound("stone")
	if game.chase:
		game.chase.thorn_fruit(game,origin,direction,5.0)
	if game.route:
		for zone in game.route.zones:
			if absf(origin.z-zone.position.z+37)<48:
				zone.spikes(origin-zone.position,direction)
	if on_heart:
		game.heart.pierce(game,direction)

# Shellbacks stay on their own patch of solid ground. Test the front feet,
# not just the centre, before drawing a lane and again as the shell moves.
func _footing(bug: Bug,p: Vector3,dir: Vector3) -> bool:
	if p.distance_squared_to(bug.post)>5.25*5.25:
		return false
	for side in [-0.38,0.38]:
		var foot: Vector3 = p+dir*0.49+Vector3.UP.cross(dir)*side
		if game._ray(foot+Vector3.UP*0.16,foot-Vector3.UP*0.16,1).is_empty():
			return false
	return true

func _runway(bug: Bug,dir: Vector3,dist: float) -> float:
	var at := bug.body.position
	var span := 0.0
	for i in 15:
		var step := (i+1)*0.35
		if step>dist+0.12 or not _footing(bug,at+dir*step,dir):
			break
		span = step
	return span if span>=1.4 else 0.0

func _step(bug: Bug,dir: Vector3,step: float) -> bool:
	var next := bug.body.position + dir*step
	if not _footing(bug,next,dir):
		return false
	var collision := bug.body.move_and_collide(dir*step,false,0.0001)
	bug.shade.position = bug.body.position+Vector3.UP*0.021
	bug.glint.position = bug.body.position+Vector3.UP*0.42
	return not collision

func _rush(bug: Bug,dt: float) -> void:
	var step := minf(8.6*dt,bug.rush)
	var v: Vector3 = game.player.position-bug.body.position
	var flat := v.slide(Vector3.UP)
	var contact := flat.length()<=1.13+step and flat.dot(bug.dir)>0 and absf(v.y)<0.62
	if contact or not _step(bug,bug.dir,step):
		bug.rush = 0.0
	else:
		bug.rush = maxf(0.0,bug.rush-step)
	if bug.rush<=0:
		game.fx.burst(bug.body.position+bug.dir*0.54,AMBER,0.59)
		bug.cast = 1.0
		# At the end of a long approach, threaten only a camper still in
		# the lane. A dodge leaves the full recovery window.
		var gap: Vector3 = (game.player.position-bug.body.position).slide(Vector3.UP)
		var lined_up := gap.dot(bug.dir)>0 and absf(gap.dot(Vector3.UP.cross(bug.dir)))<1.04
		var follow := not contact and lined_up and gap.length()<=4.2 and bug.body.position.distance_to(bug.post)>4.8
		bug.delay = 0.15 if follow else 1.32
		if follow and gap.length()<2.0:
			# The rush stopped just short. Circle before the next wave,
			# keeping the full warning and a chance to jump.
			bug.cast = 0.40
			bug.delay = 0.96
		bug.brace = 0
		if contact and game.invulnerable<=0 and game._ray(bug.body.position+game.OFFSET,game.player.position+game.OFFSET,1).is_empty():
			var previous := spent
			game.take_hit(bug.dir)
			if game.chase and spent>previous:
				_rebound(bug)
		else:
			game._sound("skid",0,bug.body.position)

func disrupt(bug: Bug,seconds: float) -> void:
	if bug.life<=0:
		return
	if bug.kind and bug.wind>0:
		fx.cancel_warning(bug.body.position)
	bug.stop_windup()
	bug.cancel_pounce()
	bug.brace = 0.0
	bug.fork_dir = Vector3.ZERO
	bug.dodge_side = 0.0
	bug.stagger = seconds
	bug.delay = maxf(bug.delay,seconds+0.34)

func _rebound(shell: Bug) -> void:
	# The shell always takes the impact. Line up the charge to catch its partner too.
	var at: Vector3 = game.player.position
	var dir := -shell.dir
	const SPAN := 9.6
	fx.rebound(at,dir,SPAN)
	for bug: Bug in game.bugs:
		if bug.life<=0 or (bug!=shell and (at.distance_squared_to(bug.body.position)>100.0 or not reaches(at,dir,bug.body.position,SPAN))):
			continue
		game._damage(bug,1,false,at,false)
		disrupt(bug,1.35)
		game.fx.burst(bug.body.position+game.OFFSET,AMBER,0.7)

# A paired bloom remembers one grounded dodge. Cover that side next time,
# but only on a wide patch where the opposite step stays on solid ground.
func _fork(bug: Bug,flat: Vector3) -> Vector3:
	if bug.dodge_side==0 or flat.length()<2.8:
		return Vector3.ZERO
	var at := bug.body.position
	var across := Vector3.UP.cross(flat.normalized())*bug.dodge_side
	var start := at+flat
	var tip := flat+across*1.72
	if not reaches(start,-across,start-across*1.8):
		return Vector3.ZERO
	if not game._ray(start+game.OFFSET,start-across*1.8+game.OFFSET,4).is_empty():
		return Vector3.ZERO
	if not reaches(at,tip.normalized(),at+tip,11.0):
		return Vector3.ZERO
	return tip.normalized()


func _thorn_lane(at: Vector3,dir: Vector3,span: float,warning: bool) -> int:
	if not game.chase:
		return -1
	if game.route:
		for zone in game.route.zones:
			if absf(at.z-zone.position.z+37)<48:
				zone.thorn_lane(at-zone.position,dir,span,warning)
	return game.chase.thorn_fruit(game,at,dir,span,warning)

func _thorns_hit(bug: Bug,flat: Vector3) -> bool:
	var at := bug.body.position
	var p: Vector3 = game.player.position
	var fork := bug.fork_dir
	fx.line(at,bug.dir,true,false,bug.span)
	var hit := reaches(at,bug.dir,p,bug.span)
	bug.dodge_side = 0.0
	if not bug.fork_dir.is_zero_approx():
		fx.line(at,bug.fork_dir,true,false,bug.span)
		hit = hit or reaches(at,bug.fork_dir,p,bug.span)
		bug.fork_dir = Vector3.ZERO
	elif bug.paired and not hit and game.player.is_on_floor():
		var side := flat.dot(Vector3.UP.cross(bug.dir))
		if absf(side)>0.9 and flat.dot(bug.dir)>0:
			bug.dodge_side = signf(side)
	_thorn_lane(at,bug.dir,bug.span,false)
	if not fork.is_zero_approx():
		_thorn_lane(at,fork,bug.span,false)
	return hit


# A shellback cuts across an approach to a living bloom. Lock both the
# predicted position and the run-up before showing the warning.
func _intercept(bug: Bug,dist: float) -> bool:
	if not bug.paired or dist<2.65:
		return false
	var p: Vector3 = game.player.position
	var speed: Vector3 = game.player.get_real_velocity().slide(Vector3.UP)
	for ally: Bug in game.bugs:
		if ally.kind!=1 or ally.life<=0 or ally.post.distance_to(bug.post)>=7.0:
			continue
		var gap := ally.body.position-p
		if gap.length()>4.5 or gap.length()<2.1 or speed.dot(gap.normalized())<1.4:
			continue
		# Allow for the windup and first strides. Stop short of the
		# bloom, leaving its base and the return path clear.
		var lead := (speed*0.88).limit_length(gap.length()-1.2)
		var cut := (p-bug.body.position+lead).slide(Vector3.UP)
		var dir := cut.normalized()
		var run := _runway(bug,dir,cut.length())
		if run<cut.length()-0.7 or run<1.4:
			continue
		bug.dir = dir
		bug.runup = run
		return true
	return false


func _prepare(bug: Bug,dist: float) -> bool:
	var at := bug.body.position
	if bug.kind==1:
		bug.span = 5.0 if dist<=5.0 else minf(dist+0.72,11.0)
		if dist>11.0 or not reaches(at,bug.dir,game.player.position,bug.span):
			return false
		var flat: Vector3 = (game.player.position-at).slide(Vector3.UP)
		bug.fork_dir = _fork(bug,flat)
		if not bug.fork_dir.is_zero_approx():
			# Include the radial component of a diagonal sidestep in both
			# the painted length and the damage check.
			bug.span = clampf(dist+1.65,5.0,11.0)
			bug.dir = flat.normalized()
			fx.line(at,bug.fork_dir,true,true,bug.span)
		fx.line(at,bug.dir,true,true,bug.span)
		bug.thorn_pod = _thorn_lane(at,bug.dir,bug.span,true)
		if not bug.fork_dir.is_zero_approx():
			var other := _thorn_lane(at,bug.fork_dir,bug.span,true)
			if bug.thorn_pod<0:
				bug.thorn_pod = other
	elif _intercept(bug,dist):
		fx.lane(at,bug.dir,bug.runup)
	elif dist<=4.2:
		fx.wave(at,4.2,true)
	else:
		bug.runup = _runway(bug,bug.dir,dist)
		if bug.runup<=0:
			return false
		fx.lane(at,bug.dir,bug.runup)
	var cue := "thorn_warn" if bug.kind==1 else ("rush_warn" if bug.runup>0 else "wave_warn")
	bug.inhale = game._sound(cue,-2,at)
	return true

func think(bug: Bug,dt: float,visible: bool) -> void:
	var at := bug.body.position
	var diff: Vector3 = game.player.position-at
	var flat := diff.slide(Vector3.UP)
	var dist := flat.length()
	var bloom := bug.kind==1
	bug.delay = maxf(0,bug.delay-dt)
	if bug.stagger>0:
		bug.stagger = maxf(0,bug.stagger-dt)
		bug.brace = 0.0
		bug.model.pose(dt,bug.dir,0.0,bug.cast,bug.hurt,Vector3.ZERO,false)
		return
	if bug.engaged and not visible and bug.rush<=0 and bug.wind<=0 and bug.alert<=0:
		bug.disengage()
	bug.engaged = visible or bug.wind>0 or bug.rush>0 or (bug.engaged and bug.alert>0)
	if bug.rush>0:
		_rush(bug,dt)
	elif bug.wind>0:
		bug.wind += dt
		if bug.thorn_pod>=0:
			game.chase.pods[bug.thorn_pod].warn(bug.dir,0.45+bug.wind)
		if bug.wind>=0.65:
			bug.fired()
			if bug.runup>0:
				bug.rush = bug.runup
				bug.runup = 0
				game._sound("rush",0,at)
			else:
				var hit := _thorns_hit(bug,flat) if bloom else dist<=4.2 and absf(diff.y)<0.30
				if not bloom:
					fx.wave(at,4.2,false)
					bug.flank *= -1
				game._sound("thorns" if bloom else "stomp",-2,at)
				if hit and game.invulnerable<=0 and game._ray(at+game.OFFSET,game.player.position+game.OFFSET,1).is_empty():
					if game.take_hit(flat.normalized()):
						return
	elif visible and dist>0.01:
		bug.dir = flat.normalized()
		if bug.delay<=0 and absf(diff.y)<0.42:
			# Predict the first part of a crossing only. The line remains
			# fixed for the full windup, and a stationary slime is never led.
			if bloom and dist>2.4:
				var drift: Vector3 = game.player.get_real_velocity().slide(Vector3.UP).slide(bug.dir)
				bug.dir = (flat+(drift*0.24).limit_length(0.74)).normalized()
			if _prepare(bug,dist):
				bug.wind = dt
			elif not bloom and at.distance_to(bug.post)>0.1:
				# No safe lane from here. Give ground until another run-up
				# fits or the attacker moves back into wave range.
				_step(bug,at.direction_to(bug.post),minf(dt*1.9,at.distance_to(bug.post)))
		elif not bloom and bug.delay>0.34 and bug.delay<1.10 and bug.cast<=0 \
				and (dist<4.2 or (bug.alert>0 and at.distance_to(bug.post)>4.2)):
			var side := Vector3.UP.cross(bug.dir)*bug.flank
			var approach := clampf((dist-2.45)*0.65,-0.65,0.65) if dist<4.2 else -0.5
			var step := (side+bug.dir*approach).normalized()
			# Curve inward at the patrol limit. Reversing the flank alone
			# leaves both steps outside the circle, pinning the shell.
			var outward := (at-bug.post).normalized()
			if at.distance_to(bug.post)>5.0 and step.dot(outward)>-0.18:
				step = (step.slide(outward)-outward*0.32).normalized()
			if not _step(bug,step,dt*1.52):
				bug.flank *= -1
	elif not bloom and bug.returning and bug.alert<=0 and not at.is_equal_approx(bug.post):
		bug.dir = at.direction_to(bug.post)
		_step(bug,bug.dir,minf(dt*1.9,at.distance_to(bug.post)))
	elif bug.alert<=0:
		# Rooted blooms and the lone shell at the first inlet watch their
		# approach. Later shells range along the banks with their partner.
		bug.patrol(dt, game.player, bloom or not bug.paired)
	if bug.brace>0 and bug.wind<=0 and bug.rush<=0:
		bug.dir = bug.guard_dir
	var pose := bug.wind/0.65
	if bug.brace>0:
		if fx:
			fx.brace(bug)
		pose = maxf(pose,0.59)
	if bug.rush>0:
		pose = 1.0
	bug.model.pose(dt,bug.dir,pose,bug.cast,bug.hurt,bug.body.position-at,bug.wind>0 or bug.rush>0)

func clear(keep_cooldowns := false) -> void:
	winding = 0
	guard = 0
	if not keep_cooldowns:
		cooldowns.fill(0.0)
	if fx:
		fx.clear()
