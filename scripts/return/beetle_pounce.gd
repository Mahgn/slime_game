extends RefCounted
## Slime-height charges for ordinary spitters. The prologue hunter owns
## its own pursuit. Both share the pollen track, fruit and sound cues.
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const Hunt = preload("res://scripts/return/hunt.gd")
const UP := Vector3.UP
const WINDUP := 0.76

static func advance(game,bug: Bug,dt: float,visible: bool) -> bool:
	var at := bug.body.position
	if bug.stagger>0:
		bug.stagger = maxf(0,bug.stagger-dt)
		bug.delay = maxf(0,bug.delay-dt)
		if bug.sticky>0:
			_tracks(game,bug).stuck(at,game.time,bug.stagger)
		if bug.tracks and (bug.stagger<=0 or bug.sticky<=0):
			bug.tracks.hide()
		bug.model.pose(dt,bug.dir,0.0,bug.cast,bug.hurt,Vector3.ZERO,false)
		return true
	if bug.rush>0:
		_travel(game,bug,dt)
	elif bug.runup>0 or (visible and _start(game,bug,dt)):
		bug.wind += dt
		_warn(game,bug)
		if bug.wind>=WINDUP:
			bug.stop_windup()
			bug.pounce_next = false
			bug.rush = bug.runup
			bug.runup = 0.0
			game._sound("rush",-4,at)
	else:
		return false
	if bug.life>0:
		var pose := 1.0 if bug.rush>0 else bug.wind/WINDUP
		bug.model.pose(dt,bug.dir,pose,bug.cast,bug.hurt,bug.body.position-at,pose>0.54)
	return true

static func _start(game,bug: Bug,dt := 0.0) -> bool:
	# advance() spends the final rest tick before choosing a shot. Decide
	# on that same tick or a guard with a cooldown will always shoot first.
	if not bug.pounce_next or bug.wind>0 or bug.delay>dt:
		return false
	var at := bug.body.position
	var gap: Vector3 = game.player.position-at
	var flat := gap.slide(UP)
	var dist := flat.length()
	if absf(gap.y)>0.42 or dist<0.5 or dist>6.15:
		return false
	var dir := flat/dist
	if not game._ray(at+game.OFFSET,at+game.OFFSET+flat,1).is_empty():
		return false
	# Leave room to overshoot. Never start a lunge across a gap just
	# because the player happens to be visible on its other side.
	var runway: float = game.skills._runway(bug,dir,dist+1.25)
	if runway<=0 or runway+1.13<dist:
		return false
	bug.engaged = true
	bug.delay = 0.0
	bug.goal = at
	bug.dir = dir
	bug.runup = runway
	game.battled = true
	bug.inhale = game._sound("rush_warn",-3,at)
	return true

static func _tracks(game,bug: Bug) -> Bug.Tracks:
	if not bug.tracks:
		bug.tracks = Bug.Tracks.new()
		game.add_child(bug.tracks)
	return bug.tracks

static func _warn(game,bug: Bug) -> void:
	var strength := smoothstep(0.0,0.42,bug.wind)
	var origin := bug.body.position+Hunt.Pod.CENTER
	var reach := bug.runup
	var wall: Dictionary = game._ray(origin,origin+bug.dir*reach,1)
	if not wall.is_empty():
		reach = maxf(0,origin.distance_to(wall.position)-0.58)
	var i: int = game.chase._first_pod(origin,origin+bug.dir*reach,Hunt.RUSH_RADIUS)
	if i>=0:
		var pod: Hunt.Pod = game.chase.pods[i]
		pod.warn(bug.dir,strength)
		reach = minf(reach,origin.distance_to(pod.position+Hunt.Pod.CENTER))
	_tracks(game,bug).charge(bug.body.position,game.time,bug.dir,reach,strength)

static func _travel(game,bug: Bug,dt: float) -> void:
	var at := bug.body.position
	var step := minf(Hunt.RUSH_SPEED*dt,bug.rush)
	var start := at+Hunt.Pod.CENTER
	if game.chase.hit_pod(game,start,start+bug.dir*step,Hunt.RUSH_RADIUS):
		return
	var gap: Vector3 = game.player.position-at
	var flat := gap.slide(UP)
	var contact: bool = absf(gap.y)<0.62 and flat.dot(bug.dir)>0 and flat.length()<=1.15+step \
			and game._ray(at+game.OFFSET,game.player.position+game.OFFSET,1).is_empty()
	if not contact and game.skills._step(bug,bug.dir,step):
		bug.rush = maxf(0,bug.rush-step)
		if bug.rush>0:
			bug.tracks.charge(bug.body.position,game.time,bug.dir,bug.rush,1.0)
			return
	bug.cancel_pounce()
	bug.cast = 1.0
	bug.stagger = 0.46 if contact else 0.91
	bug.delay = 1.08
	bug.goal = bug.body.position
	game.fx.burst(bug.body.position+bug.dir*0.52,game.WARM,0.56)
	if contact and game.invulnerable<=0:
		game.take_hit(bug.dir)
	else:
		game._sound("skid",-3,bug.body.position)
