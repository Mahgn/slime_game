extends "res://tests/return_hunt_edges.gd"
## Exercise a wounded hunter through the real opening, then isolate a mixed patrol.

func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	var ch: Hunt = game.chase
	if await _cross_gap(ch) and await _until(Hunt.Phase.TURN,1050):
		await frames(12)
		game._damage(ch.hunter,1)
		check(ch.hunter.life==2,"hunter is wounded before the lethal exchange")
		if await _defeat(ch):
			_retry_patrol()
	await _finish()
	OS.remove_logger(_errors)

func _retry_patrol() -> void:
	var spitter = game.bugs[0]
	var fallen = game.bugs[1]
	var shell = game._make_bug(spitter.post+Vector3.RIGHT*2.0,spitter.role,2)
	game.bugs.append(shell)
	game.skills.learn(0)
	game.skills.core = true
	game.skills.learn(2)
	game._damage(fallen,fallen.life)
	game._damage(spitter,1)
	game._damage(shell,2)
	spitter.body.position += Vector3.LEFT
	shell.body.position += Vector3.RIGHT
	game.health = 1
	game.skills.guard = 0.4
	game.skills.cooldowns[1] = 1.2
	game.skills.cooldowns[2] = 2.4
	game.whip_cd = 0.2
	game.shot_cd = 0.6
	game._return(false)
	check(game.health==1 and spitter.life==2 and shell.life==3,"fall preserves wounds on both sides")
	check(game.skills.guard==0 and game.skills.cooldowns==[0.0,1.2,2.4]
			and game.whip_cd==0.2 and game.shot_cd==0.6,"fall cancels protection without refunding cooldowns")
	game.invulnerable = 0
	check(game.take_hit(Vector3.LEFT),"unprotected last hit triggers defeat")
	check(game.health==game.HEARTS and spitter.life==3 and shell.life==5
			and spitter.body.position==spitter.post and shell.body.position==shell.post,
			"survivors restart at their posts with species-specific health")
	check(fallen.life==0 and fallen.eaten and not fallen.body.visible and fallen.body.collision_layer==0,
			"dead enemies grant no repeat rewards")
	check(game.skills.known==2 and game.acid and game.skills.cooldowns==[0.0,0.0,0.0]
			and game.whip_cd==0 and game.shot_cd==0,"defeat preserves learned abilities and starts a fresh attempt")
