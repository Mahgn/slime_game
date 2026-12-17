extends RefCounted
## Shared encounter state and the spitter’s footwork.
const Beetle = preload("res://scripts/return/beetle.gd")
const Tracks = preload("res://scripts/return/hunt_signs.gd")
enum Role { BRIDGE, TERRACE }
const UP := Vector3.UP
const WINDUP := 0.88
const LOCK := 0.58
const REST := 1.68
const RECOVERY := 0.34
const ACCEL := 19.0

var body := CharacterBody3D.new()
var model := Beetle.new()
var shade: MeshInstance3D
var glint: Node3D
var kind := 0
var sticky := 0.0
var local_guard := false
var healing := false
var alert := 0.0
var source := Vector3.ZERO
var brace := 0.0
var guard_dir := Vector3.ZERO
var guard_arc: MeshInstance3D
var runup := 0.0
var rush := 0.0
var pounce_next := true
var stagger := 0.0
var thorn_pod := -1
var tracks: Tracks
var span := 5.0
var dodge_side := 0.0
var fork_dir := Vector3.ZERO
var flank := 1.0
var life := 3
var max_life := 3
var delay := 0.0
var wind := 0.0
var inhale: AudioStreamPlayer
var dir := Vector3.LEFT
var hurt := 0.0
var cast := 0.0
var eaten := false
var fading := 0.0

var role: Role
var post: Vector3
var patrol_offset := Vector3.ZERO
var sentry := false
var goal: Vector3
var engaged := false
var _pending_step := false
var _speed := 0.0
var _rng := RandomNumberGenerator.new()
var _watch := Vector3.ZERO
var _look := Vector3.ZERO
var _pause := 0.0
var returning := false
var _patrol_side := 1.0
var paired := false


func _init(at: Vector3, job: Role) -> void:
	role = job
	model.terrace = role == Role.TERRACE
	post = at
	goal = post
	_rng.seed = hash(at)
	_pause = _rng.randf_range(0.55, 1.5)
	_patrol_side = -1.0 if _rng.randf() < 0.5 else 1.0
	body.position = post
	body.collision_layer = 4
	body.collision_mask = 1 | 2
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	if role == Role.TERRACE:
		dir = Vector3.BACK


func stop_windup() -> void:
	wind = 0.0
	thorn_pod = -1
	if is_instance_valid(inhale):
		inhale.stop()
		inhale.queue_free()
		inhale = null


func cancel_pounce() -> void:
	runup = 0.0
	rush = 0.0
	stagger = 0.0
	if tracks:
		tracks.hide()


func disengage() -> void:
	stop_windup()
	cancel_pounce()
	pounce_next = true
	engaged = false
	alert = 0.0
	brace = 0.0
	dodge_side = 0.0
	fork_dir = Vector3.ZERO
	_pending_step = false
	goal = post
	_speed = 0.0
	returning = true
	_pause = _rng.randf_range(1.7, 2.4)
	model.browse = 0.0


func provoke(origin: Vector3, direct: bool) -> void:
	if not engaged:
		goal = body.position
		_speed = 0.0
	source = origin
	alert = maxf(alert, 3.6 if direct else 1.6)
	var to := (source-body.position).slide(UP)
	if kind and direct and stagger<=0 and to.length() > 5.0:
		guard_dir = to.normalized()
		brace = 2.45
	if not kind and direct and wind < LOCK and runup<=0 and rush<=0:
		_pending_step = false
		goal = _choose_step(to)
		if role == Role.BRIDGE:
			var side := UP.cross(to.normalized())*1.35
			var a := _bound(body.position+side)
			var b := _bound(body.position-side)
			goal = a if a.distance_to(body.position)>b.distance_to(body.position) else b


func blocks(incoming: Vector3, from: Vector3) -> bool:
	return brace>0 and (from-body.position).slide(UP).length()>5.0 and guard_dir.dot(-incoming)>0.67


