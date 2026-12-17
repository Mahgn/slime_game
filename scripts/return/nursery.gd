extends "res://scripts/return/echo_garden.gd"
## Follow the exposed geodes from the cliffs to the nursery. Unlike knots in
## the ground, amber husks have to be stripped before a stone can put out roots.
const SeedBud = preload("res://scripts/return/nursery_bud.gd")
const Leaf = preload("res://scripts/return/lily.gd")
const Geodes = preload("res://scripts/return/geodes.gd")
const WEST_BUD := Vector3(-37.5,0,-25)
const POOL_BUD := Vector3(27,0,-38)
const FIRST := Vector3(-26,0,-5.8)
const AMBER := Vector3(27,0,-31)
const HEART := Vector3(0,0,-51)
const CRADLE := Vector3(0,0,-1.62)
const BLUE := Color("87eaff")
const VIOLET := Color("e4b9ff")

var _geodes: Dictionary[int, Geodes] = {}
var sprout: Bug
var court: Array[Bug] = []
var ridge: Array[Bug] = []
var _west_target: StaticBody3D
var west_leaf: Leaf
var pool_leaf: Leaf
var _to_sprout: SkyBridge
var _to_twins: SkyBridge
var _to_court: SkyBridge
var _to_pool: SkyBridge
var _to_glade: SkyBridge
var _to_ridge: SkyBridge
var _exit: SkyBridge
var _buds: Array[SeedBud] = []
var _first: SeedBud
var _pair: Array[SeedBud] = []
var _amber: SeedBud
var _hidden: Array[SeedBud] = []
var _cross: Array[SeedBud] = []
var _heart: SeedBud


func design() -> void:
	# The blue channel holds the light spilled by the mineral beds.
	contact_map.convert(Image.FORMAT_RGB8)
	await terrace(0,0,16,16,Color("8fbabe"), "SW", Vector4i(6,3,1,7),Vector3(0,0,5.75))
	await terrace(-26,0,18,16,Color("838ac9"), "NE", Vector4i(9,2,6,9),Vector3(-18.5,0,0))
	await terrace(-26,-25,16,16,Color("72949e"), "ESw", Vector4i(6,3,5,8),Vector3(-26,0,-18.7))
	await terrace(-47,-25,12,11,Color("a690d6"), "e", Vector4i(6,0,3,1))
	await terrace(0,-25,18,17,Color("d5a589"), "EW", Vector4i(9,8,2,6),Vector3(-7.65,0,-25))
	await terrace(27,-25,16,18,Color("80caba"), "nW", Vector4i(9,6,3,7),Vector3(20.3,0,-25))
	await terrace(27,-51,18,18,Color("92a6ce"), "EsW", Vector4i(0,3,6,9),Vector3(27,0,-43.1))
	await terrace(51,-51,13,13,Color("cf9384"), "W", Vector4i(6,4,0,8))
	await terrace(0,-51,16,18,Color("ad8fb4"), "NE", Vector4i(8,5,6,1),Vector3(6.7,0,-51))
	await terrace(0,-76,16,16,Color("d7b87d"), "NS", Vector4i(6,3,1,8),Vector3(0,0,-69.4))
	await _scenery()
	for bank in _geodes:
		await _pace()
		_geodes[bank].finish(self, masonry, bank)
	_geodes.clear()
	_to_sprout = await link(-8,0,-17,0)
	# The approach curves west so the slime can line up both buds from the left.
	_to_twins = await link(-26,-8,-26,-17,false,-1)
	_to_court = await link(-18,-25,-9,-25)
	_to_pool = await link(9,-25,19,-25)
	_to_glade = await link(36,-51,44.5,-51)
	_to_ridge = await link(18,-51,8,-51)
	_exit = await link(0,-60,0,-68)
	await _pace()
	core(CRADLE)
	_first = _plant(FIRST)
	_pair = [_plant(Vector3(-26,0,-25)),_plant(Vector3(-23.1,0,-25))]
	_vein(_pair[0],_pair[1])
	# The blue flowers hint at a second route, well off the main descent.
	await _pace()
	west_leaf = Leaf.new()
	add_child(west_leaf)
	west_leaf.position = WEST_BUD
	west_leaf.build(1)
	west_leaf.bud.collision_layer = 0
	_west_target = target(WEST_BUD)
	secret(Vector3(-48.7,0,-25))
	await _pace()
	_amber = _plant(AMBER,true)
	# The bud on the underside of this shelf only breaks the surface when
	# the amber seed is rooted. There is no acid shortcut through the chasm.
	pool_leaf = Leaf.new()
	add_child(pool_leaf)
	pool_leaf.position = POOL_BUD
	pool_leaf.build(2)
	pool_leaf.hide()
	pool_leaf.bud.collision_layer = 0
	await _pace()
	_hidden = [_plant(Vector3(31.8,0,-49.65)),_plant(Vector3(34,0,-51.85),true)]
	_vein(_hidden[0],_hidden[1])
	secret(Vector3(53.3,0,-51))
	# Two intersecting seams. Each grows independently, in either order.
	await _pace()
	_heart = _plant(HEART,true)
	for axis in [Vector3(1,0,1),Vector3(-1,0,1)]:
		await _pace()
		for side in [-1.0,1.0]:
			var point: Vector3 = HEART+axis*side*1.35
			_cross.append(_plant(point))
		_vein(_cross[-2],_cross[-1],true)


