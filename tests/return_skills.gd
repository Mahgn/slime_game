extends "res://tests/return_play.gd"
## Small combat fixture on a real nursery shore. The first corpse, an obstacle
## and two stationary targets isolate the input and damage rules from patrols.

func _press(action: String,ticks := 2) -> void:
	Input.action_press("garden_"+action)
	await frames(ticks)
	Input.action_release("garden_"+action)
	await frames(2)

func _escape() -> void:
	key(KEY_ESCAPE,true)
	await process_frame
	await process_frame
	key(KEY_ESCAPE,false)

func _test() -> void:
	var scene := load("res://scenes/return/ascent.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	var skills = game.skills
	game.acid = true
	game.battled = true
	var zone = route.open_zone(game,0)
	route.unlocked = 4
	route.landed = 4
	game.checkpoint = zone.position+zone.ENTRY
	game.player.position = game.checkpoint
	game.target = game.checkpoint
	await frames(24)
	check(game.player.is_on_floor(),"grounded at nursery")
	var blossom = zone.spawn(Vector3(1.9,0,5.75),1)
	game._damage(blossom,3)
	await _press("absorb",44)
	check(not skills.core and not blossom.eaten and not skills.active and not game.sip,"closed slot rejects a second skill")
	game.player.position = zone.position+Vector3.UP*0.04
	game.target = game.player.position
	await frames(12)
	Input.action_press("garden_absorb")
	await frames(12)
	await _escape()
	var progress: float = game.sip
	await frames(20)
	check(paused and progress>0 and game.sip==progress,"pause freezes core absorption")
	await _escape()
	Input.action_release("garden_absorb")
	await frames(3)
	check(not paused and not game.sip and not skills.core,"releasing E interrupts absorption")
	await _press("absorb",44)
	check(skills.core and not zone.relic.visible and not skills.active and game.acid,"core opens an empty slot and retains acid")
	var gel: ShaderMaterial = game.slime._gel
	var lime: Vector3 = gel.get_shader_parameter("pool_depth")
	check(lime.y>lime.x and lime.y>lime.z,"empty second slot keeps lime acid")

	game.player.position = game.checkpoint
	game.target = game.checkpoint
	var shell = zone.spawn(Vector3(2,0,5.75),2)
	var rear = zone.spawn(Vector3(4,0,5.75),1)
	shell.delay = 120
	rear.delay = 120
	await frames(18)
	await _press("absorb",44)
	check(blossom.eaten and skills.active==1 and skills.known==1 and skills.danger(),"free slot takes spikes in combat")
	var violet: Vector3 = gel.get_shader_parameter("pool_depth")
	check(violet.z>violet.x and violet.z>violet.y,"spikes turn the gel violet")
	aim(rear.body.position)
	await _press("acid")
	await frames(12)
	check(shell.life==4 and shell.sticky>0 and rear.life==3,"acid deals one damage and marks only the first target")
	await _press("skill")
	await _escape()
	var cast: float = skills.winding
	var mark: float = shell.sticky
	var cd: float = skills.cooldowns[1]
	await frames(28)
	check(paused and cast>0 and skills.winding==cast and skills.cooldowns[1]==cd and shell.sticky==mark,"pause freezes cast, cooldown and acid")
	await _escape()
	await frames(28)
	check(shell.life==1 and not shell.sticky and skills.combos==1,"spikes consume acid once for three damage")
	check(rear.life==1,"second target takes two damage once across five spikes")
	aim(shell.body.position)
	await _press("whip")
	await frames(16)
	check(shell.life==0 and not shell.eaten and rear.life==1,"close-range finisher leaves the rear sprout alive")
	Input.action_press("garden_absorb")
	await frames(32)
	var preview: Vector3 = gel.get_shader_parameter("pool_depth")
	check(game.absorbing==shell and preview.x>preview.z,"amber enters the gel during the sip")
	await frames(12)
	Input.action_release("garden_absorb")
	await frames(2)
	check(shell.eaten and skills.known==2 and skills.pending==2 and skills.active==1,"absorbed shell waits until combat ends")
	await _press("swap")
	check(skills.active==1 and game.acid,"Tab cannot change a full slot in combat")
	var waiting: Vector3 = gel.get_shader_parameter("pool_depth")
	check(waiting.z>waiting.x and waiting.z>waiting.y,"queued shell leaves usable spikes visible")

	var wall := StaticBody3D.new()
	game.add_child(wall)
	wall.position = zone.position+Vector3(2.9,0,5.75)
	game._hitbox(wall,0.32,1.9)
	await frames(72)
	check(not skills.danger() and skills.active==2 and not skills.pending,"cover ends threat and equips queued shell")
	var amber: Vector3 = gel.get_shader_parameter("pool_depth")
	check(amber.x>amber.y and amber.y>amber.z,"equipped shell turns the gel amber")
	await _press("swap")
	aim(rear.body.position)
	await _press("skill")
	await frames(26)
	check(skills.cooldowns[1]>0 and rear.life==1,"a wall stops a real cast")
	check(gel.get_shader_parameter("pool_depth")==violet,"switching back restores the spike hue")
	wall.queue_free()
	await frames(115)
	var lip: Vector3 = zone.position+Vector3(7,0,0)
	check(not skills.reaches(lip,Vector3.RIGHT,lip+Vector3.RIGHT*4),"spikes stop at the edge of a terrace")
	aim(rear.body.position)
	await _press("skill")
	await frames(27)
	check(rear.life==0 and rear.eaten and not skills.danger(),"known species leaves no duplicate skill")
	check(skills.active==1 and not skills.pending,"selection behind cover is retained")
	cd = skills.cooldowns[1]
	await _press("swap")
	await _press("swap")
	await _press("skill")
	check(skills.active==1 and skills.cooldowns[1]>0 and skills.cooldowns[1]<cd and not skills.winding,"cycling cannot bypass spike cooldown")
	await _press("swap")
	await _press("skill")
	await _escape()
	var shield: float = skills.guard
	await frames(80)
	check(paused and shield>0 and skills.guard==shield,"pause freezes the shell")
	await _escape()
	await _press("swap")
	check(skills.active==2 and skills.guard>0,"cannot unequip a live shell")
	var hp: int = game.health
	game.take_hit(Vector3.LEFT)
	check(game.health==hp and skills.spent==1 and not skills.guard,"one hit consumes the shell")
	game.take_hit(Vector3.LEFT)
	check(game.health==hp-1 and skills.spent==1,"second hit damages the slime")
	cd = skills.cooldowns[2]
	await _press("swap")
	await _press("swap")
	await _press("skill")
	check(skills.active==2 and skills.cooldowns[2]>0 and skills.cooldowns[2]<cd and not skills.guard,"cycling cannot bypass shell cooldown")
	await frames(180)
	var sprout = zone.spawn(Vector3(-2,0,5.75),1)
	var crab = zone.spawn(Vector3(2,0,5.75),2)
	for tick in 36:
		if sprout.wind>0 and crab.wind>0:
			break
		await frames(1)
	check(sprout.wind>0 and crab.wind>0 and skills.fx.get_child_count()==2,"both enemies telegraph before dealing damage")
	game._damage(sprout,3)
	await frames(3)
	check(not sprout.wind and crab.wind>0 and skills.fx.get_child_count()==1,"defeating the sprout cancels only its own warning")
	await _press("skill")
	for tick in 50:
		if crab.cast>0:
			break
		await frames(1)
	check(crab.cast>0 and skills.spent==2 and game.health==hp-1,"shell intercepts the live ring attack")
	game._damage(crab,5)
	await frames(180)
	await _press("skill")
	check(skills.guard>0,"shell can be cast again")
	game._return(false)
	await frames(6)
	check(skills.guard==0 and not skills.winding and not skills.cooldowns[1] and not skills.cooldowns[2] and not skills.fx.get_child_count(),"checkpoint clears charges, cooldowns and effects")
	check(game.acid and skills.core and skills.known==2 and skills.active==2,"checkpoint retains learned skills")
	check(gel.get_shader_parameter("pool_depth")==amber,"checkpoint retains shell hue")
	await _escape()
	key(KEY_R,true)
	await frames(12)
	key(KEY_R,false)
	check(paused and game==current_scene and game.skills.known==2,"R preserves skills until confirmation")
	key(KEY_DOWN,true)
	key(KEY_DOWN,false)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await frames(9)
	game = current_scene
	check(not paused and not game.acid and not game.skills.core and not game.skills.known and not game.skills.active and not game.skills.spent,"restart clears all learned skills")
	check(game.slime._gel.get_shader_parameter("acidity")==0.0,"restart clears the skill colour")
	await _finish()
