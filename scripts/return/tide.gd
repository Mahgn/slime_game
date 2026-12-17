extends "res://scripts/return/tide_garden.gd"
## Tide gardens. Catch the swell, take a pearl to a blossom, choose a bank,
## then switch techniques without dropping the pearl.

const TideMeshes = preload("res://scripts/return/tide_meshes.gd")
const Scallop = preload("res://scripts/return/tide_shell.gd")
const Lotus = preload("res://scripts/return/sun_prism.gd")
const Bud = preload("res://scripts/return/nursery_bud.gd")
const Lily = preload("res://scripts/return/lily.gd")
const LEAF := Vector3(13.5,0,-51)
enum Gate { INLET, REEF, BASIN, EAST, CAPE, FINISH, GROTTO, LAGOON, SHORTCUT }
const FLOWER_GATES := [Gate.REEF,Gate.EAST,Gate.LAGOON]

var shells: Array[Scallop] = []
var flowers: Array[Lotus] = []
var shoots: Array[Bud] = []
var guards: Array[Bug] = []
var leaf: Lily
var briars: StaticBody3D
var _post: StaticBody3D
var held := -1
var opened := {}
var _source_shore := -1
var _surf: AudioStreamPlayer


func design() -> void:
	await _lay_reef()
	await link(0,-8,0,-17)
	await link(-9,-25,-19,-25)
	await link(-27,-34,-27,-44)
	await link(-19,-51,-9,-51)
	await link(27,-59,27,-68)
	await link(18,-76,8,-76)
	await link(-27,-16,-27,-7)
	await link(-27,-58,-27,-69)
	# Seat both ends of the slanted deck inside the rounded banks.
	await link(-21,-73,-6.75,-58.75)

	var nacre := {}
	for p: Vector3 in [Vector3(0,0,-5), Vector3(3,0,-27), Vector3(-29,0,-51), Vector3(31,0,-76)]:
		await _pace()
		var shell := Scallop.new()
		shell.position = p
		add_child(shell)
		await shell.grow(nacre,_pace)
		await _pace()
		_shell_bed(p)
		shells.append(shell)
		_contact(p,1.94)
	for p: Vector3 in [Vector3(-6.25,0,-25), Vector3(-21.33,0,-51), Vector3(-27,0,-56.33)]:
		await _pace()
		var flower := Lotus.new()
		flower.position = p
		add_child(flower)
		flower.build("target")
		flowers.append(flower)
		_contact(p,1.33)
	await _pace()
	briars = StaticBody3D.new()
	briars.position = flowers[1].position
	briars.rotation.y = -1.01
	add_child(briars)
	game.Thaw.plant(briars,game.world.resin,true)
	await _pace()
	_bellflowers(Vector3(-28.5,0,-56.5))
	await _pace()
	_bellflowers(Vector3(-25.5,0,-56.4))
	await _pace()
	for p: Vector3 in [Vector3(-27,0,-20.3),Vector3(-27,0,-17.5),Vector3(23.1,0,-76),Vector3(20.3,0,-76)]:
		await _pace()
		var bud := Bud.new()
		bud.position = p
		add_child(bud)
		bud.build(self,null)
		shoots.append(bud)
	for i in [0,2]:
		await _pace()
		Bud.inlay(self,shoots[i].position,shoots[i+1].position,Color("d4b8ff"))

	# Acid unfolds a single leaf over the channel.
	await _pace()
	leaf = Lily.new()
	leaf.position = LEAF
	add_child(leaf)
	leaf.build(2)
	leaf.bud.collision_layer = 0
	await _pace()
	_post = target(LEAF)
	_arrow(Vector3(8.1,0.04,-51),Vector3.RIGHT)
	_arrow(Vector3(18.9,0.04,-51),Vector3.LEFT)
	await _pace()
	secret(Vector3(-27,0,1))
	await _pace()
	secret(Vector3(-27,0,-77))



func populate() -> void:
	game.gates.append(briars)
	super.populate()

func muster() -> void:
	# Spread the first crab's five immutable plates across build slices.
	for i in TideMeshes.SCUTE_COUNT:
		await _pace()
		TideMeshes.scute(i)
	await _pace()
	guards.append(spawn(Vector3(0,0,-0.83),2))
	await _pace()
	guards.append(spawn(Vector3(-26.5,0,-25),1))
	await _pace()
	guards.append(spawn(Vector3(-29.5,0,-25.1),0))
	await _pace()
	guards.append(spawn(Vector3(25.3,0,-51),2))
	await _pace()
	guards.append(spawn(Vector3(29,0,-51.1),1))


