extends "res://tests/return_crossing.gd"
## Alternative order and recovery in the single-scene route. return_play.gd
## covers uninterrupted travel. Here we may stage the hero at a landmark.

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(20)
	await _reach_grove()
	if failed==0:
		await _east_first()
	if failed==0:
		await _west_last()
	if failed==0:
		await _last_bridge()
	await _finish()


func _revisit_bridge() -> void:
	var link = game.route.bridges[0]
	var stone = link._courses[0]
	check(link.ready_to_cross and link._floor.collision_layer==1,"distant bridge keeps its deck")
	check(stone.sky_source!=null and not stone.is_processing() and stone.garden.distant_bridge,
			"distant bridge rests its stone and grass updates")
	await _place(game.HOME+Vector3.UP*0.04)
	check(stone.is_processing() and not stone.garden.distant_bridge and absf(stone.clock-stone.sky_source.clock)<0.05,
			"return restores the bridge wind at the current sky time")


func _place(at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await frames(45)
	check(game.player.is_on_floor() and game.player.position.distance_to(at)<0.12,"grounded at "+str(at))


func _reach_grove() -> void:
	game.acid = true
	await _place(game.HOME+Vector3.UP*0.04)
	if not check(game.path!=null and not game.won,"first reunion starts crossing"):
		return
	await _place(game.path.position+game.SPAWN)
	# Stage a completed crossing but let Route handle both arrivals.
	game.path.limit = game.path.END
	game.path.steps.fill(float(game.path.END))
	await _place(game.path.position+game.path.HOME+Vector3.UP*0.04)
	if not check(game.grove!=null and not game.won,"second reunion starts grove"):
		return
	var grove = game.grove
	await _place(grove.position+grove.ENTRY)
	check(game.route.landed==2 and game.checkpoint.is_equal_approx(grove.position+grove.ENTRY),
			"entered grove from crossing")
	await move_to("up",grove.position.z+2.1)
	if await tune_bell(0,"center"):
		check(grove.lilies.size()==4 and grove.guards.size()==2,"central bell unlocks both branches")
		for guard in grove.guards:
			check(guard in game.bugs and guard.body.is_visible_in_tree() and guard.body.can_process(),
					"bell activates a visible guard")
		for lily in grove.lilies:
			check(lily.is_visible_in_tree() and lily.can_process(),"bell reveals a lily")


func _solid(first: int) -> bool:
	for i in [first,first+1]:
		var leaf = game.grove.lilies[i]
		var at: Vector3 = leaf.global_position
		if not leaf.opened or game._ray(at+Vector3.UP,at-Vector3.UP,1).get("collider")!=leaf.platform:
			return false
	return true


func _east_first() -> void:
	var grove = game.grove
	var origin: Vector3 = grove.position
	var east := origin+Vector3(17.18,0.04,-1.6)
	var approach := origin+Vector3(20,0.04,-1.6)
	await _place(origin+Vector3(6.1,0.04,1.6))
	await open_leaves(origin+grove.LEAVES[2],origin+grove.LEAVES[3])
	game.health = game.HEARTS-1
	await leap("right","")
	check(game.player.is_on_floor() and game.player.position.distance_to(origin+grove.LEAVES[2])<0.7,
			"landed on first east leaf")
	await fall_from("down",1,"grove entrance")
	check(game.checkpoint.is_equal_approx(origin+grove.ENTRY) and grove.tuned==[true,false,false]
			and _solid(2) and game.acid and game.health==game.HEARTS-1,
			"fall keeps central bell and eastern leaves without restoring lost health")
	await _place(approach)
	await shoot(origin+grove.BELLS[2])
	for tick in 110:
		if grove.phase==grove.Phase.WAVE: break
		await physics_frame
	await frames(4)
	var health: int = game.health
	var radius: float = grove.radius
	var elapsed: float = grove.elapsed
	await freeze(50)
	check(grove.phase==grove.Phase.WAVE and radius>0 and grove.radius==radius
			and grove.elapsed==elapsed and game.health==health,"pause freezes eastern wave mid-flight")
	await frames(40)
	check(not paused and game.health==health-1 and grove.phase==grove.Phase.IDLE,
			"resumed wave hits once and resets the trial")
	for i in health-1:
		await shoot(origin+grove.BELLS[2])
		await frames(124)
	check(game.falls==2 and game.health==game.HEARTS and game.checkpoint.is_equal_approx(east)
			and game.player.position.distance_to(east)<0.12,"lost trial returns to east bank")
	check(grove.phase==grove.Phase.IDLE and grove.active==-1 and not grove.wave.visible
			and grove.tuned==[true,false,false] and _solid(2),"defeat clears waves but keeps progress")
	await _place(approach)
	if not await tune_bell(2,"east"):
		return
	await _place(origin+grove.LEAVES[3]+Vector3.UP*0.04)
	await fall_from("up",3,"east bank")
	check(game.checkpoint.is_equal_approx(east) and grove.tuned==[true,false,true]
			and _solid(2) and grove.guards[0].life>0 and grove.guards[1].life>0,"east completed first")
	await _place(origin+Vector3(0,0.04,-5))
	check(game.checkpoint.is_equal_approx(origin+Vector3(0,0.04,2.24)) and game.heart==null
			and not game.route.bridges[2].ready_to_cross and not game.won,"two bells cannot open last bridge")


func _west_last() -> void:
	var grove = game.grove
	var origin: Vector3 = grove.position
	var west := origin+Vector3(-17.18,0.04,0)
	var approach := origin+Vector3(-20.1,0.04,0)
	await _place(origin+Vector3(-6.1,0.04,0))
	await open_leaves(origin+grove.LEAVES[0],origin+grove.LEAVES[1])
	game._damage(grove.guards[0],grove.guards[0].life)
	await _place(approach)
	aim(origin+grove.BELLS[1])
	Input.action_press("garden_whip")
	await frames(12)
	Input.action_release("garden_whip")
	check(game.whip_cd>0 and not grove.tuned[1],"one remaining guard blocks west bell")
	for tick in 900:
		if game.falls>3: break
		await physics_frame
	check(game.falls==4 and game.health==game.HEARTS and game.checkpoint.is_equal_approx(west)
			and game.player.position.distance_to(west)<0.12 and game.bolts.is_empty(),"defeat returns to west bank")
	check(grove.guards[0].life==0 and grove.guards[1].life>0 and grove.tuned==[true,false,true]
			and _solid(0) and _solid(2),"defeat keeps fallen guard, two bells and four leaves")
	game._damage(grove.guards[1],grove.guards[1].life)
	await _place(approach)
	if not await tune_bell(1,"west"):
		return
	await _place(origin+grove.LEAVES[1]+Vector3.UP*0.04)
	await fall_from("down",5,"west bank")
	check(game.checkpoint.is_equal_approx(west) and grove.complete() and game.heart==null and not game.won
			and _solid(0) and _solid(2),"all bells persist while the family waits at the exit")


func _last_bridge() -> void:
	await _place(game.grove.position+Vector3(0,0.04,-5))
	await wait_bridge(game.route.bridges[2])
	if not check(game.route.sun!=null and game.heart==null and game.route.bridges[2].ready_to_cross
			and not game.won,"the return to the arch opens the Sun Gardens"):
		return
	await _sun_gardens()
	# This test isolates causeways. Puzzle input is covered in return_play.
	for i in 3:
		var zone = game.route.zones.back()
		await _place(zone.position+zone.ENTRY)
		zone.complete = true
		zone.flight = 1.0
		await _place(zone.position+Vector3(0,0.04,-79.75))
		await wait_bridge(game.route.bridges[4 + i])
	if not check(game.heart!=null and game.sanctuary and game.route.bridges[6].ready_to_cross
			and not game.won,"the reunited family opens the final bridge"):
		return
	await _revisit_bridge()
	await _place(game.heart.position+game.heart.ENTRY)
	await _place(game.home+Vector3.UP*0.04)
	check(game.route.landed==7 and game.checkpoint.is_equal_approx(game.heart.position+game.heart.ENTRY)
			and game.heart.life==game.heart.HEALTH and not game.won,"final arch cannot bypass the flower")
	# Stage only the last opening. The real lash starts the family reunion.
	await _place(game.heart.position+Vector3(0,0.04,-3))
	game.heart.life = 1
	game.heart.phase = game.heart.Phase.OPEN
	game.heart.elapsed = 0.0
	await strike_core("garden_whip")
	await frames(9)
	await move_to("up",game.home.z)
	check(game.heart.life==0 and not game.heart.gathered() and not game.won,
			"hero at the final arch must wait for the family")
	await frames(190)
	check(game.awaiting_reunion() and not game.won,"leaving with missing seeds needs an explicit choice")
	var story = game.route.journey
	await _place(game.route.ECHO+Vector3(0,0.04,-79.75))
	await frames(100)
	check(story.sky.is_visible_in_tree() and story._petals.get_shader_parameter("healed")==1.0
			and not story.bolt.visible and story._send<0.0,"healed flower stays bright when returning for seeds")
	await _place(game.home+Vector3.UP*0.04)
	check(game.awaiting_reunion() and not game.won,"returning to the arch keeps the choice open")
	Input.action_press("garden_absorb")
	await frames(3)
	Input.action_release("garden_absorb")
	check(game.heart.gathered() and game.won and game.dawn==null and game.grove.complete() and game.falls==8
			and not game.route.sun.rescued,"east-first run ends with the family without the optional moth")


func _sun_gardens() -> void:
	var sun = game.route.sun
	var origin: Vector3 = game.route.SUN
	var bank := origin+Vector3(25,0.04,-7.2)
	await _place(origin+sun.ENTRY)
	check(game.route.landed==3 and game.checkpoint.is_equal_approx(origin+sun.ENTRY)
			and not sun.links[0].ready_to_cross,"entered the Sun Gardens at a closed bridge")
	# Stage the same mirror turns as a lash. The playthrough tests the hits.
	sun.dials[0].turn(game,0)
	await wait_bridge(sun.links[0])
	check(sun.dials[0].complete and sun.links[0].ready_to_cross,"first beam opens the eastern bridge")
	await _place(bank)
	sun.dials[1].turn(game,0)
	await fall_from("up",6,"eastern garden")
	check(sun.dials[1].directions==[3,2] and not sun.dials[1].complete and not sun.ferry.ready_to_board
			and sun.links[0].ready_to_cross,"fall keeps mirror orientation without raising the ferry")
	await _place(bank)
	sun.dials[1].turn(game,0)
	sun.dials[1].turn(game,1)
	await frames(68)
	if not check(sun.dials[1].complete and sun.ferry.ready_to_board,"second beam awakens the ferry"):
		return
	if not await _board("up"):
		return
	await frames(90)
	var rider: Vector3 = game.player.position
	var deck: Vector3 = sun.ferry._deck.position
	await freeze(43)
	check(sun.ferry.moving and sun.ferry._deck.position==deck and game.player.position==rider,
			"pause freezes deck and rider in mid-crossing")
	await fall_from("right",7,"ferry landing")
	check(sun.dials[1].complete and sun.ferry.ready_to_board and not sun.ferry.north,
			"fall from the deck returns the leaf to the departure bank")
	await _place(bank)
	if not await _ride("up",-19.1):
		return
	game._damage(sun.guards[0],sun.guards[0].life)
	await frames(3)
	check(sun.lily==null and sun.side==null,"one surviving guard keeps both buds dormant")
	game._damage(sun.guards[1],sun.guards[1].life)
	await frames(40)
	if not check(sun.lily!=null and sun.side!=null,"both buds emerge after the second guard"):
		return
	for leaf in [sun.lily,sun.side]:
		var bud: Vector3 = leaf.global_position
		check(leaf.visible and game._ray(bud+Vector3.UP*2,bud,8).get("collider")==leaf.bud
				and leaf.platform.collision_layer==0,"bud accepts acid before providing a floor")
	if not await _ride("down",-7.2):
		return
	if not await _ride("up",-19.1):
		return
	sun.contact(game,sun.lily.bud)
	await frames(45)
	check(sun.lily.opened and sun.side.visible and sun.side.bud.collision_layer==8
			and not sun.links[2].ready_to_cross,"north bank opens only the main path")
	await _place(origin+Vector3(25,0.04,-55))
	var last = sun.dials[2]
	last.turn(game,0)
	last.turn(game,1)
	await fall_from("up",8,"double mirror garden")
	check(last.lit==[true,false] and last.directions==[1,0,2,1] and not sun.complete
			and not sun.links[1].ready_to_cross,"the west beam stays aligned after a fall")
	for mirror in [2,2,3,3]:
		last.turn(game,mirror)
	await wait_bridge(sun.links[1])
	check(last.complete and sun.complete and sun.links[1].ready_to_cross and not sun.together
			and not sun.rescued and game.heart==null,"both flowers bloom before the family arrives")
	await _place(origin+Vector3(0,0.04,-51))
	check(not sun.together and game.heart==null,"exit waits for the family even if the hero arrives first")
	await frames(620)
	check(sun.together and not sun.rescued,"family arrives without the moth")


func _board(direction: String) -> bool:
	Input.action_press("garden_"+direction)
	for tick in 72:
		if game.route.sun.ferry.moving:
			break
		await physics_frame
	Input.action_release("garden_"+direction)
	return check(game.route.sun.ferry.moving and game.player.is_on_floor(),"boarded leaf going "+direction)


func _ride(direction: String, landing: float) -> bool:
	var ferry = game.route.sun.ferry
	if not await _board(direction):
		return false
	await frames(235)
	if not check(ferry.north==(direction=="up") and not ferry.moving and not ferry.ready_to_board
			and game.player.is_on_floor(),"leaf waits for the rider to disembark"):
		return false
	await move_to(direction,game.route.SUN.z+landing)
	return check(ferry.ready_to_board and game.player.is_on_floor(),"landing rearms the ferry")
