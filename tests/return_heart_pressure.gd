extends "res://tests/return_heart.gd"
## Run the old winning strategy. No movement after reaching whip range.
## Even perfect jumps over every pulse should not solve a storm.

func play() -> void:
	heart = game.heart
	await frames(60)
	await walk("up",39)
	var start: Vector3 = game.player.position
	var last: int = game.health
	var pulses := 0
	var hits := 0
	for tick in 1600:
		if game.health<last or game.falls:
			hits += 1
			print("HIT tick=",tick," health=",game.health," life=",heart.life," phase=",heart.phase)
			last = game.health
		if game.falls or heart.life==0:
			break
		if heart.phase==heart.Phase.BUD and game.shot_cd<=0.0:
			await click(MOUSE_BUTTON_RIGHT)
		elif heart.phase in [heart.Phase.CHARGE,heart.Phase.WAVE]:
			var left: float = (heart.distance-heart.radius)/heart.speed
			if heart.phase==heart.Phase.CHARGE:
				left = heart.WIND - heart.elapsed + (heart.distance-heart.CONTACT)/heart.speed
			if left>0.34:
				Input.action_press("garden_jump")
			elif Input.is_action_pressed("garden_jump"):
				Input.action_release("garden_jump")
				pulses += 1
		elif heart.phase==heart.Phase.OPEN and game.whip_cd<=0.0:
			await click(MOUSE_BUTTON_LEFT)
		await physics_frame
	Input.action_release("garden_jump")
	print("STATIONARY start=",start," jumps=",pulses," hits=",hits,
			" falls=",game.falls," boss=",heart.life," hp=",game.health)
	check(pulses>=2 and game.falls==1 and hits==game.HEARTS,
			"stationary acid, timed jump and whip lose to the storm")
	check(heart.life==heart.HEALTH and game.health==game.HEARTS and heart.phase==heart.Phase.BUD,
			"defeat during a storm resets the court")