func _unlock(gate: Gate) -> void:
	if opened.has(gate):
		return
	opened[gate] = true
	paths[gate].activate()
	game.fx.burst(paths[gate].global_position+game.OFFSET,game.WARM,0.9)
	game.music.bloom(gate%3)
	if gate==Gate.FINISH:
		complete = true


func tangled() -> bool:
	return is_instance_valid(briars) and briars.collision_layer!=0


func _spent(i: int) -> bool:
	match i:
		0: return opened.has(Gate.INLET)
		1: return opened.has(Gate.REEF)
		2: return opened.has(Gate.EAST) and opened.has(Gate.LAGOON)
		_: return complete


func _swell(i: int) -> void:
	# Uncaught foam disperses harmlessly. A successful catch uses the same
	# one-hit protection as an enemy attack and cannot also protect in combat.
	if game.skills.guard<=0:
		game._sound("foam",-2)
		game.fx.burst(shells[i].global_position+game.OFFSET,game.TEAL,0.44)
		return
	var blocks: int = game.skills.spent
	game.take_hit(Vector3.BACK)
	if game.skills.spent==blocks:
		return
	if i==0:
		_unlock(Gate.INLET)
	else:
		held = i
		_source_shore = last_shore
		game.music.bloom(1)


func _return_tide(p: Vector3) -> bool:
	return last_shore==9 and not seeds[1].visible and not opened.has(Gate.EAST) \
			and p.distance_to(seeds[1].position)<2.6 and game.player.is_on_floor()


func tick(dt: float,p: Vector3) -> void:
	if _return_tide(p) and Input.is_action_just_pressed("garden_absorb"):
		var landing := Vector3(-27,0.04,-51)
		game.fx.burst(game.player.position+game.OFFSET,game.TEAL,1.1)
		game.target += landing-p
		game.player.position = position+landing
		game.player.velocity = Vector3.ZERO
		last_shore = 3
		game.checkpoint = position+refuges[3]
		game.fx.burst(game.player.position+game.OFFSET,game.TEAL,1.4)
		game.music.bloom(1)
		return
	# No invisible time limit. A pearl only returns home on leaving its bank.
	if held>=0 and last_shore!=_source_shore:
		held = -1
	for i in shells.size():
		var shell := shells[i]
		var still := shell.charge==0
		if shell.ripple_step(dt,p,game.skills.known==2,held==i,_spent(i),game.skills.guard>0):
			game._cancel_sound(_surf)
			_swell(i)
		elif still and shell.charge>0:
			_surf = game._sound("ripple",-2)
			if not game.skills.guard:
				game.skills.fx.shell_echo(shell.global_position)
		elif not still and shell.charge==0:
			game._cancel_sound(_surf)
	for i in flowers.size():
		var gate: Gate = FLOWER_GATES[i]
		var powered := held==(1 if i==0 else 2) and not opened.has(gate)
		# The pearl stays with the slime even if it jumps into the trapped lotus.
		if gate==Gate.EAST and tangled():
			powered = false
		if powered and p.distance_to(flowers[i].position)<1.53:
			held = -1
			_unlock(gate)
			game.fx.burst(flowers[i].global_position+Vector3.UP,game.TEAL,1.24)
		flowers[i].pose(dt,0,powered,opened.has(gate))
	Bud.resonate(game,dt,shoots.slice(0,2))
	Bud.resonate(game,dt,shoots.slice(2),held==3)
	if guards[1].life==0 and guards[2].life==0:
		_unlock(Gate.BASIN)
	if guards[3].life==0 and guards[4].life==0:
		_unlock(Gate.CAPE)
	# Lighting both flowers before visiting the secret lets the player
	# continue directly from the lagoon instead of retracing the detour.
	if opened.has(Gate.EAST) and opened.has(Gate.LAGOON) and not seeds[1].visible:
		_unlock(Gate.SHORTCUT)


func splash(at: Vector3) -> void:
	if at.is_equal_approx(LEAF):
		_post.collision_layer = 0
		leaf.bloom()


func spikes(at: Vector3,dir: Vector3) -> void:
	for start in [0,2]:
		var count := 0
		for i in range(start,start+2):
			var bud := shoots[i]
			if not bud.rooted and game.skills.reaches(position+at,dir,bud.global_position):
				bud.pulse()
				count += 1
		if count<2 or (start==2 and held!=3):
			continue
		if start==2:
			held = -1
		shoots[start].rooted = true
		shoots[start+1].rooted = true
		_unlock(Gate.GROTTO if start==0 else Gate.FINISH)


func retry() -> void:
	game._cancel_sound(_surf)
	held = -1
	for shell in shells:
		shell.idle()


func hint(p: Vector3) -> Array:
	return ["E","Вернуться"] if _return_tide(p) else []
