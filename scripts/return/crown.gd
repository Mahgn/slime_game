extends "res://scripts/return/echo_garden.gd"
## Two wings of a broken observatory. Either can conduct the first current.
const Lift = preload("res://scripts/return/lily_lift.gd")
var lift: Lift
const ROSE := Vector3(-54.7,Lift.LOW.y,-40.2)
var rose: MeshInstance3D
var _blush: Node3D
var _buds: Array[MeshInstance3D] = []
var _bloom_time := -1.0
const Bud = preload("res://scripts/return/nursery_bud.gd")
const Twins = preload("res://scripts/return/twin_spires.gd")
const GOLD := Color("ffcb69")
const LILAC := Color("d4b8ff")
const JADE := Color("8cfff3")
const WEST := Vector3(-26,0,-52)
const EAST := Vector3(26,0,-52)
const HUB := Vector3(0,0,-52)
const STORM_PLATE := Vector3(-24,0,-28)
# The bloom acquires the slime at 6.6 m. Both roots must be between
# it and a player coming straight off the bridge at z = -26.
const TRAP_PAIR := [Vector3(21.98,0,-26.58),Vector3(23.90,0,-28.50)]
const CUPS := [WEST+Vector3(-2,0,2), WEST+Vector3(2,0,-2), EAST+Vector3(6,0,0), HUB]
const PAIRS := [
	[EAST+Vector3(-2,0,2.4),EAST+Vector3(1,0,2.4)],
	[EAST+Vector3(1,0,-2.4),EAST+Vector3(-2,0,-2.4)],
	[WEST+Vector3(-4,0,0),WEST+Vector3(-6.35,0,0)],
	[HUB+Vector3(0,0,-2),HUB+Vector3(0,0,-4.55)]
]
var patrol: Array[Bug] = []
var ridge: Array[SkyBridge] = []
var loop: Array[SkyBridge] = []
var hidden: Array[SkyBridge] = []
var spine: SkyBridge
var exit: SkyBridge
var rows: Array[Bud] = []
var charged := [false,false,false,false]
var circuit := [false,false]
var spires: Twins
var circles: Array[Node3D] = []
var _seals: Array[ShaderMaterial] = []
var trap_buds: Array[Bud] = []
var plate_timer := 0.0
var plate_spent := false
var _plate_wheel: Node3D
var _plate_seal: ShaderMaterial
var focus := -1
var _warning_voice: AudioStreamPlayer
var timer := 0.0
const Bolt = preload("res://scripts/return/lightning.gd")
var bolt: Bolt

func _landing(p: Vector3,face: int) -> void:
	for end: int in [-1,1]:
		var radius := cut.randf_range(0.35,0.54)
		var root := p+Vector3(-face*0.15,0,end*(1.15+radius))
		_outcrop(root+Vector3(0.08*face,-0.05,0),radius*1.14,0.86,Color("344560"))
		_outcrop(root,radius,0.17,Color("547963"),true)
		garden.patch(root+UP*0.086,radius*1.7,end==face)
		garden.vine(root+Vector3(face*radius*0.76,0.04,0.06),cut.randf_range(0.77,1.92))


