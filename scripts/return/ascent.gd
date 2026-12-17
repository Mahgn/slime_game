extends Node3D
## A self-contained playable route. The previous dungeon and its saves stay independent.
const Crossing = preload("res://scripts/return/crossing.gd")
const Route = preload("res://scripts/return/route.gd")
const Grove = preload("res://scripts/return/grove.gd")
const Heart = preload("res://scripts/return/heart.gd")
const ThunderIsle = preload("res://scripts/return/thunder_isle.gd")
const Islands = preload("res://scripts/return/islands.gd")
const Spirit = preload("res://scripts/return/spirits.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const Pounce = preload("res://scripts/return/beetle_pounce.gd")
const CombatFX = preload("res://scripts/return/combat_fx.gd")
const Thaw = preload("res://scripts/return/thaw.gd")
const SPAWN := Vector3(-2.2,0.04,4.30)
const HOME := Vector3(-1.6,2.9,-2.62)
const UP := Vector3.UP
const RUN_SPEED := 4.2
const KEYMAP := {"left":KEY_A,"right":KEY_D,"up":KEY_W,"down":KEY_S,"jump":KEY_SPACE,"absorb":KEY_E,"pause":KEY_ESCAPE,"reset":KEY_R,"skill":KEY_Q,"swap":KEY_TAB}
const TEAL := Color("40f4de")
const HIT_TIME := 0.11
const WARM := Color("ffce79")
const HEARTS := 4
const REACH := 3.2
const SIP_TIME := 0.65
const WINDUP := Bug.WINDUP
const SHOT_COOLDOWN := 0.93
const OFFSET := Vector3(0,0.53,0)
const CONTACT_SOUNDS := {
	"lash": preload("res://assets/return/contact/lash.wav"),
	"carapace": preload("res://assets/return/contact/carapace.wav"),
	"split": preload("res://assets/return/contact/split.wav"),
	"etch": preload("res://assets/return/contact/etch.wav"),
	"rupture": preload("res://assets/return/contact/rupture.wav"),
	"bramble": preload("res://assets/return/contact/bramble.wav"),
	"bruise": preload("res://assets/return/contact/bruise.wav"),
	"enemy_charge": preload("res://assets/return/contact/enemy_charge.wav"),
	"enemy_spit": preload("res://assets/return/contact/enemy_spit.wav"),
	"player_spit": preload("res://assets/return/contact/player_spit.wav"),
	"impact_acid": preload("res://assets/return/contact/impact_acid.wav"),
	"thorn_warn": preload("res://assets/return/contact/thorn_warn.wav"),
	"wave_warn": preload("res://assets/return/contact/wave_warn.wav"),
	"rush_warn": preload("res://assets/return/contact/rush_warn.wav"),
	"rush": preload("res://assets/return/contact/rush.wav"),
	"skid": preload("res://assets/return/contact/skid.wav"),
	"stomp": preload("res://assets/return/contact/stomp.wav"),
	"thorn_cast": preload("res://assets/return/contact/thorn_cast.wav"),
	"storm_warn": preload("res://assets/return/contact/storm_warn.wav"),
	"thunder": preload("res://assets/return/contact/thunder.wav"),
	"flower_warn": preload("res://assets/return/contact/flower_warn.wav"),
	"gust": preload("res://assets/return/contact/gust.wav"),
	"petal": preload("res://assets/return/contact/petal.wav"),
	"blossom": preload("res://assets/return/contact/blossom.wav"),
	"guard": preload("res://assets/return/contact/guard.wav"),
	"block": preload("res://assets/return/contact/block.wav"),
	"deflect": preload("res://assets/return/contact/deflect.wav"),
	"siphon": preload("res://assets/return/contact/siphon.wav"),
	"absorb": preload("res://assets/return/contact/absorb.wav"),
	"return": preload("res://assets/return/contact/return.wav"),
	"change": preload("res://assets/return/contact/change.wav"),
	"coil": preload("res://assets/return/contact/coil.wav"),
	"stone": preload("res://assets/return/contact/stone.wav"),
	"thorns": preload("res://assets/return/contact/thorns.wav"),
	"combo": preload("res://assets/return/contact/combo.wav"),
	"unguard": preload("res://assets/return/contact/unguard.wav"),
	"ripple": preload("res://assets/return/contact/ripple.wav"),
	"foam": preload("res://assets/return/contact/foam.wav"),
}

class Bolt:
	var returned := false
	var node: Node3D
	var shooter: Node3D
	var origin: Vector3
	var velocity: Vector3
	var time := 0.0

# The standalone starting positions are used by the component tests only.
@export var crossing := false
@export var hunt := false
const Hunt = preload("res://scripts/return/hunt.gd")
var chase: Hunt
@export var sanctuary := false
var skills := preload("res://scripts/return/echo_skills.gd").new()
var route: Route
var bank_guard: Bug
var grove: Grove
var path: Crossing
var heart: Heart
var home := HOME
var cavern: AudioStreamPlayer
var preferences: SlimeGameSettings
var music := preload("res://scripts/return/chimes.gd").new()
var world: Islands
var fx := CombatFX.new()
var footprints := preload("res://scripts/return/grass_contacts.gd").new()
var eye := Camera3D.new()
var player := CharacterBody3D.new()
var slime := Spirit.new()
var shade: MeshInstance3D
var bugs: Array[Bug] = []
var bolts: Array[Bolt] = []
var family_shades: Array[MeshInstance3D] = []
var family: Array[Spirit] = []
var bridge_roots: StaticBody3D
var gates: Array[StaticBody3D] = []
var target := Vector3(-0.15,1.14,1.35)
var facing := Vector3.BACK
var gaze := Vector3.BACK
var swipe := Vector3.RIGHT
var cursor := Vector2.ZERO
var mouse_active := false
var checkpoint := SPAWN
var health := HEARTS
var hurt := 0.0
var knock := Vector3.ZERO
var invulnerable := 0.0
var cast := 0.0
var coyote := 0.0
var charge := 0.0
var jump_buffer := 0.0
var wait_for_jump_release := false
var jump_strength := 0.0
var whip_cd := 0.0
var impact := 0.0
var shot_cd := 0.0
var acid := false
var sip := 0.0
var _sound_rng := RandomNumberGenerator.new()
var _drawing := false
var _coiling := false
var _siphon_voice: AudioStreamPlayer
var _coil_voice: AudioStreamPlayer
var deflected := 0.0
var time := 0.0
var fall := 0.0
var finish := 0.0
var won := false
const Dawn = preload("res://scripts/return/dawn_garden.gd")
var sowing: Dawn
var dawn: Dawn
var moving := false
var absorbing: Bug
var battled := false
var falls := 0

func _ready() -> void:
	_inputs()
	preferences = preload("res://scripts/return/menu.gd").prepare_profile()
	get_tree().root.close_requested.connect(_stop_effects)
	wait_for_jump_release = Input.is_action_pressed("garden_jump") or Input.is_action_just_released("garden_jump")
	cavern = get_node_or_null("/root/GameSettings/CavernAmbience")
	if cavern:
		cavern.stream_paused = true
	get_viewport().msaa_3d = Viewport.MSAA_4X
	world = ThunderIsle.new() if sanctuary else Islands.new()
	add_child(world)
	world.build(crossing)
	if sanctuary:
		heart = Heart.new()
		add_child(heart)
		heart.build(self)
		acid = true
		home = Heart.HOME
		checkpoint = Heart.ENTRY
		target = heart.focus(checkpoint)
	elif crossing:
		path = Crossing.new()
		add_child(path)
		acid = true
		home = Crossing.HOME
		target = SPAWN+Vector3(2.4,0.65,-0.6)
	else:
		route = Route.new()
		add_child(route)
		route.build(hunt)
	add_child(fx)
	add_child(skills)
	skills.setup(self)
	music.follow(player, sanctuary)
	add_child(music)
	add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Keep the orthographic shadow map near the garden. Fog ends at 40 m.
	eye.far = 56.0
	eye.size = 13.2
	eye.rotation_degrees.x = -38
	eye.current = true
	eye.position = target+eye.basis.z*26
	player.position = checkpoint
	player.collision_layer = 2
	player.collision_mask = 1 | 4
	player.floor_snap_length = 0.15
	add_child(player)
	_hitbox(player,0.39,0.84)
	player.add_child(slime)
	slime.build_slime()
	shade = _shade(1.74)
	if not heart:
		_bug(Vector3(11.25,0,4.3),Bug.Role.BRIDGE)
		if crossing:
			bank_guard = bugs[0]
	if not crossing and not heart:
		_bug(Vector3(11.6,1.36,-9.12),Bug.Role.TERRACE)
		_gate(Vector3(6.08,0,4.3),true)
		_gate(Vector3(10.6,0,-0.75),false)
		route.stage_bank(self)
	for i in (0 if hunt else 3):
		var companion := Spirit.new()
		add_child(companion)
		companion.build_slime([Color("eda956"),Color("e18079"),Color("8bace0")][i], i+1)
		companion.scale = Vector3.ONE*[1.02,0.72,0.55][i]
		companion.position = path.waypoint(i,0) if crossing else HOME+Vector3((i-1)*1.03,0,0.19 if i==1 else -0.05)
		if heart:
			companion.position = heart.waypoint(i,0)
		var spot := _shade(1.45*companion.scale.x)
		spot.position = companion.position+UP*0.022
		family.append(companion)
		family_shades.append(spot)
	cursor = get_viewport().get_mouse_position()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var hud := preload("res://scripts/return/hud.gd").new()
	hud.name = "HUD"
	layer.add_child(hud)
	hud.build(self)
	if route:
		if hunt:
			chase = Hunt.new()
			add_child(chase)
			chase.build(self)
		else:
			route.opening.build(self)
			route.relatives.build(self)
		route.journey.build(self)
		preload("res://scripts/return/first_draw.gd").prepare(world)

func _process(delta: float) -> void:
	# Sample the actors after their physics steps, before the child gardens.
	footprints.capture(self, delta)
	# These actions can be held longer than their one-shot cues.
	if _drawing != (sip > 0):
		_drawing = sip > 0
		if _drawing:
			_siphon_voice = _sound("siphon")
		else:
			_cancel_sound(_siphon_voice)
	if _coiling != (charge > 0):
		_coiling = charge > 0
		if _coiling:
			_coil_voice = _sound("coil")
		else:
			_cancel_sound(_coil_voice)

func _cancel_sound(voice) -> void:
	if is_instance_valid(voice):
		voice.stop()
		voice.queue_free()

func _stop_effects() -> void:
	set_physics_process(false)
	for node in get_children():
		if node is AudioStreamPlayer:
			node.stop()
			node.stream = null

func _exit_tree() -> void:
	if is_instance_valid(cavern):
		cavern.stream_paused = false

func _inputs() -> void:
	for key in KEYMAP:
		if InputMap.has_action("garden_"+key):
			continue
		var event := InputEventKey.new()
		event.physical_keycode = KEYMAP[key]
		InputMap.add_action("garden_"+key)
		InputMap.action_add_event("garden_"+key,event)
	for key in ["whip","acid"]:
		if InputMap.has_action("garden_"+key):
			continue
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT if key=="whip" else MOUSE_BUTTON_RIGHT
		InputMap.add_action("garden_"+key)
		InputMap.action_add_event("garden_"+key,event)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		cursor = event.position
		mouse_active = true

func _hitbox(body: PhysicsBody3D,radius: float,h: float,clearance := 0.0) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = h-clearance
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = (h+clearance)*0.5
	body.add_child(node)

func _shade(width: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*width
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var texture := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0,Color(0.09,0.08,0.21,0.66))
	g.set_color(1,Color(0.09,0.08,0.21,0.0))
	texture.gradient = g
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1.0,0.5)
	mat.albedo_texture = texture
	plane.material = mat
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func _bug(at: Vector3,role: Bug.Role,kind := 0) -> void:
	bugs.append(_make_bug(at,role,kind))