func muster() -> void:
	await _pace()
	sprout = spawn(Vector3(-26,0,0),1)
	await _pace()
	court.append(spawn(Vector3(-0.9,0,-25),1))
	await _pace()
	court.append(spawn(Vector3(3.2,0,-28.1),0))
	await _pace()
	ridge.append(spawn(Vector3(27,0,-50),1))
	await _pace()
	ridge.append(spawn(Vector3(27,0,-52.5),1))


func _plant(point: Vector3, sealed := false) -> SeedBud:
	var bud := SeedBud.new()
	add_child(bud)
	bud.position = point
	bud.build(self,target(point) if sealed else null)
	_buds.append(bud)
	return bud


func _vein(a: SeedBud, b: SeedBud, crossing := false) -> void:
	# One continuous strip per cast, even where a third bud hides the middle.
	# Keep the growth clock and the light on the same pair of endpoints.
	var edge := UP.cross(a.position.direction_to(b.position))
	var count := 18 if crossing else 9
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in count+1:
		var t := float(i)/count
		var p := a.position.lerp(b.position,t)+UP*0.035
		if i>0:
			p += edge*rng.randf_range(-0.072,0.072)
		for side in [-1,1]:
			ribbon.set_uv(Vector2(t,side))
			ribbon.add_vertex(p+edge*0.38*side)
	a.vein = ShaderMaterial.new()
	a.vein.shader = preload("res://shaders/return/nursery_vein.gdshader")
	a.vein.set_shader_parameter("crossing",crossing)
	var seam := MeshInstance3D.new()
	seam.mesh = ribbon.commit()
	seam.material_override = a.vein
	seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seam)


func tick(dt: float, p: Vector3) -> void:
	if game.skills.core:
		_to_sprout.activate()
	if court[0].life==0 and court[1].life==0:
		_to_pool.activate()
	if ridge[0].life==0 and ridge[1].life==0:
		_to_ridge.activate()
	SeedBud.resonate(game,dt,[_first])
	SeedBud.resonate(game,dt,_pair)
	SeedBud.resonate(game,dt,[_amber])
	SeedBud.resonate(game,dt,_hidden)
	SeedBud.resonate(game,dt,_cross,true,_heart)


func splash(at: Vector3) -> void:
	if at.is_equal_approx(WEST_BUD) and _west_target.collision_layer!=0:
		_west_target.collision_layer = 0
		west_leaf.bloom()
		game.music.bloom(1)
		return
	for bud in _buds:
		if bud.husk and at.is_equal_approx(bud.position):
			bud.strip()
			game.fx.burst(bud.global_position+UP*0.53,VIOLET,0.72)
			game.music.bloom(0)
			return


func _grow(bud: SeedBud) -> void:
	bud.rooted = true
	bud.pulse()
	game.fx.burst(bud.global_position+UP*0.58,BLUE,0.75)


func spikes(at: Vector3, dir: Vector3) -> void:
	var touched: Array[SeedBud] = []
	for bud in _buds:
		if bud.rooted:
			continue
		if game.skills.reaches(position+at,dir,bud.global_position):
			bud.pulse()
			if not bud.husk:
				touched.append(bud)
	if _first in touched:
		_grow(_first)
		_to_twins.activate()
		game.music.bloom(0)
	elif _pair[0] in touched and _pair[1] in touched:
		for bud in _pair:
			_grow(bud)
		_to_court.activate()
		game.music.bloom(1)
	elif _amber in touched:
		_grow(_amber)
		pool_leaf.show()
		pool_leaf.bloom()
		game.music.bloom(2)
	elif _hidden[0] in touched and _hidden[1] in touched:
		for bud in _hidden:
			_grow(bud)
		_to_glade.activate()
		game.music.bloom(1)
	elif _heart in touched:
		for i in [0,2]:
			if _cross[i] in touched and _cross[i+1] in touched:
				_grow(_cross[i])
				_grow(_cross[i+1])
				game.music.bloom(i)
		if _cross[0].rooted and _cross[2].rooted:
			_grow(_heart)
			_exit.activate()
			complete = true