func design() -> void:
	spires = Twins.new()
	add_child(spires)
	await terrace(0,0,16,16,Color("858ebb"), "NS", Vector4i(1,3,5,0))
	await terrace(0,-26,18,16,Color("949cb6"), "NESW", Vector4i(6,8,6,2))
	await link(0,-8,0,-18,true)
	await terrace(0,-52,18,17,Color("8399be"), "NESW", Vector4i(0,5,3,1),HUB+Vector3.BACK*5)
	await terrace(0,-76,16,16,Color("efbb82"), "NS", Vector4i(3,2,6,8),Vector3(0,0,-69.4))
	spine = await link(0,-34,0,-43.5)
	exit = await link(0,-60.5,0,-68)
	for side: int in [-1,1]:
		var x := 26*side
		var hue := Color("cda88a") if side<0 else Color("9687be")
		await terrace(x,-26,16,16,hue, ("NE" if side<0 else "NW"), Vector4i(2,3,1,6),Vector3(x-6.65*side,0,-26))
		await terrace(x,-52,17,18,hue, "SEW", Vector4i(8,3,5,0),Vector3(x,0,-44.3))
		await terrace(x*2,-52,13,14,Color("76bcb2") if side<0 else Color("dfc4a4"), ("Es" if side<0 else "W"), Vector4i(1,0,3,7))
		await link(9*side,-26,18*side,-26,true)
		ridge.append(await link(x,-34,x,-43))
		loop.append(await link(17.5*side,-52,9*side,-52))
		hidden.append(await link(34.5*side,-52,45.5*side,-52,false,1,true))
		secret(Vector3(x*2,0,-52))
		await _pace()
		if side<0:
			await _flowering_tree(Vector3(-55.1,0,-55.4))
			_meadow(Vector2(-48.9,-56.1),Vector2(-49.6,-53.8),JADE)
			_bellflowers(Vector3(-49.8,0,-54.4))
		else:
			await _tree(Vector3(55.1,0,-55.4),1.16,true)
			_tower(Vector3(50.2,0,-56.6),2.1)
			_meadow(Vector2(51.5,-48.5),Vector2(53.8,-47.8),GOLD)
		await _pace()
		_landing(Vector3(34.5*side,0,-52),side)
		_landing(Vector3(45.5*side,0,-52),-side)
		_bellflowers(Vector3(x*2+1,0,-51))
		await _pace()
		await _tree(Vector3(x+4.9*side,0,-21.5),1.2,side<0)
		await _pace()
		_tower(Vector3(x-4.4*side,0,-31.2),2.6)
		await _pace()
		await _tree(Vector3(x-5.3*side,0,-58.1),1.1,false)
		await _pace()
		await _tree(Vector3(5.1*side,0,-3.9),1.16,side<0)
		await _pace()
		await _tree(Vector3(6*side,0,-20.4),0.97,false)
		await _pace()
		await _flowering_tree(Vector3(5.25*side,0,-78.3))
		_bellflowers(Vector3(4.5*side,0,-72.6))
		var fork := Vector3(4.9*side,0,-31)
		var hub := Vector3(4.9*side,0,-57)
		var hue_lamp := GOLD if side<0 else LILAC
		await _pace()
		_spire(fork,2.7,hue_lamp)
		await _pace()
		_spire(hub,3.8,hue_lamp)
		await _pace()
		var outlets: Array[Vector3] = []
		for i in 2:
			# Connect only mandatory sources, leaving both secret paths unmarked.
			if side<0:
				outlets.append(CUPS[i]+Vector3.RIGHT*1.41)
			else:
				outlets.append(PAIRS[i][i]+Vector3.LEFT*0.54)
		spires.carve(side,fork,hub,outlets)
		await _pace()
	spires.finish()
	# The two towers mirror each other. Let the insects gather independently.
	_lamp(Vector3(-3.49,0,-6.72))
	_lamp(Vector3(-24.4,0,-44.16))
	_lamp(Vector3(-50.35,0,-53.48))
	_lamp(Vector3(30.87,0,-23.25))
	_lamp(Vector3(29.08,0,-46.72))
	_lamp(Vector3(53.78,0,-49.49))
	# Follow the observatory's opposite palettes without mirroring its gardens.
	await _pace()
	_cascade(49.7,-52,1.56,0)
	await _pace()
	_cascade(-30.8,-52,1.22,1)
	await _pace()
	_cascade(3.92,0,1.33,1)
	await _pace()
	_cascade(-3.76,-52,1.58,2)
	await _pace()
	_cascade(24.2,-26,1.18,3)
	await _pace()
	_meadow(Vector2(4.2,6.1),Vector2(3.4,1.8),LILAC)
	_meadow(Vector2(-4.8,-2.8),Vector2(-2.2,-3.9),GOLD)
	_meadow(Vector2(-5.3,4.6),Vector2(-2.8,2.4),JADE)
	_meadow(Vector2(-5.3,-21.5),Vector2(-2.4,-23.9),GOLD)
	await _pace()
	_meadow(Vector2(4.8,-29.4),Vector2(2.5,-28.3),LILAC)
	_meadow(Vector2(-30.8,-23.9),Vector2(-28.5,-27.1),GOLD)
	_meadow(Vector2(-22.3,-30.3),Vector2(-21.7,-28.5) if game.hunt else Vector2(-23.1,-28.4),JADE)
	_meadow(Vector2(23.3,-20.4),Vector2(25.2,-23.4),LILAC)
	await _pace()
	_meadow(Vector2(32.4,-29.1),Vector2(28.8,-28.2),LILAC)
	_meadow(Vector2(-4.7,-45.9),Vector2(-2.3,-49.9),JADE)
	_meadow(Vector2(6.6,-55.1),Vector2(3.5,-53.8),LILAC)
	_meadow(Vector2(5.5,-46.8),Vector2(3.1,-49.4),LILAC)
	await _pace()
	_meadow(Vector2(-31.6,-57.7),Vector2(-28.2,-55.2),GOLD)
	_meadow(Vector2(-20.2,-46.8),Vector2(-23.8,-48.3),JADE)
	_meadow(Vector2(31.7,-57.6),Vector2(29.4,-54.4),LILAC)
	_meadow(Vector2(21.3,-46.2),Vector2(22.7,-48.6),JADE)
	await _pace()
	_meadow(Vector2(-55.8,-53.7),Vector2(-54.5,-49.1),GOLD)
	_meadow(Vector2(55.8,-53.4),Vector2(52.4,-54.5),LILAC)
	_meadow(Vector2(-5.7,-76.3),Vector2(-3.3,-72.4),GOLD)
	_meadow(Vector2(5.3,-72.2),Vector2(2.6,-74.7),JADE)
	await _pace()
	for r in PAIRS.size():
		var pair: Array = PAIRS[r]
		for point: Vector3 in pair:
			await _pace()
			var bud := Bud.new()
			bud.position = point
			add_child(bud)
			bud.build(self,target(point) if point==pair[1] and r<3 else null)
			rows.append(bud)
		Bud.inlay(self,pair[0],pair[1],LILAC)
	for point: Vector3 in CUPS:
		await _pace()
		_socket(point)
	Bud.inlay(self,CUPS[0],CUPS[1],GOLD,1.42)
	# The patrols have their own one-shot devices, outside the tower circuits.
	if game.hunt:
		await _pace()
		_socket(STORM_PLATE,true)
		for point: Vector3 in TRAP_PAIR:
			await _pace()
			var bud := Bud.new()
			bud.position = point
			add_child(bud)
			bud.build(self,null)
			trap_buds.append(bud)
		Bud.inlay(self,TRAP_PAIR[0],TRAP_PAIR[1],LILAC)
	bolt = Bolt.new()
	add_child(bolt)
	await _underbank()