func _make_bug(at: Vector3,role: Bug.Role,kind := 0,post: Node3D = null) -> Bug:
	var bug := Bug.new(at,role)
	bug.kind = kind
	if kind:
		bug.model.free()
		bug.model = preload("res://scripts/return/stone_bloom.gd").new() if kind==1 else preload("res://scripts/return/shellback.gd").new()
		bug.life = 3 if kind==1 else 5
	bug.max_life = bug.life
	var parent := post if post else self
	parent.add_child(bug.body)
	# Keep the horizontal sweep just clear of the terrace under its feet.
	_hitbox(bug.body,0.63,1.18,0.005)
	bug.body.add_child(bug.model)
	bug.model.build_beetle()
	bug.shade = _shade(2.16)
	bug.shade.position = at+UP*0.021
	bug.glint = world.halo(at+UP*0.42,[Color(0.7,1.0,0.19,0.93),skills.VIOLET,skills.AMBER][kind],2.3)
	bug.glint.hide()
	if post:
		bug.shade.reparent(post,false)
		bug.glint.reparent(post,false)
	return bug

func _gate(at: Vector3,across: bool,is_cover := false) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = PI*0.5 if across else 0.0
	add_child(body)
	Thaw.plant(body,world.resin)
	gates.append(body)
	if is_cover:
		body.set_meta("cover",true)
	elif across:
		bridge_roots = body