func _scenery() -> void:
	# Dissolving traces of the solar gardens, with the first stone buds.
	await _pace()
	await _tree(Vector3(5.2,0,-6.8),1.08,false)
	await _pace()
	await _tree(Vector3(6.9,0,-4.8),0.73)
	await _pace()
	_quartz(Vector3(-5.3,0,-6.8),2.9)
	await _pace()
	_quartz(Vector3(-6.9,0,-4.5),1.15)
	_lamp(Vector3(-6.8,0,2.3))
	_lamp(Vector3(4.6,0,6.6))
	_tuft(Vector3(-5.72,0,0.24),0.77,true)
	_tuft(Vector3(-5.43,0,0.77),0.60,false)
	_tuft(Vector3(-5.20,0,1.27),1.02,true)
	_tuft(Vector3(-6.12,0,1.90),0.63,false)

	# The garden of the first sprout.
	await _pace()
	_quartz(Vector3(-33.3,0,-4.5),3.7)
	await _pace()
	_quartz(Vector3(-31.8,0,-6.2),1.94)
	await _pace()
	_tower(Vector3(-20.1,0,-6.5),2.22)
	await _pace()
	_tower(Vector3(-18.75,0,-5.7),0.73)
	await _pace()
	await _tree(Vector3(-32.8,0,4.9),0.76,false)
	_lamp(Vector3(-28,0,-7.2))

	await _pace()
	await _tree(Vector3(-20.6,0,-31),1.15,false)
	await _pace()
	_quartz(Vector3(-30.8,0,-31.6),2.53)
	await _pace()
	_quartz(Vector3(-32.5,0,-30.6),1.23)
	_bellflowers(Vector3(-33.3,0,-26.73))
	_bellflowers(Vector3(-33.1,0,-23.25))
	await _pace()
	await _flowering_tree(Vector3(-50.7,0,-29))
	await _pace()
	_quartz(Vector3(-46.5,0,-29.95),2.43)
	await _pace()
	_quartz(Vector3(-42.45,0,-28.87),1.56)
	_bellflowers(Vector3(-48.3,0,-22.12))

	# Two remnants of an old aqueduct overlooking the first mixed encounter.
	await _pace()
	_tower(Vector3(-6.52,0,-31.1),1.7)
	await _pace()
	_tower(Vector3(6.28,0,-31.8),3.56)
	await _pace()
	_tower(Vector3(7.46,0,-30.3),1.1)
	await _pace()
	_quartz(Vector3(-7.74,0,-29.58),2.34,true)
	await _pace()
	await _tree(Vector3(6.21,0,-18.68),0.64)
	_lamp(Vector3(8,0,-22.8))
	_lamp(Vector3(-8,0,-27.1))

	# Keep the pool's takeoff clear and shift the far light inland.
	await _pace()
	await _tree(Vector3(33.64,0,-19.64),0.83,false)
	await _pace()
	await _tree(Vector3(33,0,-31.1),1.06,false)
	await _pace()
	_quartz(Vector3(21.3,0,-31.3),2.74)
	await _pace()
	_quartz(Vector3(20.24,0,-29.8),1.41)
	_lamp(Vector3(25.15,0,-33.44))
	_lamp(Vector3(23.62,0,-43.1))
	await _pace()
	_quartz(Vector3(20.6,0,-57.7),2.56)
	await _pace()
	_quartz(Vector3(22.8,0,-58.72),4.4)
	await _pace()
	_quartz(Vector3(24.4,0,-59.03),1.61)
	await _pace()
	await _tree(Vector3(33.82,0,-57),0.89,false)
	_bellflowers(Vector3(35.3,0,-53.31))
	_bellflowers(Vector3(35.42,0,-49.37))
	await _pace()
	await _tree(Vector3(54.65,0,-55.9),1.28)
	await _pace()
	_tower(Vector3(47,0,-56.24),1.18)
	await _pace()
	_quartz(Vector3(49.18,0,-56.61),2.7)
	_bellflowers(Vector3(55.17,0,-46.69))

	# A broken geode on the central ridge, then the familiar arch in warm light.
	await _pace()
	await _tree(Vector3(-6,0,-57.7),1.08,false)
	await _pace()
	_quartz(Vector3(5.4,0,-57.1),3.5)
	await _pace()
	_quartz(Vector3(6.87,0,-55.85),1.8)
	await _pace()
	_quartz(Vector3(-6.9,0,-45.42),1.16)
	_lamp(Vector3(-1.83,0,-59.15))
	await _pace()
	await _tree(Vector3(-5.42,0,-81.42),1.12)
	await _pace()
	await _tree(Vector3(-6.7,0,-79.77),0.65,false)
	await _pace()
	_quartz(Vector3(5.15,0,-82.63),2.99)
	await _pace()
	_quartz(Vector3(6.85,0,-81.22),1.24)
	_lamp(Vector3(2.71,0,-69.52))
	_lamp(Vector3(-4.16,0,-79.64))

	# Blossom colours follow the exposed geodes. Keep the paired seams bare.
	await _pace()
	_cascade(-3.9,0,1.29,1)
	await _pace()
	_cascade(-29.8,-25,1.46,2)
	await _pace()
	_cascade(28.7,-25,1.31,3)
	await _pace()
	_meadow(Vector2(-4.8,-5.2),Vector2(-2.7,-2.8),VIOLET)
	_meadow(Vector2(5.5,-4.1),Vector2(3.1,0.6),BLUE)
	_meadow(Vector2(-4.3,5.8),Vector2(-2.7,2.4),BLUE)
	_meadow(Vector2(-31.1,-4.5),Vector2(-28.5,-1.7),VIOLET)
	await _pace()
	_meadow(Vector2(-23.3,2.5),Vector2(-20.4,4.4),BLUE)
	_meadow(Vector2(-29.5,-30.8),Vector2(-27.4,-27.6),VIOLET)
	_meadow(Vector2(-29.6,-19.4),Vector2(-31.5,-22.6),BLUE)
	_meadow(Vector2(-20.7,-29.3),Vector2(-22.8,-27.2),BLUE)
	await _pace()
	_meadow(Vector2(-50.3,-27.6),Vector2(-46.2,-27.1),VIOLET)
	_meadow(Vector2(-5.9,-30.1),Vector2(-3,-27.5),VIOLET)
	_meadow(Vector2(6.6,-22.2),Vector2(2.3,-20.3),BLUE)
	_meadow(Vector2(32.3,-29.8),Vector2(30.3,-26.2),BLUE)
	await _pace()
	_meadow(Vector2(29.9,-18.3),Vector2(27.4,-21.7),BLUE)
	_meadow(Vector2(21.9,-29.6),Vector2(23.8,-27.6),VIOLET)
	_meadow(Vector2(23.1,-56.7),Vector2(25.6,-53.6),VIOLET)
	_meadow(Vector2(21.7,-47.4),Vector2(24.8,-48.3),BLUE)
	await _pace()
	_meadow(Vector2(53.8,-55.2),Vector2(51.2,-52.7),VIOLET)
	_meadow(Vector2(-5.1,-56.9),Vector2(-4.3,-52.9),BLUE)
	_meadow(Vector2(4.6,-45.7),Vector2(1.7,-47.2),VIOLET)
	_meadow(Vector2(5.1,-80.4),Vector2(3.4,-76.8),VIOLET)
	await _pace()
	_meadow(Vector2(-5.2,-72.6),Vector2(-2.7,-73.7),BLUE)


func _quartz(p: Vector3, height: float, narrow := false) -> void:
	p = _seat(p, 1.15)
	_contact(p,1.22,false,1.35+height*0.42)
	_block(p,0.52,height*0.86)
	_reserve(p,0.47)
	var radius := 0.54 if narrow else 0.78
	_outcrop(p,radius,0.29,Color("688986"),true)
	garden.patch(p+Vector3(0.26,0.0,0.78),0.93,false)
	# Keep the layout RNG in placement order, but cull the distant banks separately.
	var root := Vector2(p.x,p.z)
	var bank := bank_rims.find_custom(func(rim): return Geometry2D.is_point_in_polygon(root,rim))
	if not _geodes.has(bank):
		_geodes[bank] = Geodes.new()
	_geodes[bank].cluster(p,height,rng,narrow)