func in_range(p: Vector3) -> bool:
	if alert > 0 and absf(p.y-post.y)<2.2:
		return p.distance_squared_to(body.position) < 14.0*14.0
	# A quiet patrol should not pull a player resting on the previous shore.
	var dist := p.distance_to(post)
	if engaged:
		dist = minf(dist, p.distance_to(body.position))
	if p.y < post.y - 0.5 or dist >= 10.25:
		return false
	if local_guard:
		if kind == 2:
			return dist<5.85
		return dist<(6.6 if kind else 8.6)
	if sentry:
		return p.x < post.x+4.0
	p -= patrol_offset
	if role == Role.BRIDGE:
		return p.x > 2.24 and p.z > 0.05
	return p.z < -4.15 and p.x > 4.5


# Stay inside the flat portions of islands.gd, clear of the checkpoint,
# the cliff lips and the bases of the columns. Both rectangles are convex.
func _bound(p: Vector3) -> Vector3:
	if sentry:
		return Vector3(clampf(p.x, post.x-1.6, post.x+1.3), post.y, clampf(p.z, post.z-1.1, post.z+1.1))
	if role == Role.BRIDGE:
		p -= patrol_offset
		return Vector3(clampf(p.x, 10.36, 12.62), 0.0, clampf(p.z, 2.5, 6.0))+patrol_offset
	return Vector3(clampf(p.x, 9.38, 12.08), post.y, clampf(p.z, -9.24, -7.52))


func _choose_step(to: Vector3) -> Vector3:
	var ahead := to.normalized()
	var across := UP.cross(ahead)
	var pos := body.position
	var distance := to.length()
	if sentry:
		# Give ground when crowded. Keep the more open firing angle
		# instead of repeatedly walking into the same end of the patch.
		var centre := pos + ahead * clampf(distance - 4.1, -1.15, 0.82)
		var left := _bound(centre + across * 1.85)
		var right := _bound(centre - across * 1.85)
		return left if (left-pos).dot(across) > (pos-right).dot(across) else right
	if role == Role.BRIDGE:
		if distance > 3.8:
			# After dodging a distant shot, advance on that flank. Cutting
			# straight back across the bridge puts us in the same volley.
			if alert > 0 and distance > 7.5:
				var flank_side := signf((pos - post).dot(across))
				return _bound(pos + ahead * 1.25 + across * flank_side * 0.52)
			# Approach on a slight diagonal, keeping the bridge exit open.
			return _bound(pos + ahead * 1.25 + across * 0.82)
		if distance < 2.35:
			return _bound(pos - ahead * 0.85)
		return pos
	# On the terrace, prefer the open flank. When crowded the beetle
	# also backs away.
	var center := pos + ahead * clampf(distance - 3.6, -0.85, 0.72)
	var a := _bound(center + across * 2.32)
	var b := _bound(center - across * 2.32)
	return a if (a-pos).dot(across) > (pos-b).dot(across) else b


func _walk(dt: float, player: CharacterBody3D, strolling := false) -> void:
	var remaining := goal - body.position
	var speed := 3.25 if role == Role.TERRACE else 2.25
	if strolling:
		speed = 0.72 if kind == 2 else 1.06
	var braking_speed := sqrt(2.0 * ACCEL * remaining.length())
	_speed = move_toward(_speed, minf(speed, braking_speed), dt * ACCEL)
	var motion := remaining.limit_length(_speed * dt)
	# Never shove the slime or slip under a landing jump.
	var gap := (player.position - body.position).slide(UP)
	if gap.dot(motion) > 0.0 and (gap - motion).length() < 1.20:
		goal = body.position
	elif body.move_and_collide(motion, false, 0.0001):
		goal = body.position
	if goal.is_equal_approx(body.position):
		_speed = 0.0
	shade.position = body.position + UP * 0.021
	glint.position = body.position + UP * 0.42


func observe(others: Array, visible: bool, dt: float) -> void:
	if _watch.is_zero_approx():
		_watch = dir
		_look = _watch.rotated(UP, _patrol_side * 0.48)
		if sentry:
			for other in others:
				if other != self and other.sentry and post.distance_to(other.post) < 7.0:
					paired = true
					break
	if visible or alert > 0.0:
		model.browse = move_toward(model.browse, 0.0, dt * 7.0)
	if not paired or not visible or wind > 0 or rush > 0 or delay > dt:
		return
	# Don't stack two warnings on top of one another. Only yield to a
	# partner already committing, never change the line of either attack.
	for other in others:
		if other != self and other.sentry and other.wind > 0 and other.wind < 0.5 \
				and post.distance_to(other.post) < 7.0:
			delay = 0.52 - other.wind
			return


