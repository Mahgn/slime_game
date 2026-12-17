extends "res://tests/return_route.gd"
## Staged visits to the causeway and the fork. The uninterrupted journey
## and the opposite order of the bells are covered by return_play / route.

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(20)
	game.acid = true
	await _place(game.HOME+Vector3.UP*0.04)
	await _place(game.path.position+game.SPAWN)
	game.path.limit = game.path.END
	game.path.steps.fill(float(game.path.END))
	await _place(game.path.position+game.path.HOME+Vector3.UP*0.04)
	var story = game.route.journey
	var kin = game.route.relatives
	var grove = game.grove
	var origin: Vector3 = grove.position
	if "--fork-preview" in OS.get_cmdline_user_args():
		await _walk_to_fork(origin)
		await _finish()
		return
	check(story.sky.is_visible_in_tree() and story._lights[0].visible,"a light heads for the distant flower")
	await snap("journey_01_gift")
	var point: Vector3 = story._lights[0].position
	await freeze(21)
	check(story._lights[0].position.is_equal_approx(point),"pause holds the gift")
	await frames(46)
	await snap("journey_02_bolt")
	check(story.bolt.visible and story.bolt.channel.visible,"the same storm reaches the flower")
	await frames(210)
	await _place(origin+grove.ENTRY)
	await _place(origin+Vector3(0,0.04,2.1))
	check(not story._lights[0].visible and not story.bolt.visible and game.route.hops.is_empty(),
			"family arrived and distant signal ended")
	var hp: int = game.health
	grove.contact(game,grove.bodies[0])
	await frames(74)
	await snap("journey_03_brace")
	await frames(41)
	check(kin.spent and game.health==hp and not grove.tuned[0] and grove.phase==grove.Phase.IDLE,
			"elder covers a first miss without tuning the bell")
	await snap("journey_04_cover")
	await frames(52)
	grove.contact(game,grove.bodies[0])
	await frames(116)
	check(game.health==hp-1 and grove.phase==grove.Phase.IDLE,"a second missed wave hurts")
	await _place(origin+Vector3(0,0.04,2.1))
	if not await tune_bell(0,"journey"):
		await _finish()
		return
	await _place(origin+Vector3(5.0,0.04,1.6))
	await frames(38)
	check(kin.side==1 and game.family[1].position.x>origin.x+5.0 and kin.noticed==0,
			"scout follows the player's eastern approach")
	grove.contact(game,grove.lilies[2].bud)
	await frames(18)
	await snap("journey_05_scout")
	check(kin.noticed==4 and not grove.lilies[3].opened and not grove.lilies[3].blooming,
			"the scout answers a bloom without solving the next lily")
	await _place(origin+Vector3(-5.3,0.04,0))
	await frames(95)
	check(kin.side==-1 and game.family[1].position.x<origin.x-5.0,"crossing back changes the scout's mind")
	await snap("journey_06_west")
	# Simulate a remote bell, then physically return. No off-screen reward.
	await _place(origin+Vector3(20,0.04,-1.6))
	grove.tuned[2] = true
	await frames(90)
	check(story.growth[1]==0.0,"a remote bloom waits until visible")
	await _place(origin+Vector3(0,0.04,-2.8))
	await frames(56)
	await snap("journey_07_half")
	check(story.growth[0]==0.0 and story.growth[1]==1.0 and kin.side==-1,
			"eastern flower alone wakes and the scout watches the other bank")
	grove.tuned[1] = true
	await frames(105)
	await snap("journey_08_whole")
	check(story.growth[0]==1.0 and story.growth[1]==1.0 and kin.side==0 and kin.spent,
			"both flowers open, the scout comes home, no new shield")
	await _finish()

# Start at the causeway, then use controls throughout this take.
func _walk_to_fork(origin: Vector3) -> void:
	var grove = game.grove
	await frames(148)
	if absf(game.player.position.x-origin.x)>0.08:
		await move_to("left" if game.player.position.x>origin.x else "right",origin.x)
	await cross_bridge("approach",-40.0,origin+grove.ENTRY)
	await frames(52)
	await move_to("up",origin.z+2.1)
	await shoot(origin+grove.BELLS[0])
	await frames(158)
	check(game.route.relatives.spent and game.health==game.HEARTS,"elder covers the missed wave on foot")
	if not await tune_bell(0,"spring"):
		return
	await frames(27)
	await move_to("right",origin.x+6.1)
	await move_to("up",origin.z+1.6)
	await frames(28)
	await open_leaves(origin+grove.LEAVES[2],origin+grove.LEAVES[3])
	await frames(38)
	check(game.route.relatives.side==1 and grove.lilies[3].opened,"followed the pink scout on foot")