func _camera(dt: float) -> void:
	var p := player.position
	var t := smoothstep(-1.9,5.9,p.x)
	var start := (1.-t)*smoothstep(0.0,2.0,p.z)
	var lead := Vector3(0.96,0.65,-0.94)
	lead.x -= 2.45*smoothstep(1.8,6.6,-p.z)
	lead.x *= smoothstep(-1.5,2.8,p.x)
	lead.z += 1.28*smoothstep(4.4,8.0,-p.z)
	var floor_y := 0.0 if p.z>-4.05 else 1.36
	if p.z<0 and p.x<4.68:
		floor_y = 2.90
	var focus := Vector3(p.x,lerpf(floor_y,p.y,0.17),p.z)+lead
	focus = focus.lerp(Vector3(p.x+2.05,1.14,p.z-2.95),start)
	if route:
		var bridge := Vector3(p.x,Route.BANK.y+0.76,p.z-1.95)
		if path:
			var approach := smoothstep(4.0,9.0,-p.z)*smoothstep(4.8,7.0,9.0-p.x)
			focus = focus.lerp(bridge,approach)
			start = lerpf(start,1.0,approach)
			var bank := smoothstep(12.6,17.5,-p.z)
			focus = focus.lerp(_bank_focus(p-Route.BANK)+Route.BANK,bank)
			start = lerpf(start,0.62,bank)
		if grove:
			var link := smoothstep(32.4,37.4,-p.z)
			var glade := smoothstep(40.0,45.2,-p.z)
			focus = focus.lerp(bridge,link).lerp(grove.focus(p-Route.GLADE)+Route.GLADE,glade)
			start = lerpf(lerpf(start,1.0,link),1.86,glade)
		if route.sun:
			var link := smoothstep(54.5,60.0,-p.z)
			var court := smoothstep(63.3,69.2,-p.z)
			focus = focus.lerp(bridge,link).lerp(route.sun.focus(p-Route.SUN)+Route.SUN,court)
			start = lerpf(lerpf(start,1.0,link),2.0,court)
			start -= 1.25*(1.0-smoothstep(2.0,10.5,p.distance_to(Route.SUN+route.sun.ROOST)))
		if not route.zones.is_empty():
			var across := smoothstep(122.0,133.0,-p.z)
			focus = focus.lerp(Vector3(p.x,Route.BANK.y+0.74+0.16*(p.y-Route.BANK.y),p.z-1.08),across)
			start = lerpf(start,1.78,across)
			if route.lift:
				focus = route.lift.frame_garden(p,focus)
		if heart:
			var link := smoothstep(419.0,426.0,-p.z)
			var court := smoothstep(432.5,437.8,-p.z)
			focus = focus.lerp(bridge,link).lerp(heart.focus(p-Route.COURT)+Route.COURT,court)
			start = lerpf(lerpf(start,1.0,link),0.86,court)
	elif crossing:
		focus = _bank_focus(p)
		start = 0.62
	elif heart:
		focus = heart.focus(p)
		start = 0.86
	if chase:
		focus = chase.focus(self,focus)
	if won:
		focus = home+Vector3(0,1.30,-1.65)
	# The whale shot already accounts for camera inertia along its path.
	var directed := chase != null and chase.cinematic()
	target = focus if directed else target.lerp(focus,1.-exp(-dt*(2.5 if won else 6.8)))
	var zoom := 10.85 if won else lerpf(11.3,13.2,start)
	if chase:
		zoom = chase.zoom(zoom)
	eye.size = zoom if directed else lerpf(eye.size,zoom,1.-exp(-dt*2.25))
	eye.position = target+eye.basis.z*26
	world.set_focus(p+OFFSET)
	world.sky.set_shader_parameter("drift",Vector2(target.x,target.z)*0.016)
	if route:
		route.atmosphere(self)
		if chase:
			chase.frame(self)

