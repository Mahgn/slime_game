extends "res://tests/return_play.gd"
## Staged at the final shore with both abilities. All combat uses player input.

func _wait_for(stage: int,limit: int) -> bool:
	for i in limit:
		if game.heart.phase==stage:
			return true
		await physics_frame
	return check(false,"expected phase "+str(stage)+" got "+str(game.heart.phase))

func _test() -> void:
	game = load("res://scenes/return/heart.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var skills = game.skills
	var heart = game.heart
	var hud = game.find_child("HUD",true,false)
	game.preferences.show_hints = true
	skills.core = true
	skills.known = 2
	skills.active = 2
	await frames(60)
	await walk("up",20)
	check(heart.distance<5.0 and heart.distance>3.74,"in spike range beyond whip")
	await strike_core("garden_acid")
	if await _wait_for(heart.Phase.WAVE,110):
		check(hud._hint().is_empty() and not heart.ripple.get_shader_parameter("passed"),"wave without a written solution")
		await strike_core("garden_skill")
		await frames(42)
		check(heart.phase==heart.Phase.OPEN and skills.spent==1 and game.health==4,"shell opens the flower without a jump")
		if await _wait_for(heart.Phase.BUD,270):
			await walk("swap",2)
			check(skills.active==1,"switch to spikes between waves")
			await strike_core("garden_skill")
			await frames(26)
			check(heart.life==3,"spikes cannot hit a closed bud")
			await frames(107)
			await strike_core("garden_acid")
			if await _wait_for(heart.Phase.CHARGE,45):
				await dodge("leap")
				await frames(31)
				check(hud._hint().is_empty() and heart.opened>0 and heart.glow.scale.x>0.1,"open flower lights up without instructions")
				await strike_core("garden_skill")
				await frames(35)
				check(heart.life==2 and game.health==4,"one petal lost for the whole line of spikes")
	if failed==0:
		await _late_rounds()
	await _finish()

func _late_rounds() -> void:
	var heart = game.heart
	if not await _wait_for(heart.Phase.BUD,75):
		return
	await walk("swap",2)
	await walk("up",16)
	await strike_core("garden_acid")
	if not await _wait_for(heart.Phase.STORM,45):
		return
	await strike_core("garden_skill")
	await frames(56)
	if not check(heart.bolts_left==1 and game.health==4 and game.skills.spent==2
			and game.skills.guard==0,"shell takes one bolt but leaves the next one live"):
		return
	if not await preload("res://tests/return_heart.gd").sidestep(self,1):
		return
	await walk("right",27)
	if not await _wait_for(heart.Phase.WAVE,120):
		return
	await strike_core("garden_skill")
	if not await _wait_for(heart.Phase.OPEN,60):
		return
	check(game.skills.spent==3 and game.health==4,"shell clears second round without the leaf")
	await strike_core("garden_whip")
	if not await _wait_for(heart.Phase.BUD,75):
		return
	check(heart.life==1,"whip still works after a block")
	await walk("swap",2)
	await walk("down",16)
	await strike_core("garden_acid")
	if not await preload("res://tests/return_heart.gd").sidestep(self,3):
		return
	await dodge("final")
	if not check(heart.second and heart.phase==heart.Phase.CHARGE,"the double pulse is still mandatory"):
		return
	await dodge("echo")
	await frames(42)
	await strike_core("garden_skill")
	await frames(40)
	check(heart.life==0 and heart.phase==heart.Phase.BLOOM and game.health==4,
			"spikes finish the last round outside whip range")