# The upper garden remains the checkpoint, including after a missed landing.
func _underbank() -> void:
	await _pace()
	const CENTER := Vector2(-54,-41)
	const HALF := Vector2(4.65,4.85)
	const Y := Lift.LOW.y
	var rim := Shore.bank(CENTER,HALF,"ne",Vector4i(0,4,6,1),"",global_position)
	_solid(rim,Y)
	var bed := _prepare_bed(rim,CENTER,Y,true)
	await _paving(rim,CENTER,HALF,Color("60b6a4"),Y)
	bed.call()
	for i in rim.size():
		await _pace()
		_cliff(rim[i-1],rim[i],CENTER,PackedVector2Array(),Y)
	# No trail leading away from the reward in the upper garden.
	await _pace()
	_bellflowers(Vector3(-53.8,0,-45.6))
	_bellflowers(Vector3(-51.5,Y,-38.7))
	await _pace()
	await _tree(Vector3(-56.8,Y,-43.1),0.94,false)
	_lamp(Vector3(-56.6,Y,-39.2))
	await _pace()
	for point: Vector2 in [Vector2(-56.8,-41.8),Vector2(-55.3,-37.9),
			Vector2(-51.8,-43.1),Vector2(-51.2,-39.2),Vector2(-57.1,-40.6)]:
		var pos := _at(point,Y)
		_cushion(pos,0.49,0.096,_pick(MOSS))
		_tuft(pos+UP*0.06,1.28,true)
	await _pace()
	lift = Lift.new()
	add_child(lift)
	lift.build(self)
	await _pace()
	_rose_garden()


