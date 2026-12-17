extends "res://tests/return_beetle_film.gd"

# A second route through the first fight, without baiting the charge.
func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	var hints: bool = game.preferences.show_hints
	game.preferences.show_hints = false
	await frames(61)
	if await _land(game.chase):
		await _berry(game.chase)
	game.preferences.show_hints = hints
	await _finish()

func _berry(ch: Hunt) -> void:
	var fruit := ch.pods[Hunt.BANK_FRUIT]
	await move_to("down", 6.34)
	var hud: Node = game.find_child("HUD",true,false)
	game.preferences.show_hints = true
	check(hud._hint() == ["ЛКМ","Удар хлыстом"], "sidestep retires the movement prompt")
	game.preferences.show_hints = false
	aim(fruit.position)
	await frames(5)
	check(ch.resting and fruit._nectar and fruit._nectar.visible, "ripe fruit responds before combat")
	await snap("beetle_aim")
	Input.action_press("garden_whip")
	await frames(2)
	Input.action_release("garden_whip")
	check(ch.ripe[Hunt.BANK_FRUIT] > 0, "fruit waits for whip contact")
	await frames(12)
	await snap("beetle_lash")
	if not check(ch.ripe[Hunt.BANK_FRUIT] == 0 and ch.hunter.life == 2 and ch._stun > 0,
			"honey interrupts the first attack and counts just once"):
		return
	var stuck := ch.hunter.body.position
	var left := ch._stun
	paused = true
	await frames(16)
	paused = false
	check(ch._stun == left, "pause freezes honey")
	await frames(15)
	check(stuck == ch.hunter.body.position and ch._wind == 0, "beetle stays stuck")
	await move_to("right", -14.03)
	aim(ch.hunter.body.position)
	await frames(3)
	Input.action_press("garden_whip")
	await frames(52)
	Input.action_release("garden_whip")
	await frames(44)
	_mark("after two lashes")
	print("life=",ch.hunter.life," close=",ch.close_age," signs=",ch.signs.visible)
	if not check(ch.hunter.life == 0 and not game.acid and ch.close_age > 0 and ch.signs.visible,
			"two hits leave the sac within reach"):
		return
	check(hud._hint().is_empty(), "no hint text")
	Input.action_press("garden_absorb")
	await frames(18)
	check(game.sip > 0 and ch._pull > 0, "sac follows the pull")
	Input.action_release("garden_absorb")
	await frames(25)
	check(game.sip == 0 and not game.acid and not ch.hunter.eaten and ch._pull == 0 and ch.signs.visible,
			"interrupted absorption returns the sac")
	await snap("beetle_retry")
	Input.action_press("garden_absorb")
	await frames(46)
	Input.action_release("garden_absorb")
	await frames(31)
	check(game.acid and ch.hunter.eaten and not ch.signs.visible and ch.phase == Hunt.Phase.PROWL,
			"second hold grants acid and removes the invitation")
	await _practice(ch, hud)

func _practice(ch: Hunt, hud: Node) -> void:
	if not check(ch.roots in game.gates and ch.shelter in game.gates, "both thickets survived"):
		return
	var cue := ch.venom
	aim(game.player.position+Vector3.BACK*2)
	await frames(24)
	check(hud._hint().is_empty() and cue._mouth.visible and not cue.aimed,
			"without text the slime still gathers acid")
	await snap("acid_learned")
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")
	await frames(18)
	check(not cue._mouth.visible and ch.roots in game.gates and ch.shelter in game.gates,
			"firing away from both thickets misses")
	await move_to("right",-12.40)
	await move_to("up",4.36)
	aim(ch.shelter.position)
	await frames(28)
	check(cue.aimed==ch.shelter and ch.shelter.is_ancestor_of(cue._wood),
			"the other thicket also responds after recharge")
	await snap("acid_cover")
	var age := cue._age
	paused = true
	await frames(18)
	paused = false
	check(age==cue._age and cue._sap.get_shader_parameter("sap_time")==age,
			"pause freezes intake and veins")
	aim(ch.roots.position)
	await frames(15)
	check(cue.aimed==ch.roots and ch.roots.is_ancestor_of(cue._wood)
			and not ch.shelter.find_child("Amber Thicket",true,false).material_overlay,
			"only the targeted thicket keeps the overlay")
	Input.action_press("garden_whip")
	await frames(4)
	Input.action_release("garden_whip")
	await frames(10)
	check(ch.roots in game.gates and cue._echo>0,"wood rejects a lash and the slime draws breath")
	await snap("acid_rebuff")
	await frames(24)
	Input.action_press("garden_acid")
	await frames(3)
	Input.action_release("garden_acid")
	await frames(19)
	check(ch.roots not in game.gates and ch.shelter in game.gates and not cue._wood,
			"only the struck gate dissolves")
	await snap("acid_thaw")
	await frames(64)
	check(not is_instance_valid(ch.roots) and not cue._mouth.visible and not cue.pulse,
			"the opening ends the recurring hint")