func _bank_focus(p: Vector3) -> Vector3:
	var turn := smoothstep(6.6,10.0,p.x)
	var ahead := lerpf(-2.2,-0.38,smoothstep(0.0,8.0,-p.z))
	if path.limit>0 and path.limit<path.END:
		ahead += 1.24
	elif path.limit==path.END:
		ahead -= 1.42*smoothstep(8.0,10.5,-p.z)
	return Vector3(p.x,0.65+p.y*0.17,p.z)+Vector3(2.4*(1.0-turn),0,lerpf(-0.6,ahead,turn))

func _physics_process(dt: float) -> void:
	time += dt
	var origin := player.position
	var last_falls := falls
	if won:
		finish += dt
		if sowing:
			sowing.advance(dt)
		player.velocity = Vector3.ZERO
		player.position = player.position.move_toward(home+Vector3(0,0,0.36),dt*3.75)
		if route and route.sun and route.sun.rescued and not route.sun.spent:
			route.sun.flutter(self,dt)
		facing = Vector3.BACK
		if finish<2.8 and int((finish-dt)*4)!=int(finish*4):
			fx.burst(home+Vector3(sin(finish*12.)*1.72,0.95,0),WARM,0.72)
	elif not chase or not chase.advance(self,dt):
		_act(dt)
	_camera(dt)
	# Pose follows actual travel along the floor, including sliding on a wall.
	var travel := ((player.position-origin).slide(UP)/dt).limit_length(RUN_SPEED)
	if last_falls != falls:
		travel = Vector3.ZERO
	# A parked cursor must not make the slime run backwards. Keep the last
	# deliberate turn at rest, and lock the look to a cast until it finishes.
	if won:
		gaze = Vector3.BACK
	elif absorbing:
		gaze = (absorbing.body.position-player.position).slide(UP).normalized()
	elif chase and chase.close_age>0.0 and cast<=0 and travel.length()<=0.18:
		gaze = (chase.hunter.body.position-player.position).slide(UP).normalized()
	elif cast<=0 and knock.is_zero_approx() and travel.length()>0.18 and not (chase and chase.cinematic()):
		gaze = travel.normalized()
	if chase and chase.phase==Hunt.Phase.PROWL:
		chase.venom.advance(self,dt,travel)
	slime.pose(dt,gaze,travel.length()/RUN_SPEED,player.velocity.y,charge,cast,hurt,acid,
			travel,sip,player.is_on_floor() or won,skills.active,
			absorbing.kind if absorbing and not absorbing.healing else -1)
	var ground := _ray(player.position+UP*0.16,player.position-UP*4.5,1)
	shade.visible = slime.visible and not ground.is_empty()
	if shade.visible:
		var height: float = player.position.y-ground.position.y
		shade.position = ground.position+UP*0.024 + slime.foot_offset()*0.55
		shade.scale = slime.scale * lerpf(slime.foot_width(),0.65,smoothstep(0.0,2.2,height))
	if hunt or (not won and route and route.follow(self,dt)):
		return
	if heart and not won:
		heart.follow(self,dt)
		return
	if path and not won:
		path.follow(self,dt)
		return
	for i in family.size():
		var ally := family[i]
		var phase := time*3.2 + finish*3.65 - i*0.77
		var hop := maxf(0.0,sin(phase))
		var height := lerpf(0.19,0.42,smoothstep(0.0,0.42,finish))
		var lift := hop*hop*height
		var vertical := (home.y + lift - ally.position.y) / dt
		ally.position.y = home.y + lift
		var look := (player.position-ally.position).slide(UP).normalized()
		if won:
			var x: float = [-1.34,1.09,1.99][i]
			ally.position.x = move_toward(ally.position.x,home.x+x,dt*1.35)
			family_shades[i].position.x = ally.position.x
			look = Vector3(-x*0.25,0,1).normalized()
		ally.pose(dt,look,0.0,vertical,0,0,0,false,Vector3.ZERO,0.0,lift <= 0.001)


func family_hop(i: int, from: Vector3, to: Vector3, t: float, dt: float, ready_jump := 0.0) -> void:
	var ally := family[i]
	var shadow := family_shades[i]
	var previous := ally.position
	var at := from.lerp(to,t)
	var look: Vector3 = player.position-at
	var jump := t>0.0
	var lift := 0.0
	if jump:
		look = to-from
		lift = 4.0*t*(1.0-t)*(0.40+0.21*look.length())
	elif ready_jump>0.0:
		look = to-from
	else:
		var bounce := maxf(0.0,sin(time*3.2-i*0.77))
		lift = bounce*bounce*0.16
	ally.position = at+Vector3.UP*lift
	var velocity := (ally.position-previous)/dt
	var travel := velocity.slide(Vector3.UP).limit_length(RUN_SPEED)
	ally.pose(dt,look.slide(Vector3.UP).normalized(),travel.length()/RUN_SPEED,
			velocity.y,ready_jump,0,0,false,travel,0.0,lift<=0.001)
	shadow.visible = ally.visible and (not jump or not _ray(at+Vector3.UP*0.15,at-Vector3.UP*0.2,1).is_empty())
	shadow.position = at+Vector3.UP*0.022
	shadow.scale = Vector3.ONE*lerpf(1.0,0.67,minf(lift,1.0))


func awaiting_reunion() -> bool:
	return not hunt and route!=null and heart!=null and heart.gathered() and not won and skills.found<6 \
			and player.is_on_floor() and absf(player.position.y-home.y)<0.05 and player.position.distance_to(home)<2.42

func healing_nearby() -> bool:
	if health<HEARTS:
		for bug in bugs:
			if bug.healing and not bug.eaten and player.position.distance_to(bug.body.position)<=2.36 \
					and _ray(player.position+OFFSET,bug.body.position+OFFSET,1).is_empty():
				return true
	return false

