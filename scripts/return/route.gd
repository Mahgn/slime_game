extends Node3D
## All causeways and gardens share one coordinate system. Progress
## only advances, but walking back across any completed bridge is always legal.
const Islands = preload("res://scripts/return/islands.gd")
const BellGarden = preload("res://scripts/return/bell_garden.gd")
const SunGarden = preload("res://scripts/return/sun_garden.gd")
const SunPath = preload("res://scripts/return/sun_path.gd")
const ThunderIsle = preload("res://scripts/return/thunder_isle.gd")
const SkyBridge = preload("res://scripts/return/sky_bridge.gd")
const Crossing = preload("res://scripts/return/crossing.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const Grove = preload("res://scripts/return/grove.gd")
const Heart = preload("res://scripts/return/heart.gd")
const BANK := Vector3(0,2.9,-22.0)
const GLADE := Vector3(11.45,2.9,-51.6)
const SUN := Vector3(11.45,2.9,-74.0)
const ECHO := Vector3(11.45,2.9,-144.0)
const COURT := Vector3(11.45,2.9,-444.0)
const FINAL := 7
const EchoGarden = preload("res://scripts/return/echo_garden.gd")
const REGIONS := ["nursery","tide","crown"]
const REGION_SCRIPTS := [
	preload("res://scripts/return/nursery.gd"),
	preload("res://scripts/return/tide.gd"),
	preload("res://scripts/return/crown.gd"),
]
var zones: Array[EchoGarden] = []
var sun: SunPath
const LilyLift = preload("res://scripts/return/lily_lift.gd")
var lift: LilyLift
const SEATS := [Vector3(-2.2,0,4.35),Vector3(1.48,0,4.88),Vector3(2.42,0,4.29)]
const HOP := 0.46
var gardens: Array[Islands] = []
var bridges: Array[SkyBridge] = []
var hops: Array[PackedVector3Array] = []
var hop_time := 0.0
var landed := 0
var unlocked := 0
const Opening = preload("res://scripts/return/opening.gd")
const Relatives = preload("res://scripts/return/grove_family.gd")
var opening: Opening
var relatives: Relatives
var gloom := 0.0
var journey := preload("res://scripts/return/journey.gd").new()
var _bank: Crossing
var _sentry: Bug

func build(solo := false) -> void:
	if not solo:
		opening = Opening.new()
		relatives = Relatives.new()
		add_child(opening)
		add_child(relatives)
	add_child(journey)
	_garden(Islands.new(),BANK,true)
	_garden(BellGarden.new(),GLADE,false)
	_garden(SunGarden.new(),SUN,false)
	var summit := ThunderIsle.new()
	summit.lookout = solo
	_garden(summit,COURT,false)
	gardens.back().halo(Vector3(-7.3,0.65,-7.5),Color(1.0,0.62,0.32,0.74),10.6)
	_link(-2.0,-9.7,BANK.z+7.65)
	_link(GLADE.x,BANK.z-15.6,GLADE.z+9.0)
	_link(SUN.x,GLADE.z-9.0,SUN.z+8.0)
	_link(ECHO.x,SUN.z-56.0,ECHO.z+8.0)

# From the right-hand lip of the starting cliff, the player can already see
# across the gap. Keep the buds and guard outside the combat simulation.
func stage_bank(game) -> void:
	_bank = Crossing.new()
	_bank.position = BANK
	_bank.process_mode = PROCESS_MODE_DISABLED
	game.add_child(_bank)
	_sentry = game._make_bug(BANK+Vector3(11.25,0,4.3),Bug.Role.BRIDGE)
	_sentry.body.process_mode = PROCESS_MODE_DISABLED
	_sentry.patrol_offset = BANK

func _garden(isle: Islands,at: Vector3,lilies: bool) -> void:
	isle.position = at
	add_child(isle)
	isle.build(lilies,true)
	gardens.append(isle)

func _link(x: float,south: float,north: float,shore: Node3D = null) -> void:
	var link := SkyBridge.new()
	add_child(link)
	link.build(x,south,north,BANK.y,shore)
	bridges.append(link)

# Finish the next skyline while it is still beyond the camera. The distant
# shore can be seen through the arch, but has no physics, actors or updates.
const PROP_SLICE_USEC := 650
const SHORE_SLICE_USEC := 350
const NURSERY_SLICE_USEC := 1050
var _pending: EchoGarden
var _exit_link: SkyBridge
var _prepared := false
var _resume_frame := 0

# The bells, the sun puzzle and the last flower sit on terrain built at startup.
# Stage their meshes under the same budget, leaving all game references empty.
signal resume_props
var _ahead: Node3D
var _props_deadline := 0

func _pace_props() -> void:
	if _props_deadline and Time.get_ticks_usec() >= _props_deadline:
		await resume_props

func _stage_props(game,scene: Script) -> void:
	# A practice start may skip the sun puzzle entirely.
	if _ahead and _ahead.get_script()!=scene:
		_discard_props()
	if _ahead and not _props_deadline:
		return
	_props_deadline = Time.get_ticks_usec()+PROP_SLICE_USEC
	if _ahead:
		resume_props.emit()
		return
	_ahead = scene.new()
	_ahead.position = GLADE if scene==Grove else (COURT if scene==Heart else SUN)
	_ahead.process_mode = PROCESS_MODE_DISABLED
	_ahead.hide()
	var parent: Node = self if scene==SunPath else game
	parent.add_child(_ahead)
	await _ahead.build(game,_pace_props)
	_props_deadline = 0
	_ahead.show()

func _discard_props() -> void:
	_props_deadline = 0
	resume_props.emit()
	_ahead.free()
	_ahead = null

func _open_props(game,scene: Script) -> Node3D:
	if not _ahead or _ahead.get_script()!=scene:
		_stage_props(game,scene)
	if _props_deadline:
		_props_deadline = 0
		resume_props.emit()
	var active := _ahead
	_ahead = null
	active.process_mode = PROCESS_MODE_INHERIT
	if scene!=Grove:
		active.populate(game)
	return active

func _process(_dt: float) -> void:
	if Engine.get_process_frames() < _resume_frame:
		return
	if unlocked==1 and not get_parent().grove:
		_stage_props(get_parent(),Grove)
	elif unlocked==2 and not sun:
		_stage_props(get_parent(),SunPath)
	elif unlocked==FINAL-1 and zones.size()==REGIONS.size() and not get_parent().heart:
		_stage_props(get_parent(),Heart)
	var index := unlocked-3
	if index>=0 and index<REGIONS.size() and index==zones.size() and not _prepared:
		prepare_next(get_parent(),index)

func _assemble(game,index: int,deadline: int) -> void:
	_pending = REGION_SCRIPTS[index].new()
	_pending.game = game
	_pending.position = ECHO+Vector3.FORWARD*(100.0*index)
	_pending.build_deadline = deadline
	_pending.hide()
	_pending.process_mode = PROCESS_MODE_DISABLED
	add_child(_pending)
	await _pending.build(false,true)
	_exit_link = SkyBridge.new()
	_exit_link.process_mode = PROCESS_MODE_DISABLED
	_exit_link.hide()
	add_child(_exit_link)
	var z := _pending.position.z
	await _exit_link.build(ECHO.x,z-84.0,z-100+(7.7 if index==2 else 8.0),BANK.y,
			gardens[3] if index==2 else null,0,_pending._pace)
	await _pending.prepare_guards()
	await _pending._pace()
	_pending.show()
	_prepared = true

func prepare_next(game,index: int) -> void:
	# All three gardens have a long approach. Slower machines have fewer
	# frames to spend on it before reaching the next arch.
	var fps := maxi(1,roundi(Engine.get_frames_per_second()))
	var budget := clampi(roundi(SHORE_SLICE_USEC * 75.0 / fps),SHORE_SLICE_USEC,850)
	if index == 0:
		budget = NURSERY_SLICE_USEC
	var deadline := Time.get_ticks_usec()+budget
	if not _pending:
		_assemble(game,index,deadline)
	elif not _prepared:
		_pending.build_deadline = deadline
		_pending.continue_build.emit()

func open_zone(game,index: int) -> EchoGarden:
	# A practice scene can jump straight to any arch, even mid-preparation.
	if _ahead:
		_discard_props()
	if _pending and _pending.get_script()!=REGION_SCRIPTS[index]:
		_pending.free()
		if _exit_link:
			_exit_link.free()
		_prepared = false
	if not _pending:
		_assemble(game,index,0)
	elif not _prepared:
		_pending.build_deadline = 0
		_pending.continue_build.emit()
	var zone := _pending
	zone.build_deadline = 0
	zone.process_mode = PROCESS_MODE_INHERIT
	_exit_link.process_mode = PROCESS_MODE_INHERIT
	_exit_link.show()
	gardens.append(zone)
	zones.append(zone)
	if REGIONS[index]=="crown":
		lift = zone.lift
	bridges.append(_exit_link)
	zone.populate()
	_pending = null
	_exit_link = null
	_prepared = false
	return zone

func _unlock(game) -> void:
	var link := bridges[unlocked]
	link.activate()
	game.fx.burst(link.position+Vector3.UP*0.25,game.WARM,1.1)
	game.music.opening()
	hops.clear()
	hop_time = 0.0
	for i: int in game.family.size():
		var lane := (i-1)*0.65
		var points := PackedVector3Array([game.family[i].position])
		if unlocked==0:
			if opening.struck:
				points[0] = opening.REUNION[i]
			points[0].y = BANK.y
		if unlocked==1:
			# The others can still be on the lilies. Their bridge route
			# starts at the end of the last hop, never in midair.
			points[0] = game.path.waypoint(i,Crossing.END)
		elif unlocked==2:
			# Pass on either side of the tuned bell, clear of the clapper.
			var flank := -1.9 if i==0 else 1.4+(i-1)*0.97
			for z in [1.8,-1.0,-3.85]:
				points.append(GLADE+Vector3(flank,0,z))
		var from := points[-1]
		var finish: Vector3
		if unlocked==0:
			finish = game.path.waypoint(i,0)
		elif unlocked==1:
			finish = GLADE+SEATS[i]
		elif unlocked==2:
			finish = SUN+SunPath.SEATS[i]
		elif unlocked<FINAL-1:
			finish = zones.back().position+EchoGarden.SEATS[i]
		else:
			finish = game.heart.waypoint(i,0)
		var count := ceili((from.z-finish.z)/2.22)
		for j in range(1,count):
			var z := lerpf(from.z,finish.z,float(j)/count)
			points.append(Vector3(link.position.x+lane,link.position.y,z))
		points.append(finish)
		hops.append(points)
	unlocked += 1
	# Don't overlap the first bridge effects and the NEXT island's build.
	_resume_frame = Engine.get_process_frames()+3

func _arrive(game,at: Vector3) -> void:
	landed = unlocked
	game.checkpoint = at
	game.health = game.HEARTS
	game.fx.burst(game.player.position+game.OFFSET,game.TEAL,0.75)

func advance(game,dt: float) -> void:
	journey.advance(game,dt)
	if unlocked<=1 and not game.hunt:
		opening.advance(game,dt)
	for link in bridges:
		link.advance(dt,game.player)
	if sun:
		sun.advance(game,dt)
	for zone in zones:
		var z: float = game.player.position.z-zone.position.z
		zone.visit(dt,z<8 and z> -84)
	if not game.player.is_on_floor():
		return
	var p: Vector3 = game.player.position
	if unlocked==0:
		if p.x<1.6 and p.z<0.0 and absf(p.y-BANK.y)<0.05 and game.acid:
			if not game.hunt:
				opening.reunite(game)
			game.checkpoint = Vector3(-2.2,2.94,-6.8)
			game.path = _bank
			_bank.process_mode = PROCESS_MODE_INHERIT
			game.crossing = true
			game.home = BANK+Crossing.HOME
			_sentry.body.process_mode = PROCESS_MODE_INHERIT
			game.bank_guard = _sentry
			game.bugs.append(_sentry)
			_sentry = null
			_bank = null
			_unlock(game)
		elif p.x>7.66 and p.z<6.56 and p.z>1.1 and game.checkpoint==game.SPAWN:
			game.checkpoint = Vector3(7.84,0.05,4.3)
		elif p.z< -4.5 and p.x>5.0 and absf(p.y-1.36)<0.05:
			game.checkpoint = Vector3(10.3,1.42,-5.7)
	elif unlocked==1:
		if landed==0 and p.z<BANK.z+7.18:
			_arrive(game,BANK+game.SPAWN)
		game.path.advance(p-BANK,game.bank_guard.life==0)
		if game.path.cleared:
			game.checkpoint = BANK+Crossing.CLEARING
		# The hero's first safe landing beyond both lilies calls the stones.
		# The length of the followers' queue must not hold up the player.
		if game.path.limit==Crossing.END:
			game.crossing = false
			game.checkpoint = BANK+Crossing.HOME+Vector3.UP*0.04
			game.grove = _open_props(game,Grove)
			_unlock(game)
	elif unlocked==2:
		if landed==1 and p.z<GLADE.z+8.45:
			_arrive(game,GLADE+Grove.ENTRY)
		if landed==2:
			game.grove.visit(game,p-GLADE)
			if game.grove.complete() and p.z<GLADE.z-3.1 and absf(p.x-GLADE.x)<4.0:
				game.checkpoint = GLADE+Vector3(0,0.04,-4.9)
				sun = _open_props(game,SunPath)
				_unlock(game)
	elif unlocked==3:
		if landed==2 and p.z<SUN.z+7.56:
			_arrive(game,SUN+SunPath.ENTRY)
		if landed==3:
			sun.visit(game,p-SUN)
			if (sun.complete if game.hunt else sun.together) and p.z<SUN.z-50.4 and absf(p.x-SUN.x)<4.0:
				game.checkpoint = SUN+Vector3(0,0.04,-51)
				open_zone(game,0)
				_unlock(game)
	elif unlocked<FINAL:
		var zone: EchoGarden = zones.back()
		var local := p-zone.position
		if landed!=unlocked and local.z<7.5:
			_arrive(game,zone.position+EchoGarden.ENTRY)
		if landed==unlocked and (zone.complete if game.hunt else zone.flight>=1) and local.z< -79 and absf(local.x)<4:
			game.checkpoint = zone.position+Vector3(0,0.04,-79.2)
			if unlocked<FINAL-1:
				open_zone(game,unlocked-3)
			else:
				game.sanctuary = true
				game.heart = _open_props(game,Heart)
				game.home = COURT+Heart.HOME
			_unlock(game)
	elif p.z<COURT.z+7.12 and (landed!=FINAL or game.checkpoint!=COURT+Heart.ENTRY):
		# The court is a checkpoint on every return, but heals only on first arrival.
		if landed!=FINAL:
			_arrive(game,COURT+Heart.ENTRY)
		else:
			game.checkpoint = COURT+Heart.ENTRY
		# Crossing back onto the same shore must register as a fresh landing.
		zones.back().last_shore = -1

func follow(game,dt: float) -> bool:
	if unlocked==0:
		if not game.hunt:
			opening.follow(game,dt)
		return true
	if unlocked==2 and game.path and not game.path.gathered():
		game.path.follow(game,dt)
		return true
	if not hops.is_empty():
		if not game.hunt and unlocked==1 and hop_time==0.0 and opening.greet(game,dt):
			return true
		hop_time += dt
		var done := true
		for i in 3:
			var points := hops[i]
			var duration := 0.40 if unlocked==1 else HOP
			var t := clampf((hop_time-0.18*i)/duration,0,points.size()-1)
			var n := floori(t)
			done = done and n==points.size()-1
			game.family_hop(i,points[n],points[mini(n+1,points.size()-1)],t-n,dt)
		if done:
			hops.clear()
		return true
	if unlocked>=4 and unlocked<FINAL:
		zones.back().carry(dt)
		return true
	if unlocked==3:
		sun.follow(game,dt)
		return true
	if unlocked==2:
		relatives.follow(game,dt)
		return true
	return false

func atmosphere(game) -> void:
	journey.frame(game)
	var z: float = -game.target.z
	var dusk := smoothstep(7.0,18.0,z)
	dusk = lerpf(dusk,1.0,opening.gloom if opening else gloom)
	var grove := smoothstep(35.0,47.0,z)
	var sunlit := smoothstep(58.0,70.0,z)
	var violet := smoothstep(126.0,138.0,z)
	var sea := smoothstep(225.0,241.0,z)
	var storm := smoothstep(325.0,341.0,z)
	var dawn := smoothstep(425.0,438.0,z)
	game.world.sky.set_shader_parameter("evening",dusk-0.64*grove-0.28*sunlit+0.69*violet-0.58*sea+0.70*storm-0.21*dawn)
	game.world.sky.set_shader_parameter("weather",Vector3(violet-sea,sea-storm,storm-dawn))
	var env := get_world_3d().environment
	env.fog_depth_begin = 28.0+dusk+dawn
	env.fog_depth_end = 40.0+5.0*dusk-dawn
	env.fog_light_color = Color("648fa6").lerp(Color("806f90"),dusk).lerp(Color("649b9f"),grove).lerp(Color("d8b484"),sunlit).lerp(Color("9985b0"),violet).lerp(Color("76bbbb"),sea).lerp(Color("786987"),storm).lerp(Color("ac91a3"),dawn)
	for isle in gardens:
		isle.set_focus(game.player.position+game.OFFSET)

func hint(game) -> Array:
	var p: Vector3 = game.player.position
	for zone in zones:
		var local := p-zone.position
		if local.z<8 and local.z> -84:
			return zone.clues(local)
	return []
