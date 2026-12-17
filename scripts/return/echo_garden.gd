extends "res://scripts/return/sun_garden.gd"
## Shared shore rules. Each garden owns its geometry, puzzles and local coordinates.
const SkyBridge = preload("res://scripts/return/sky_bridge.gd")
const Bug = preload("res://scripts/return/beetle_enemy.gd")
const Blossom = preload("res://scripts/return/echo_blossom.gd")
const WaterLily = preload("res://scripts/return/lily.gd")
const ENTRY := Vector3(0,0.04,5.75)
const SEATS := [Vector3(-2,0,4.2),Vector3(1.7,0,4.6),Vector3(2.6,0,4.15)]
var game
var complete := false
var paths: Array[SkyBridge] = []
var shores: Array[PackedVector2Array] = []
var refuges: Array[Vector3] = []
var last_shore := 0
var relic: Node3D
var seeds: Array[Node3D] = []
var _tokens: Array[MeshInstance3D] = []
var ferry: Node3D
var flight := 0.0
var sip_core := false
var _jewels: Dictionary[Color,ArrayMesh] = {}
var _seed_mesh: ArrayMesh
var _rosette_mesh: ArrayMesh
var _guard_post: Node3D

func design() -> void: pass
func muster() -> void: pass

func prepare_guards() -> void:
	_guard_post = preload("res://scripts/return/guard_post.gd").new()
	add_child(_guard_post)
	await muster()

func populate() -> void:
	_guard_post.activate(game)
	_guard_post = null

func tick(_dt: float,_p: Vector3) -> void: pass
func hint(_p: Vector3) -> Array: return []
func spikes(_at: Vector3,_dir: Vector3) -> void: pass
func thorn_lane(_at: Vector3,_dir: Vector3,_span: float,_warning: bool) -> void: pass
func splash(_at: Vector3) -> void: pass
func retry() -> void: pass

func _first_garden() -> void:
	spring_sites = []
	tapered = true
	light_corner = Vector2(-60,-91)
	light_span = 120.0
	rng.seed = hash(position)
	await design()
	await _pace()
	await _arch(Vector3(0,0,-81.55))
	await _pace()
	for i in seeds.size():
		var socket := Vector3(-2.15 if i==0 else 2.15,1.91,-81.03)
		_gem(self,socket,Vector3(0.23,0.36,0.17),Color("354465"))
		var token := _gem(self,socket+Vector3.BACK*0.095,Vector3(0.18,0.3,0.15),Color("ffd462"))
		var gleam := halo(socket,Color("ffc65d9c"),3.4)
		gleam.reparent(token,false)
		gleam.position = Vector3.ZERO
		token.hide()
		_tokens.append(token)
	if game.hunt:
		return
	await _pace()
	ferry = Node3D.new()
	add_child(ferry)
	# The flower and notch face away from the three seats across the blade.
	var deck := MeshInstance3D.new()
	deck.mesh = WaterLily.pad()
	deck.rotation.y = PI*0.5
	deck.scale = Vector3(0.78,0.62,1.37)
	ferry.add_child(deck)
	ferry.hide()

func terrace(x: float,z: float,w: float,d: float,tint: Color,
		docks: String,arcs: Vector4i,safe: Vector3 = Vector3.INF) -> void:
	var half := Vector2(w,d)*0.5
	var mid := Vector2(x,z)
	await _pace()
	await _terrace(mid,half,tint,docks,arcs)
	# Upload the paving a bank at a time. This also lets the renderer cull
	# the far banks instead of drawing the whole garden as one surface.
	await _pace()
	await _finish_bank()
	await _pace()
	shores.append(Geometry2D.offset_polygon(bank_rims.back(),-0.74)[0])
	refuges.append((safe if safe.is_finite() else Vector3(x,0,z))+UP*0.04)

func link(x1: float,z1: float,x2: float,z2: float,opened := false,bend_side := 0,winding := false) -> SkyBridge:
	_reserve(Vector3(x1,0,z1),SkyBridge.WIDTH*0.55)
	_reserve(Vector3(x2,0,z2),SkyBridge.WIDTH*0.55)
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = Vector3(x1,0,z1)
	var v := Vector2(x2-x1,z2-z1)
	pivot.rotation.y = atan2(-v.x,-v.y)
	var bridge := SkyBridge.new()
	pivot.add_child(bridge)
	await bridge.build(0,0,-v.length(),0,self if v.x != 0 and v.y != 0 else null,bend_side,_pace,winding)
	if opened:
		bridge.activate()
	paths.append(bridge)
	return bridge

func spawn(at: Vector3,kind: int) -> Bug:
	var mob: Bug
	if _guard_post:
		mob = _guard_post.station(game,position+at,Bug.Role.TERRACE,kind)
	else:
		mob = game._make_bug(position+at,Bug.Role.TERRACE,kind)
		game.bugs.append(mob)
	mob.sentry = true
	mob.local_guard = true
	return mob