func _plant(mesh: Mesh, at: Vector3, size: float) -> MeshInstance3D:
	var plant := MeshInstance3D.new()
	plant.mesh = mesh
	plant.position = at
	plant.scale = Vector3.ONE*size
	plant.rotation.y = at.x
	plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plant)
	return plant


func _rose_garden() -> void:
	var petals := Blossom.new().water_rose()
	_plant(_rosette_mesh,ROSE,1.19)
	_contact(ROSE,1.22)
	rose = _plant(petals,ROSE+UP*0.36,1.0)
	_blush = halo(rose.position+UP*0.2,Color("ff836d88"),2.72)
	# A lone, ordinary-sized bloom among the bells at the very lip.
	var lip := Vector3(-54.33,0,-45.86)
	_plant(_rosette_mesh,lip,0.4)
	_plant(petals,lip+UP*0.14,0.31)
	for offset: Vector3 in [Vector3(-1.04,0,0.46),Vector3(0.46,0,0.97),
			Vector3(1.33,0,0.56),Vector3(-1.22,0,-0.92),Vector3(1.97,0,-0.57)]:
		var at := ROSE+offset
		_plant(_rosette_mesh,at,0.56)
		_buds.append(_plant(petals,at+UP*0.16,0.12))


func _bloom(dt: float,p: Vector3) -> void:
	if _bloom_time<0:
		if p.distance_squared_to(ROSE)>1.65 or not game.player.is_on_floor():
			return
		_bloom_time = 0.0
		game._sound("absorb",-8)
		game.fx.burst(rose.global_position,Color("ffada3"),0.54)
	_bloom_time += dt
	if rose.get_parent()==self:
		var t := smoothstep(0.0,0.66,_bloom_time)
		var target := to_local(game.slime.flower_point())
		rose.position = (ROSE+UP*0.36).lerp(target,t)+Vector3(-0.5,1.5,0.1)*sin(PI*t)
		rose.scale = Vector3.ONE*lerpf(1.0,game.slime.ROSE_SIZE,t)
		rose.rotation.y = ROSE.x+TAU*t
		_blush.scale = Vector3.ONE*maxf(0.01,1.0-t)
		if t>=1.0:
			_blush.hide()
			game.slime.wear_flower(rose)
	for i in _buds.size():
		var u := smoothstep(0.12,0.84,_bloom_time-0.13*i)
		_buds[i].scale = Vector3.ONE*lerpf(0.12,0.44+0.08*cos(i*4.2),u)
		_buds[i].rotation.y = _buds[i].position.x+u*1.14

func muster() -> void:
	for side: int in [-1,1]:
		var x := 26*side
		await _pace()
		patrol.append(spawn(Vector3(x,0,-26),1 if side<0 else 2))
		await _pace()
		patrol.append(spawn(Vector3(x,0,-30.6),2 if side<0 else 1))