func patrol(dt: float, player: CharacterBody3D, rooted := false) -> void:
	if returning:
		if not post.is_equal_approx(body.position):
			dir = body.position.direction_to(post)
			goal = post
			_walk(dt, player)
			return
		returning = false
		_look = _watch
	if post.distance_squared_to(player.position) > 24.0 * 24.0:
		return
	var moving := not goal.is_equal_approx(body.position)
	if not moving:
		_pause -= dt
		if _pause <= 0.0:
			_patrol_side *= -1.0
			_look = _watch.rotated(UP, _patrol_side * _rng.randf_range(0.32, 1.08))
			_pause = _rng.randf_range(0.85, 2.25)
			if not rooted:
				var step := Vector3(_patrol_side, 0, _rng.randf_range(-0.74, 0.74))
				if not sentry:
					# Walk along the opening shot, preserving the line through
					# the roots and the narrow jump shot up the terrace.
					step = _watch * _patrol_side
				goal = _bound(post + step * _rng.randf_range(0.68, 1.07))
				moving = not goal.is_equal_approx(body.position)
	var facing := body.position.direction_to(goal) if moving else _look
	var angle := dir.signed_angle_to(facing, UP)
	dir = dir.rotated(UP, clampf(angle, -dt*3.1, dt*3.1)).normalized()
	if moving and absf(angle) < 0.72:
		_walk(dt, player, true)
	model.browse = move_toward(model.browse, 0.0 if moving else 1.0, dt * 2.8)


func _aim(to: Vector3, velocity: Vector3) -> Vector3:
	var straight := to.normalized()
	if role == Role.BRIDGE:
		return straight
	# Sample only lateral movement. No correction once the legs brace.
	var lateral := velocity.slide(UP).slide(straight)
	var lead := (lateral * 0.24).limit_length(minf(1.20, to.length() * 0.35))
	return (to + lead).normalized()


func advance(dt: float, player: CharacterBody3D, visible: bool, roots_closed: bool) -> void:
	delay = maxf(delay - dt, 0.0)
	if not visible:
		if alert>0:
			# A provoked spitter follows through on a locked line when the
			# slime ducks behind the rim. Terrain still blocks the shot.
			if wind >= LOCK:
				wind += dt
				return
			stop_windup()
			engaged = false
			returning = true
			dir = (source-body.position).slide(UP).normalized()
			if not goal.is_equal_approx(body.position):
				_walk(dt, player)
			return
		if engaged:
			disengage()
		patrol(dt, player, roots_closed and not sentry)
		return

	var to := (player.position - body.position).slide(UP)
	# Don't walk back into held fire while the attacker is still in sight.
	# Breaking sight or backing out of range lets the alert run out.
	if alert > 0 and to.length_squared() < 13.0 * 13.0:
		alert = maxf(alert, 0.8)
	# Directly overhead there is no horizontal aim. A committed shot
	# still goes out on its original line if the slime jumps across it.
	if wind < LOCK and to.length_squared() < 0.01:
		stop_windup()
		return
	if not engaged:
		engaged = true
		if alert <= 0:
			goal = body.position
			_speed = 0.0
		_pending_step = role == Role.TERRACE and delay <= 0.0 and goal.is_equal_approx(body.position)
	if _pending_step and delay <= REST - RECOVERY and not roots_closed:
		goal = _choose_step(to)
		_pending_step = false
	if wind < LOCK and not goal.is_equal_approx(body.position):
		dir = to.normalized()
		if hurt > 0.0 and alert <= 0:
			# The whip interrupts the initial dash. After an acid hit the
			# spitter sidesteps and starts aiming without waiting to stop.
			goal = body.position
			_speed = 0.0
		else:
			_walk(dt, player)
			if alert <= 0:
				return
	if delay > 0.0:
		if cast <= 0.0:
			dir = to.normalized()
		return
	if wind < LOCK:
		dir = _aim(to, player.get_real_velocity())
	wind += dt


func fired() -> void:
	cast = 1.0
	stop_windup()
	delay = REST
	_pending_step = true