func target(at: Vector3,radius := 0.66) -> StaticBody3D:
	var post := StaticBody3D.new()
	add_child(post)
	post.collision_layer = 8
	post.collision_mask = 0
	post.position = at
	game._hitbox(post,radius,1.55)
	post.set_meta("garden",self)
	return post

func _gem(parent: Node3D,at: Vector3,dimensions: Vector3,col: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	if not _jewels.has(col):
		_jewels[col] = Blossom.new().jewel(col)
	piece.mesh = _jewels[col]
	piece.scale = dimensions*2
	piece.position = at
	parent.add_child(piece)
	return piece

func _fruit(at: Vector3,large: bool) -> Node3D:
	var root := MeshInstance3D.new()
	if large:
		root.mesh = Blossom.new().fruit(true)
	else:
		if not _seed_mesh:
			_seed_mesh = Blossom.new().fruit(false)
			_rosette_mesh = Blossom.new().rosette()
		var leaves := MeshInstance3D.new()
		leaves.mesh = _rosette_mesh
		leaves.position = at
		leaves.rotation.y = at.x
		add_child(leaves)
		_contact(at,1.04)
		root.mesh = _seed_mesh
		root.scale = Vector3.ONE*0.68
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(root)
	root.position = at+UP*(0.84 if large else 0.51)
	var hue := Color("76e9ff") if large else Color("ffd462")
	var aura := halo(at,Color(hue,0.43),2.95 if large else 2.15)
	aura.reparent(root,false)
	aura.position = Vector3.ZERO
	if large:
		var shade: MeshInstance3D = game._shade(1.63)
		shade.reparent(root,false)
		shade.top_level = true
		shade.global_position = to_global(at+UP*0.023)
	_bellflowers(at+Vector3(-1.65 if at.x<0 else 1.65,0,-1.33))
	return root

func core(at: Vector3) -> void:
	relic = _fruit(at,true)

func secret(at: Vector3) -> void:
	seeds.append(_fruit(at,false))

func clues(p: Vector3) -> Array:
	if relic and relic.visible and p.distance_to(relic.position)<2.6:
		return ["E","Удерживать для поглощения"]
	return hint(p)

func visit(dt: float,here: bool) -> void:
	for bridge in paths:
		bridge.advance(dt,game.player)
	var p: Vector3 = game.player.position-position
	var grounded: bool = game.player.is_on_floor()
	if here and grounded and game.route.landed==game.route.unlocked:
		for i in shores.size():
			if i!=last_shore and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),shores[i]):
				last_shore = i
				game.checkpoint = position+(ENTRY if i==0 else refuges[i])
				break
	for i in seeds.size():
		var item := seeds[i]
		if not item.visible:
			continue
		# Keep the original pickup reach independent of the lower fruit mesh.
		if here and grounded and p.distance_to(item.position+UP*0.30)<1.74:
			item.hide()
			_tokens[i].show()
			game.skills.harvest(item.global_position)
	if relic and relic.visible:
		relic.rotation.y += dt*1.34
		relic.position.y = 0.84+0.09*sin(game.time*2.4)
		if here and grounded and not game.absorbing and p.distance_to(relic.position)<2.6 and Input.is_action_pressed("garden_absorb"):
			sip_core = true
			game.sip += dt/game.SIP_TIME
			game.fx.siphon(relic.global_position,game.player.position+game.OFFSET,game.sip)
			if game.sip>=1:
				relic.hide()
				game.skills.unlock()
				sip_core = false
				game.sip = 0.0
		elif sip_core:
			sip_core = false
			game.sip = 0.0
	if here:
		tick(dt,p)

func carry(dt: float) -> void:
	if complete:
		flight = minf(1.0,flight+dt/7.2)
	var t := smoothstep(0.0,1.0,flight)
	ferry.position = Vector3(sin(TAU*t)*3.1,sin(PI*t)*2.65,lerpf(4.4,-77.7,t))
	var boarded := smoothstep(0.0,0.045,minf(t,1.0-t))
	ferry.visible = boarded>0.001
	ferry.scale = Vector3.ONE*boarded if ferry.visible else Vector3.ONE
	for i in 3:
		var at: Vector3 = SEATS[i].lerp(SEATS[i]-Vector3(0,0,82.1),t)
		var seat := ferry.position+Vector3(i-1,0,0)
		at = at.lerp(seat,boarded)
		at.y = ferry.position.y+0.39*sin(PI*boarded)
		game.family_hop(i,position+at,position+at,0.0,dt)
		game.family_shades[i].visible = not ferry.visible or boarded>=1.0