func _spire(base: Vector3,height: float,hue: Color) -> void:
	_tower(base,height,true)
	var crown := base+UP*(height+0.38)
	# One continuous cup. Five folds lift its gilded rim around the sleeping gem.
	const SHAPE := [
		# Radius, height from the seat, rise at each petal tip, colour.
		[0.48,-0.16,0.0,Color("895036")], [0.55,-0.105,0.0,Color("d49055")],
		[0.565,-0.06,0.0,Color("ffdf88")], [0.535,-0.03,0.0,Color("81442e")],
		[0.512,0.015,0.03,Color("205565")], [0.47,0.046,0.17,Color("42958a")],
		[0.454,0.061,0.26,Color("d5904c")], [0.438,0.082,0.30,Color("ffe397")],
		[0.411,0.075,0.27,Color("e49d48")], [0.382,0.046,0.16,Color("825131")],
		[0.30,0.014,0.0,Color("294359")]]
	# As on the moss caps, ignore shadows cast onto the paving below.
	var ring := PackedVector3Array()
	var normals := PackedVector3Array()
	for row in SHAPE.size():
		var last := ring
		var previous := normals
		ring = PackedVector3Array()
		normals = PackedVector3Array()
		var below: Array = SHAPE[maxi(0,row-1)]
		var above: Array = SHAPE[mini(row+1,SHAPE.size()-1)]
		for i in 50:
			var a := TAU*i/50
			var ray := Vector3(cos(a),0,sin(a))
			var fold := pow(0.5+0.5*cos(a*5),2)
			var r: float = SHAPE[row][0]
			var y: float = SHAPE[row][1]+fold*SHAPE[row][2]
			ring.append(crown+ray*r+UP*y)
			var dy: float = above[1]-below[1]+fold*(above[2]-below[2])
			normals.append((ray*dy+UP*(below[0]-above[0])).normalized())
		if row>0:
			_smooth_band(last,ring,previous,normals,Color(SHAPE[row-1][3],0),Color(SHAPE[row][3],0))
	for i in ring.size():
		_tri(crown,ring[i-1],ring[i],Color("29435900"))
	spires.lantern(self,crown,hue)


func _socket(point: Vector3,combat := false) -> void:
	# Flush slate, chipped into the surrounding flags. Leave the lightning
	# ripple above the luminous seams and the walking surface unchanged.
	var center := point+UP*0.022
	var sides := 32
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN,TAU*i/sides)
		var b := Vector3.RIGHT.rotated(Vector3.DOWN,TAU*(i+1)/sides)
		_tri(center,center+a*1.47,center+b*1.47,Color("515a77"))
		if i%2==0:
			_contact(point+a*1.4,0.49)
		var left := a.lerp(b,0.05 if i%2==0 else 0.0)
		var right := b.lerp(a,0.05 if i%2==1 else 0.0)
		var foot := center+UP*0.013
		var outer := 1.41+0.048*sin(3.76*floori(i/2.0)+point.x)
		var tint := Color("a6a6ab").lerp(Color("879faf"),0.5+0.48*sin(floori(i/2.0)*2.4))
		_quad(foot+left*1.08,foot+left*outer,foot+right*outer,foot+right*1.08,tint)
		_quad(foot+left*outer,point+left*(outer+0.14),point+right*(outer+0.14),foot+right*outer,tint.darkened(0.13))
	var seal := ShaderMaterial.new()
	seal.shader = preload("res://shaders/return/carved_shell.gdshader")
	var live := combat or _live(circles.size())
	seal.set_shader_parameter("live",live)
	var glow_plane := PlaneMesh.new()
	glow_plane.size = Vector2.ONE*3.8
	glow_plane.material = seal
	var face := MeshInstance3D.new()
	face.mesh = glow_plane
	face.position = point+UP*0.047
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	var wheel := Node3D.new()
	add_child(wheel)
	wheel.position = point+UP*0.085
	wheel.visible = live
	if combat:
		_plate_wheel = wheel
		_plate_seal = seal
	else:
		circles.append(wheel)
		_seals.append(seal)
	for i in 4:
		var angle := TAU*i/4
		var axis := Vector3.RIGHT.rotated(UP,angle)
		var star := _gem(wheel,axis*0.96,Vector3(0.062,0.034,0.103),Color("fff6af"))
		star.rotation.y = angle
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _strike(index: int) -> void:
	# A catch already has the shell contact. Keep the thunder crack for a miss.
	var caught: bool = game.skills.block(Vector3.BACK, -5)
	if not caught:
		game._sound("thunder",-2)
	bolt.strike(caught)
	if caught:
		charged[index] = true
		if index==2: hidden[1].activate()
		_answer(index%3)
	elif game.invulnerable<=0:
		game.take_hit(Vector3.BACK)

