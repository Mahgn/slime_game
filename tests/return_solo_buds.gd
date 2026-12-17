extends "res://tests/return_heart.gd"
## Start at each storm checkpoint. Aim and fire through the normal projectile path.

func _shoot(leaf,side: String) -> void:
	# Wait past the old helper's landing before touching the controls.
	await frames(65)
	check(leaf.visible and not leaf.blooming and not leaf.opened and leaf.bud.collision_layer==8
			and leaf.platform.collision_layer==0,side+" waits for acid")
	var mouse := InputEventMouseMotion.new()
	mouse.position = game.eye.unproject_position(leaf.global_position+game.OFFSET)
	root.push_input(mouse,true)
	await frames(3)
	check(leaf._halo.visible and leaf._halo.scale.x>1.5,side+" responds to aim")
	Input.action_press("garden_acid")
	await frames(2)
	Input.action_release("garden_acid")
	check(game.bolts.size()==1,side+" acid projectile in flight")
	await frames(55)
	check(leaf.opened and leaf.platform.collision_layer==1 and leaf.bud.collision_layer==0
			and leaf.grounds(leaf.global_position) and heart.phase==heart.Phase.BUD,
			side+" grounds lightning without waking the flower")

func _test() -> void:
	game = load("res://scenes/return/heart.tscn").instantiate()
	game.hunt = true
	root.add_child(game)
	current_scene = game
	heart = game.heart
	await frames(40)
	check(game.acid and game.family.is_empty(),"solo arena with acid")
	heart.life = 2
	heart.retry(false)
	await _shoot(heart.west,"west")
	heart.life = 1
	heart.retry(false)
	check(not heart.west.visible and heart.west.platform.collision_layer==0,"west cleared")
	await _shoot(heart.east,"east")
	heart.retry(false)
	await _shoot(heart.east,"east after retry")
	heart.retry(true)
	check(heart.life==heart.HEALTH and not heart.west.visible and not heart.east.visible
			and heart.east.platform.collision_layer==0 and heart.east.bud.collision_layer==0,
			"defeat clears both leaves")
	await _finish()
