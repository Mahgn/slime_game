extends "res://tests/return_play.gd"
## Isolate the last shore. The uninterrupted journey with six seeds is in return_hunt.

func _test() -> void:
	game = load(preload("res://scripts/return/menu.gd").FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(61)
	var hints: bool = game.preferences.show_hints
	game.preferences.show_hints = false
	var hud = game.find_child("HUD",true,false)
	var route = game.route
	game.chase.phase = game.chase.Phase.BEYOND
	game.chase.maw.hide()
	game.slime.scale = Vector3.ONE
	game.battled = true
	game.heart = route._open_props(game,route.Heart)
	game.sanctuary = true
	game.home = route.COURT+game.heart.HOME
	game.checkpoint = route.COURT+game.heart.ENTRY
	game.player.position = game.home+Vector3.UP*0.04
	game.target = game.home
	game.heart.life = 1
	game.heart._damage(game,game.heart.position,Vector3.FORWARD)
	await frames(98)
	check(not game.chase.ending.available(game),"no prompt during arrival")
	await snap("solo_arrival")
	await frames(94)
	check(game.chase.ending.available(game) and game.chase.ending.bead.is_visible_in_tree(),"whale offers the missing gel")
	check(hud._hint().is_empty() and not game.won and game.skills.found==0,"no hints or automatic ending")
	await snap("solo_wait")
	Input.action_press("garden_absorb")
	await frames(42)
	var partial: float = game.sip
	check(partial>0.0 and game.slime.scale.x>1.0 and not game.won,"mass starts to return")
	paused = true
	await frames(55)
	check(game.sip==partial and not game.won,"pause freezes pull")
	paused = false
	Input.action_release("garden_absorb")
	await frames(3)
	check(game.sip==0.0 and game.slime.scale==Vector3.ONE and game.fx.stream==null,"release cancels pull")
	await move_to("down",game.home.z+3.4)
	Input.action_press("garden_absorb")
	await frames(84)
	check(not game.won and not game.chase.ending.available(game),"can leave the rim and return")
	Input.action_release("garden_absorb")
	await move_to("up",game.home.z)
	Input.action_press("garden_absorb")
	await frames(45)
	await snap("solo_draw")
	game._return(false)
	Input.action_release("garden_absorb")
	await frames(56)
	check(game.sip==0 and game.slime.scale==Vector3.ONE and not game.won,"retry clears pull")
	await move_to("up",game.home.z)
	Input.action_press("garden_absorb")
	await frames(82)
	Input.action_release("garden_absorb")
	check(game.won and game.sowing==null and game.skills.found==0,"finish without seeds")
	check(game.slime.scale.is_equal_approx(Vector3.ONE*game.chase._mass),"recover original mass")
	await snap("solo_whole")
	await frames(225)
	check(not game.chase.maw.visible and not game.chase.ending.bead.visible,"whale leaves without the gel")
	await snap("solo_end")
	game.preferences.show_hints = hints
	await _finish()