func _act(dt: float) -> void:
	deflected = maxf(0,deflected-dt)
	hurt = maxf(hurt-dt*3.3,0)
	invulnerable = maxf(invulnerable-dt,0)
	cast = maxf(cast-dt*3.6,0)
	whip_cd = maxf(whip_cd-dt,0)
	shot_cd = maxf(shot_cd-dt,0)
	fall = maxf(fall-dt,0)
	if route and route.sun:
		route.sun.ferry.advance(self,dt)
	if route and route.lift:
		route.lift.advance(self,dt)
	_walk(dt)
	var p := player.position
	var limit := 0.9 if route and p.z< -11.0 else -2.0
	if chase and chase.above():
		limit = 2.7
	if route and route.lift and route.lift.over_hollow(p):
		limit += route.lift.LOW.y
	if p.y < limit:
		_return(false)
		return
	if route:
		route.advance(self,dt)
	if chase and heart and heart.life==0 and chase.reclaim(self,dt):
		_win()
		return
	if not hunt and player.is_on_floor():
		if not route and crossing:
			path.advance(p,bank_guard.life==0)
			if path.cleared:
				checkpoint = Crossing.CLEARING
		var together: bool = heart.gathered() if heart else (not route and path and path.gathered())
		if together and absf(p.y-home.y)<0.05 and p.distance_to(home)<2.42:
			if not route or skills.found>=6 or Input.is_action_just_pressed("garden_absorb"):
				_win()
				return
	var origin := eye.project_ray_origin(cursor)
	var ray := eye.project_ray_normal(cursor)
	var aim := (origin+ray*((p.y+OFFSET.y-origin.y)/ray.y)-p).slide(UP)
	# Clicking a tall thorn should work even if its tip projects past the bank.
	if chase and chase.phase==Hunt.Phase.PROWL and mouse_active:
		var picked := _ray(origin,origin+ray*eye.far,13)
		if not picked.is_empty() and picked.collider.has_meta("cover"):
			var z: float = picked.collider.position.z
			aim.z = clampf(p.z+aim.z,z-1.48,z+1.48)-p.z
	# Clicking high on the bulb should still aim at its base in the arena.
	if heart and mouse_active and _ray(origin,origin+ray*eye.far,4).get("collider")==heart.bulb:
		aim = (heart.position-p).slide(UP)
	elif route and route.sun and mouse_active and p.z<Route.SUN.z+9:
		aim = route.sun.aim_at(_ray(origin,origin+ray*eye.far,12).get("collider"),p,aim)
	elif grove and mouse_active:
		aim = grove.aim_at(_ray(origin,origin+ray*eye.far,4).get("collider"),p,aim)
	if mouse_active and aim.length()>0.12:
		facing = aim.normalized()
	skills.advance(dt)
	if (not chase or chase.can_lash()) and Input.is_action_pressed("garden_whip") and whip_cd<=0 and cast<=0.4 and sip<=0:
		swipe = facing
		gaze = swipe
		whip_cd = 0.45
		impact = HIT_TIME
		cast = 1
		_sound("lash")
	if impact>0:
		impact -= dt
		var contact := _strike(impact<=0)
		var aim_at := contact
		if not contact.is_finite():
			var end := p+OFFSET+swipe*REACH
			var barrier := _ray(p+OFFSET,end,1)
			aim_at = barrier.get("position",end)
			if impact<=0 and chase and chase.phase==Hunt.Phase.PROWL and not barrier.is_empty() and barrier.collider.has_meta("cover"):
				chase.venom.rebuff(self,aim_at)
		fx.whip(p+OFFSET,aim_at,minf(1.0,1.0-impact/HIT_TIME),contact.is_finite(),acid)
	else:
		fx.recover(p+OFFSET,dt)
	if acid and Input.is_action_pressed("garden_acid") and shot_cd<=0 and cast<=0.4:
		cast = 1
		shot_cd = SHOT_COOLDOWN
		gaze = facing
		_fire(player,facing)
	for bug in bugs:
		if not chase or not chase.controls(bug):
			_think(bug,dt)
	if not absorbing and sip<=0:
		fx.stop_siphon()
	_projectiles(dt)
	if grove:
		grove.advance(self,dt)
	if heart:
		heart.advance(self,dt)

func _steer(v: Vector3, step: Vector3, grounded: bool, dt: float) -> Vector3:
	# Ease into a run. Keep braking and reversing responsive independently
	# of the first step, including when reversing at the edge of a platform.
	var target := step * RUN_SPEED
	var opposing := clampf(-v.dot(step)/RUN_SPEED,0.0,1.0)
	var rate := 18.0 + 8.0*opposing
	if grounded:
		var gap := minf(1.0,v.distance_to(target)/RUN_SPEED)
		rate = 46.0 + 68.0*gap if step.is_zero_approx() else 34.0 + 26.0*gap + 70.0*opposing
	return v.move_toward(target,rate*dt)

