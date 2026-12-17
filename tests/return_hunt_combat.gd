extends "res://tests/return_play.gd"
## Play a terrace duel with no fruit using the real input, physics and hit frames.
const Hunt = preload("res://scripts/return/hunt.gd")
const Pounce = preload("res://scripts/return/beetle_pounce.gd")

func _test() -> void:
	game = load(preload("res://scripts/return/menu.gd").FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	game.chase.phase = Hunt.Phase.BEYOND
	game.chase.maw.hide()
	game.skills.learn(0)
	game.slime.scale = Vector3.ONE
	game.battled = true
	game.chase.ripe[11] = 0.0
	var bug = game.bugs[1]
	var start := Vector3(11.6,1.38,-5.58)
	game.player.position = start
	game.target = start
	for i in 145:
		if bug.runup>0: break
		await physics_frame
	if not check(bug.runup>0 and bug.tracks.visible,"guard signals its charge"):
		await _finish()
		return
	await frames(15)
	var line: Vector3 = bug.dir
	var wind: float = bug.wind
	paused = true
	await frames(10)
	check(bug.wind==wind and bug.rush==0,"pause freezes the charge")
	paused = false
	await snap("combat_warning")
	await move_to("left",8.6)
	check(bug.dir.is_equal_approx(line),"guard commits to the visible line")
	for i in 48:
		if bug.stagger>0: break
		await physics_frame
	check(bug.stagger>0.72 and game.health==4,"sidestep leaves a counter window")
	check(not bug.tracks.visible and bug.body.position.z< -4.5,"guard stops before the cliff")
	await snap("combat_dodge")
	for i in 220:
		if game.bolts.size()>0 and game.bolts[0].node.position.distance_to(game.player.position+game.OFFSET)<2.57:
			break
		await physics_frame
	if check(game.bolts.size()==1,"guard follows its failed rush with spit"):
		aim(game.bolts[0].node.position-game.OFFSET)
		await snap("combat_glint")
		Input.action_press("garden_whip")
		await frames(8)
		Input.action_release("garden_whip")
		check(game.bolts.size()==1 and game.bolts[0].returned and game.bolts[0].shooter==game.player,"whip turns the incoming shot around")
		await snap("combat_return")
		await frames(23)
		check(game.health==4 and bug.life==1 and game.bolts.is_empty(),"return hits the shooter once for two")
	game._clear(true)
	game.player.position = start
	game.player.velocity = Vector3.ZERO
	for i in 185:
		if bug.stagger>0: break
		await physics_frame
	await frames(12)
	check(game.health==3 and bug.stagger>0 and bug.rush==0,"standing still takes one hit from the charge")
	game._clear(true)
	game.player.position = start-Vector3.UP*1.36
	bug.delay = 0.0
	check(not Pounce._start(game,bug),"no charge at a lower shore")
	game.player.position = Vector3(11.6,1.36,-2.98)
	check(not Pounce._start(game,bug),"no charge over the terrace edge")
	await _finish()