func _live(index: int) -> bool:
	return not charged[index] and (index!=3 or (circuit[0] and circuit[1]))

func _pose_socket(wheel: Node3D,seal: ShaderMaterial,dt: float,live: bool,caught: bool,progress: float) -> void:
	wheel.rotation.y += dt*(4.8 if progress>0 else 0.66)
	wheel.scale = Vector3.ONE*maxf(0.03,1.0-progress)
	wheel.visible = live
	seal.set_shader_parameter("live",live)
	seal.set_shader_parameter("caught",caught)
	seal.set_shader_parameter("warning",progress)
	seal.set_shader_parameter("phase",game.time)

func _patrol_alive(first: int) -> bool:
	return patrol[first].life>0 or patrol[first+1].life>0

func _interrupt(bug: Bug,origin: Vector3,hue: Color,amount: int,seconds: float) -> void:
	if bug.life<=0:
		return
	game._damage(bug,amount,false,origin,false)
	if bug.life>0:
		game.skills.disrupt(bug,seconds)
	game.fx.burst(bug.body.position+game.OFFSET,hue,1.04)

func _storm(dt: float,p: Vector3) -> void:
	var alive := _patrol_alive(0)
	if not alive and plate_timer>0:
		game._cancel_sound(_warning_voice)
		_warning_voice = null
		bolt.clear()
		plate_timer = 0.0
	# Unlike the sockets beyond this patrol, the stone holds its charge if
	# the player steps away. The shell can conduct it to the whole patrol.
	var inside := p.slide(UP).distance_squared_to(STORM_PLATE)<1.38*1.38
	if alive and not plate_spent and (plate_timer>0 or (inside and game.player.is_on_floor())):
		if plate_timer==0:
			_warning_voice = game._sound("storm_warn",-2)
			if not game.skills.guard:
				game.skills.fx.shell_echo(position+STORM_PLATE)
		plate_timer += dt
		bolt.charge(STORM_PLATE,STORM_PLATE-UP*0.56,plate_timer)
		if plate_timer>=1.0:
			plate_timer = 0.0
			plate_spent = true
			_warning_voice = null
			var caught: bool = inside and game.skills.block(Vector3.BACK,-5)
			bolt.strike(caught)
			if not caught:
				game._sound("thunder",-2)
			var origin := position+STORM_PLATE
			for i in 2:
				var bug := patrol[i]
				var delta := (bug.body.position-origin).slide(UP)
				if bug.life<=0 or (not caught and delta.length_squared()>3.5*3.5):
					continue
				if caught and delta.length_squared()>0.25:
					game.skills.fx.rebound(origin,delta.normalized(),delta.length())
				_interrupt(bug,origin,GOLD,2 if caught else 1,2.0 if caught else 1.6)
			if inside and not caught and game.invulnerable<=0:
				game.take_hit(Vector3.BACK)
	_pose_socket(_plate_wheel,_plate_seal,dt,alive and not plate_spent,plate_spent,plate_timer)