func _walk(dt: float) -> void:
	var dir := Input.get_vector("garden_left","garden_right","garden_up","garden_down")
	if chase and not chase.can_walk(dir):
		dir = Vector2.ZERO
	var ground := player.is_on_floor()
	var v := player.velocity.slide(UP)-knock
	knock = knock.move_toward(Vector3.ZERO,dt*22)
	var step := Vector3(dir.x,0,dir.y)
	if dir.length()>0.1:
		moving = true
		if not mouse_active:
			facing = step
	if route and route.sun:
		step = route.sun.ferry.riding_step(player,step)
	if route and route.lift:
		step = route.lift.riding_step(player,step)
	v = _steer(v,step,ground,dt)
	coyote = 0.1 if ground else maxf(0.0,coyote-dt)
	jump_buffer = maxf(jump_buffer-dt,0)
	if wait_for_jump_release:
		wait_for_jump_release = Input.is_action_pressed("garden_jump")
	elif Input.is_action_pressed("garden_jump") and coyote>0:
		charge = minf(charge+dt/0.46,1.0)
	elif Input.is_action_just_released("garden_jump"):
		jump_buffer = 0.13
		jump_strength = charge
		charge = 0
	if jump_buffer>0 and coyote>0:
		player.velocity.y = lerpf(6.4,10.25,jump_strength)
		fx.burst(player.position+UP*0.09,TEAL,0.38)
		music.leap(jump_strength)
		coyote = 0
		jump_buffer = 0
	if coyote<=0:
		charge = 0
	# Let floor_snap_length hold the cylinder against the ground. Driving it
	# into a flat triangle seam can turn that seam into a lateral collision.
	var snap_step := ground and player.velocity.y<=0.0
	var gravity_step := dt*22.0
	player.velocity = v+knock+UP*(0.0 if snap_step else player.velocity.y-gravity_step)
	var descent := -player.velocity.y
	player.move_and_slide()
	if snap_step and not player.is_on_floor():
		# The step cleared a ledge. Accumulate gravity from this tick.
		player.velocity.y -= gravity_step
	if not ground and player.is_on_floor() and descent > 1.5 and time>0.15:
		var weight := smoothstep(2.0,10.25,descent)
		fx.burst(player.position+UP*0.08,TEAL,lerpf(0.23,0.64,weight))
		music.land(weight)

func _ray(a: Vector3,b: Vector3,mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask))

# Wind-up and impact use the same reach, cone and line of sight. Only the
# last physics tick deals damage. The nearest contact leads the drawing.
func _bat_spit(connect_now: bool) -> Vector3:
	var origin := player.position+OFFSET
	var best := 2.05*2.05
	var shot: Bolt
	for b in bolts:
		if b.shooter==player:
			continue
		var delta := b.node.position-origin
		if delta.length_squared()>best or absf(delta.y)>0.88 or delta.dot(b.velocity)>=0:
			continue
		if delta.normalized().dot(swipe)<0.72 or not _ray(origin,b.node.position,5).is_empty():
			continue
		best = delta.length_squared()
		shot = b
	if not shot:
		return Vector3.INF
	var point := shot.node.position
	if connect_now:
		# Commit to this angle once. A moving spitter can dodge its own shot.
		var source := _living_bug(shot.shooter) if is_instance_valid(shot.shooter) else null
		var back := -shot.velocity.normalized()
		if source and (source.body.position+OFFSET-point).dot(back)>0:
			back = point.direction_to(source.body.position+OFFSET)
		shot.node.queue_free()
		shot.origin = player.position
		shot.shooter = player
		shot.returned = true
		shot.time = 0.0
		shot.velocity = back*14.0
		shot.node = fx.shot(point,false,shot.velocity,true)
		slime.tug(swipe,true)
		fx.hit(point,back,true)
		_sound("deflect",-2,point)
	return point

func _strike(connect_now: bool) -> Vector3:
	if chase:
		if acid:
			var reflected := _bat_spit(connect_now)
			if reflected.is_finite():
				return reflected
		var fruit := chase.lash_fruit(self,connect_now)
		if fruit.is_finite():
			return fruit
	if heart:
		var hit := heart.strike(self,connect_now)
		if hit.is_finite():
			return hit
	if route and route.sun:
		var hit := route.sun.strike(self,connect_now)
		if hit.is_finite():
			return hit
	if grove:
		var hit := grove.strike(self,connect_now)
		if hit.is_finite():
			return hit
	var nearest := Vector3.INF
	var finished := false
	var ruptured := false
	for bug in bugs:
		if bug.life<=0 or (chase and chase.escaping(bug)):
			continue
		var v := bug.body.position-player.position
		if v.length()>REACH+0.46 or absf(v.y)>1.24 or v.slide(UP).normalized().dot(swipe)<0.64:
			continue
		if not _ray(player.position+OFFSET,bug.body.position+OFFSET,1).is_empty():
			continue
		var point := bug.body.position+UP*0.72-v.slide(UP).normalized()*0.43
		if player.position.distance_squared_to(point)<player.position.distance_squared_to(nearest):
			nearest = point
		if connect_now:
			if chase and chase.parry(self,bug,point):
				continue
			var combo := chase!=null and not bug.kind and bug!=chase.hunter and bug.sticky>0
			if combo:
				ruptured = true
				bug.sticky = 0
				fx.burst(point,CombatFX.SAP,0.84)
			_damage(bug,2 if combo else 1,false,Vector3.INF,false)
			finished = finished or bug.life==0
			slime.tug(swipe,combo or bug.life==0)
			fx.hit(point,v.normalized(),combo or bug.life==0)
	if connect_now and nearest.is_finite():
		_sound("combo" if ruptured else ("split" if finished else "carapace"))
	return nearest

func _damage(bug: Bug,amount: int, from_acid := false,source := Vector3.INF, audible := true) -> void:
	var origin := source if source.is_finite() else player.position
	# Lone beetles on the terrace and at the crossing also react to ranged hits.
	if bug.sentry or from_acid:
		bug.provoke(origin,true)
	if bug.sentry:
		for ally in bugs:
			if ally==bug or ally.life<=0 or not ally.sentry or ally.alert>0:
				continue
			if ally.post.distance_to(bug.post)<5.4 and _ray(bug.body.position+OFFSET,ally.body.position+OFFSET,1).is_empty():
				ally.provoke(origin,false)
	bug.life = maxi(0,bug.life-amount)
	bug.hurt = 1
	# Melee resolves before the beetle update, acid after it. Show contact
	# on this tick even if the next update will already be a collapse.
	bug.model.pose(0,bug.dir,bug.wind/WINDUP,bug.cast,1.0,Vector3.ZERO,bug.wind>=Bug.LOCK)
	if from_acid:
		bug.sticky = 3.0
		_sound("rupture" if bug.life==0 else "etch",0,bug.body.position)
	elif audible:
		_sound("split" if bug.life==0 else "carapace")
	if bug.life==0:
		if chase and bug==chase.hunter:
			chase.signs.hide()
		if bug.kind and bug.wind>0:
			skills.fx.cancel_warning(bug.body.position)
		bug.model.hold = CombatFX.CONTACT
		bug.body.collision_layer = 0
		bug.disengage()
		# Only the two mixed patrols have a familiar spitter to feed on.
		bug.healing = bug.kind==0 and bug.local_guard and skills.has(0) and health<HEARTS
		bug.glint.visible = bug.healing or not skills.has(bug.kind)
		if not bug.glint.visible:
			bug.eaten = true
			bug.fading = 1.0

