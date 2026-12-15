extends "res://tests/return_play.gd"
## Recovery tests isolated from the uninterrupted route in return_play.gd.

func _test() -> void:
	var scene := load("res://scenes/return/crossing.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(24)
	var flower = game.path.lilies[0]
	check(not flower.opened and flower.platform.collision_layer==0,"closed flower cannot support hero")
	var start: Vector3 = flower.global_position
	check(game._ray(start+Vector3.UP*2,start-Vector3.UP,1).is_empty(),"no floor under closed flower")
	game._fire(game.bugs[0].body,Vector3.LEFT)
	await frames(85)
	check(not flower.blooming and not flower.opened,"beetle cannot open a bud")
	await move_to("right",-0.76)
	await leap("right","closed")
	await frames(35)
	check(game.falls==1 and game.player.position.distance_to(game.SPAWN)<0.12,"jump through closed flower returns to bank")
	aim(start)
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")
	await frames(27)
	check(flower.blooming and not flower.opened and flower.bud.collision_layer==0,"opening disables bud before creating floor")
	await freeze(44)
	check(flower.blooming and not flower.opened and flower.platform.collision_layer==0,"pause preserves part-open flower")
	await frames(25)
	var floor_hit: Dictionary = game._ray(start+Vector3.UP*2,start-Vector3.UP,1)
	check(flower.opened and floor_hit.get("collider")==flower.platform,"physics floor appears after resume")
	await fall_from("down",2,"first bank")
	check(flower.opened and game.acid,"fall keeps opened leaf and skill")
	await move_to("right",-0.76)
	await leap("right","first")
	await leap("right","clearing")
	check(game.path.limit==0 and game.checkpoint==game.SPAWN,"beetle guards the clearing")
	for i in 3:
		aim(game.bugs[0].body.position)
		Input.action_press("garden_acid")
		await frames(4)
		Input.action_release("garden_acid")
		await frames(54)
	var steps: Array = game.path.steps.duplicate()
	await freeze(44)
	check(steps==game.path.steps and steps[0]>0.0,"family pauses in midair")
	check(game.checkpoint==game.path.CLEARING,"cleared checkpoint")
	await move_to("right",10.15)
	await fall_from("up",3,"middle island")
	await frames(134)
	check(game.path.steps.min()==game.path.BANK and not game.won,"family waits safely without second bridge")
	await _preview_leaf()
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	key(KEY_R,true)
	await frames(7)
	key(KEY_R,false)
	check(paused and game==current_scene and game.crossing,"R preserves the crossing until confirmation")
	key(KEY_DOWN,true)
	key(KEY_DOWN,false)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await frames(9)
	game = current_scene
	check(not paused and not game.crossing and not game.acid and game.path==null,"reset while paused leaves no crossing state")
	await _finish()


func _preview_leaf() -> void:
	var path = game.path
	var little = game.family[2]
	await move_to("right",10.15)
	await move_to("up",0.76)
	await frames(22)
	aim(path.BUDS[1])
	await walk("acid",4)
	for tick in 85:
		if path.lilies[1].opened:
			break
		await physics_frame
	await frames(22)
	var landing: Vector3 = path.waypoint(2,path.LEAF)
	var facing: Vector3 = little._body.basis.z.normalized()
	check(facing.dot(little.position.direction_to(landing))>0.99 and little._body.basis.y.y<0.80,
			"little slime faces the newly opened leaf and crouches")
	await snap("preview")
	var pose: Basis = little._body.basis
	await freeze(34)
	check(little._body.basis==pose,"pause freezes the take-off pose")
	await frames(56)
	check(path.steps[2]==path.BANK and little._body.basis.y.y>0.89,
			"little slime stays on shore while the other bud is closed")
	aim(path.BUDS[2])
	await walk("acid",4)
	await frames(62)
	await leap("up","north")
	await leap("up","diagonal",36)
	var crouch := false
	for tick in 110:
		if path.steps[2]==path.LEAF:
			break
		if path.limit>path.BANK and path.steps[2]==path.BANK and little._body.basis.y.y<0.78:
			crouch = true
		await physics_frame
	check(crouch and path.steps[2]==path.LEAF,"after the hero crosses, the little slime jumps to the indicated leaf")


func freeze(count: int) -> void:
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	var time: float = game.time
	await frames(count)
	check(paused and time==game.time,"pause freezes scene")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)


func fall_from(direction: String,count: int,label: String) -> void:
	Input.action_press("garden_"+direction)
	for tick in 154:
		if game.falls>=count:
			break
		await physics_frame
	Input.action_release("garden_"+direction)
	await frames(4)
	check(game.falls==count and game.player.position.distance_to(game.checkpoint)<0.15,"fall returns to "+label)