func thorn_lane(at: Vector3,dir: Vector3,span: float,warning: bool) -> void:
	if not game.hunt or trap_buds[0].rooted or not _patrol_alive(2):
		return
	# Never accumulate partial hits from separate lines, even in a fork.
	for bud in trap_buds:
		if not game.skills.reaches(position+at,dir,bud.global_position,span):
			return
	for bud in trap_buds:
		bud.pulse()
		if not warning:
			bud.rooted = true
			game.fx.burst(bud.global_position+UP*0.66,JADE,0.84)
	if not warning:
		game._sound("combo",-3)
		for i in range(2,4):
			_interrupt(patrol[i],trap_buds[i-2].global_position,JADE,1,1.8)

func retry() -> void:
	game._cancel_sound(_warning_voice)
	_warning_voice = null
	focus = -1
	timer = 0
	bolt.clear()
	plate_timer = 0.0
	# Falling cancels a warning, but only a defeat restores surviving enemies.
	if game.hunt and game.health<=0:
		if _patrol_alive(0):
			plate_spent = false
		if _patrol_alive(2):
			for bud in trap_buds:
				bud.rooted = false
				bud._growth = 0.0
				bud._flash = 0.0
				bud.pose(game.time,1.0)

func tick(dt: float,p: Vector3) -> void:
	if _bloom_time<1.38:
		_bloom(dt,p)
	for i in 2:
		if not _patrol_alive(2*i):
			ridge[i].activate()
	spires.advance(dt,game.time,p,circuit)
	for i in PAIRS.size():
		Bud.resonate(game,dt,rows.slice(2*i,2*i+2),i!=3 or charged[3])
	bolt.advance(dt)
	if game.hunt:
		_storm(dt,p)
		Bud.resonate(game,dt,trap_buds,_patrol_alive(2))
	var near := -1
	for i in CUPS.size():
		if _live(i) and p.distance_to(CUPS[i])<1.38 and game.player.is_on_floor():
			near = i
	if near!=focus:
		bolt.cancel_warning()
		game._cancel_sound(_warning_voice)
		_warning_voice = null
		focus = near
		timer = 0
		if near>=0:
			_warning_voice = game._sound("storm_warn",-2)
			if not game.skills.guard:
				game.skills.fx.shell_echo(position+CUPS[near])
	if focus>=0:
		timer += dt
		bolt.charge(CUPS[focus],p,timer)
		if timer>=1.0:
			var index := focus
			timer = 0
			focus = -1
			_strike(index)
	for i in CUPS.size():
		var progress := timer if focus==i else 0.0
		_pose_socket(circles[i],_seals[i],dt,_live(i),charged[i],progress)

func _answer(note: int) -> void:
	# Each tower owns one note of the crossing motif. Finishing the pair
	# replaces the individual response, even when the east wing was first.
	var side := _connect_wings()
	if side < 0:
		game.music.bloom(note)
	elif circuit[0] and circuit[1]:
		game.music.opening()
	else:
		game.music.spire(side)

func _connect_wings() -> int:
	var side := -1
	var power := [charged[0] and charged[1],rows[0].rooted and rows[2].rooted]
	spires.set_sources(charged[0],charged[1],rows[0].rooted,rows[2].rooted)
	for i in 2:
		if power[i] and not circuit[i]:
			side = i
			circuit[i] = true
			loop[i].activate()
			spine.activate()
	return side

func splash(at: Vector3) -> void:
	for bud in rows:
		if bud.husk and at.is_equal_approx(bud.position):
			bud.strip()
			game.music.bloom(0)
			return

func spikes(at: Vector3,dir: Vector3) -> void:
	thorn_lane(at,dir,5.0,false)
	for i in PAIRS.size():
		if i==3 and not charged[3]:
			continue
		var first := rows[2*i]
		var second := rows[2*i+1]
		if first.rooted or second.husk:
			continue
		if game.skills.reaches(position+at,dir,first.global_position) and game.skills.reaches(position+at,dir,second.global_position):
			for bud in [first,second]:
				bud.pulse()
				bud.rooted = true
				game.fx.burst(bud.global_position+UP*0.66,JADE,0.84)
			if i==2:
				hidden[0].activate()
			if i==3:
				complete = true
				exit.activate()
			_answer(1)