func _think(bug: Bug,dt: float) -> void:
	if chase and chase.graze(self,bug,dt):
		return
	if bug.eaten:
		# A second defeat leaves nothing to absorb. Play the collapse on
		# the disabled body while the last acid droplets fall away.
		if bug.fading>0:
			bug.fading = maxf(0.0,bug.fading-dt/0.36)
			var size := smoothstep(0.0,0.65,bug.fading)
			bug.model.collapse(dt,1.0-bug.fading)
			bug.model.scale = Vector3.ONE * maxf(0.01,size)
			bug.shade.scale = Vector3.ONE * maxf(0.01,size)
			if bug.fading==0:
				bug.body.hide()
				bug.shade.hide()
		return
	var to := player.position-bug.body.position
	# Keep the encounter and its animation clocks running. Only skip writing
	# the rig beyond the camera, with room for its shadow and camera motion.
	bug.model.offstage = to.length_squared()>14.0*14.0 and \
			absf(eye.basis.y.dot(bug.body.position-eye.position))>eye.size*0.5+4.0
	bug.hurt = maxf(0,bug.hurt-dt*3.6)
	bug.cast = maxf(0,bug.cast-dt*3.25)
	if bug.life==0:
		bug.model.collapse(dt, sip if absorbing==bug else 0.0)
		var close := to.length()<=2.36 and _ray(player.position+OFFSET,bug.body.position+OFFSET,1).is_empty()
		if skills.has(bug.kind) and (not bug.healing or health>=HEARTS):
			if chase and bug==chase.hunter:
				chase.finish_pull()
			if absorbing==bug:
				absorbing = null
				sip = 0
			bug.eaten = true
			bug.glint.hide()
			bug.fading = 1.0
			return
		var free: bool = (absorbing==bug or (not absorbing and sip<=0)) and (bug.kind==0 or skills.core)
		var available: bool = close and free and player.is_on_floor()
		if available and Input.is_action_pressed("garden_absorb"):
			absorbing = bug
			sip += dt/SIP_TIME
			fx.siphon(bug.body.position+UP*0.34,player.position+OFFSET,sip)
			if sip>=1:
				bug.eaten = true
				bug.body.hide()
				bug.glint.hide()
				bug.shade.hide()
				if bug.healing:
					health = mini(HEARTS,health+1)
				else:
					skills.learn(bug.kind)
					health = HEARTS
				absorbing = null
				sip = 0
				fx.learned(player)
				_sound("absorb", -8)
				if not bug.healing:
					music.learned()
		elif absorbing==bug:
			absorbing = null
			sip = 0
		if chase and bug==chase.hunter:
			if bug.eaten:
				chase.finish_pull()
			else:
				chase.offer(self,dt,available)
		return
	var before := bug.body.position
	var charging := bug.wind>0
	bug.alert = maxf(0,bug.alert-dt)
	bug.brace = maxf(0,bug.brace-dt)
	var visible := bug.in_range(player.position)
	var opening := bug.role==Bug.Role.BRIDGE and is_instance_valid(bridge_roots)
	if visible:
		# A spitter can tear open the cover between it and the slime.
		var block := _ray(before+OFFSET,player.position+OFFSET,1)
		visible = block.is_empty() or (opening and block.collider==bridge_roots) \
				or (bug.kind==0 and block.collider.has_meta("cover"))
	bug.sticky = maxf(0,bug.sticky-dt)
	bug.observe(bugs, visible, dt)
	bug.glint.visible = bug.sticky>0
	if bug.kind:
		skills.think(bug,dt,visible)
		return
	if chase and Pounce.advance(self,bug,dt,visible):
		return
	bug.advance(dt,player,visible,opening)
	if bug.wind>0 and not charging:
		battled = true
		bug.inhale = _sound("enemy_charge",-2,bug.body.position)
	if bug.wind>=WINDUP:
		_fire(bug.body,bug.dir)
		bug.fired()
		bug.pounce_next = true
	bug.model.pose(dt,bug.dir,bug.wind/WINDUP,bug.cast,bug.hurt,bug.body.position-before,bug.wind>=Bug.LOCK)

func _fire(who: Node3D,dir: Vector3) -> void:
	var bolt := Bolt.new()
	var enemy := who!=player
	bolt.shooter = who
	bolt.origin = who.position
	bolt.velocity = dir*(6.35 if enemy else 14.0)
	bolt.node = fx.shot(who.position+OFFSET,enemy,bolt.velocity,chase!=null and who==chase.hunter.body,
			player if enemy and chase and acid else null)
	bolts.append(bolt)
	_sound("enemy_spit" if enemy else "player_spit",0,who.position)

func _living_bug(body: Node) -> Bug:
	for bug in bugs:
		if bug.body==body and bug.life>0:
			return bug
	return null

func _projectiles(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var b := bolts[i]
		b.time += dt
		var a := b.node.position
		var end := a+b.velocity*dt
		var collision := _ray(a,end,13 if b.shooter==player else 3)
		if chase and chase.hit_pod(self,a,collision.get("position",end)):
			b.node.queue_free()
			bolts.remove_at(i)
			continue
		if collision.is_empty() and b.time<2.1:
			b.node.position = end
			continue
		b.node.queue_free()
		bolts.remove_at(i)
		if collision.is_empty():
			continue
		var target_body: Node = collision.collider
		var point: Vector3 = collision.position
		var incoming := b.velocity.normalized()
		var strong := false
		var victim := _living_bug(target_body) if b.shooter==player else null
		var bud := path.open_bud(target_body) if crossing and b.shooter==player else -1
		if heart and target_body==heart.bulb:
			if b.shooter==player and (not route or route.landed==Route.FINAL):
				if heart.life>0:
					_sound("deflect",-2,point)
				heart.wake(self)
		elif heart and b.shooter==player and heart.sprout(self,target_body):
			fx.burst(point,WARM,0.68)
		elif b.shooter==player and target_body.has_meta("garden"):
			target_body.get_meta("garden").splash(target_body.position)
			fx.burst(point,WARM,0.68)
		elif route and route.sun and b.shooter==player and route.sun.contact(self,target_body):
			fx.burst(point,WARM,0.68)
		elif grove and b.shooter==player and grove.contact(self,target_body):
			fx.burst(point,WARM,0.68)
		elif bud>=0:
			music.bloom(bud)
			fx.burst(point,WARM,0.81)
		elif target_body is StaticBody3D and target_body in gates:
			_sound("bramble")
			_dissolve(target_body,point)
		elif target_body==player and invulnerable<=0:
			strong = true
			if take_hit(incoming):
				return
		elif victim:
			if victim.blocks(incoming,b.origin):
				victim.provoke(b.origin,true)
				deflected = 1.65
				fx.burst(point,WARM,0.82)
				_sound("deflect",0,point)
			else:
				_damage(victim,2 if b.returned else 1,true,b.origin)
			strong = victim.life==0
		else:
			_sound("impact_acid",-5,point)
		fx.splat(point,incoming,b.shooter!=player and not target_body.has_meta("cover"),strong)

func take_hit(incoming: Vector3) -> bool:
	if skills.block(incoming):
		return false
	if route and route.sun and route.sun.shield(self):
		return false
	health -= 1
	knock = incoming*2.2
	player.velocity += knock
	invulnerable = 1.08
	hurt = 1
	slime.recoil(incoming,CombatFX.CONTACT)
	_sound("bruise")
	if health<=0:
		_return(true)
		return true
	return false

func _dissolve(body: StaticBody3D,point: Vector3) -> void:
	if body==bridge_roots:
		bridge_roots = null
	gates.erase(body)
	body.collision_layer = 0
	Thaw.dissolve(body,point)

func _clear(reset_survivors := false,keep_cooldowns := false) -> void:
	fx.reset()
	deflected = 0
	skills.clear(keep_cooldowns)
	if route:
		for zone in route.zones:
			zone.retry()
			zone.sip_core = false
	slime.reset_impact()
	bolts.clear()
	for bug in bugs:
		bug.model.hold = 0.0
		bug.hurt = 0.0
		bug.sticky = 0.0
		bug.disengage()
		bug.cast = 0.0
		bug.delay = 1.12
		var rematch := reset_survivors and bug.life>0 and not (chase and chase.escaping(bug))
		if rematch:
			bug.life = bug.max_life
			bug.body.velocity = Vector3.ZERO
		if rematch or (bug.kind==2 and bug.life>0):
			bug.body.position = bug.post
			bug.shade.position = bug.post+UP*0.021
			bug.glint.position = bug.post+UP*0.42
			bug.glint.hide()
		if bug.fading>0:
			bug.fading = 0
			bug.body.hide()
			bug.shade.hide()

func _return(defeated: bool) -> void:
	var keep_cooldowns := hunt and not defeated
	_clear(hunt and defeated,keep_cooldowns)
	_sound("return",-3 if defeated else 0)
	if grove:
		grove.retry()
	if heart:
		heart.retry(defeated)
	player.position = checkpoint
	if route and route.sun:
		route.sun.ferry.retry(self)
	player.velocity = Vector3.ZERO
	knock = Vector3.ZERO
	fall = 0.72
	charge = 0
	jump_buffer = 0
	impact = 0
	if not keep_cooldowns:
		whip_cd = 0
		shot_cd = 0
	cast = 0
	hurt = 0
	coyote = 0
	sip = 0
	absorbing = null
	invulnerable = 1.42
	falls += 1
	if chase:
		chase.retry(self,defeated)
	if defeated:
		health = HEARTS
	fx.burst(checkpoint+OFFSET,TEAL,1.15)

func _win() -> void:
	won = true
	_clear()
	hurt = 0
	charge = 0
	cast = 0
	fx.burst(home+UP,WARM,1.58)
	music.home()
	if slime.blossom:
		for i in family.size():
			family[i].sprout_flower(slime.blossom.mesh,0.46+0.29*i)
	if skills.found>0:
		sowing = Dawn.new()
		sowing.position = home
		add_child(sowing)
		sowing.bloom(self)
		if skills.found==6:
			dawn = sowing

func _sound(key: String,db: float = 0,at := Vector3.INF) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.stream = CONTACT_SOUNDS[key]
	# Keep telegraphs aligned with animation. Vary impacts independently of AI.
	var spread := 0.024 if key.ends_with("_warn") or key=="enemy_charge" else 0.06
	node.pitch_scale = 1.0 + _sound_rng.randf_range(-spread, spread)
	if at.is_finite():
		db -= 4.5*smoothstep(4.0,12.0,player.position.distance_to(at))
	node.volume_db = db-3
	if AudioServer.get_bus_index("Effects")>=0:
		node.bus = "Effects"
	add_child(node)
	node.finished.connect(node.queue_free)
	node.play()
	return node
