extends "res://tests/return_play.gd"
## Stage each bank separately. Actual aiming, absorption, shots, windup and
## grounding use the game loop, including the usual floor/occlusion checks.
var zone
var pilot := preload("res://tests/return_garden_input.gd").new()

func _stage(index: int) -> void:
	zone = game.route.open_zone(game,index)
	game.route.unlocked = 4+index
	game.route.landed = 4+index
	game.checkpoint = zone.position+zone.ENTRY
	pilot.t = self
	pilot.game = game
	pilot.zone = zone
	pilot.start = zone.position

func _stand(local: Vector3) -> void:
	game.player.position = zone.position+local+Vector3.UP*0.04
	game.player.velocity = Vector3.ZERO
	game.knock = Vector3.ZERO
	game.target = game.player.position
	await frames(45)
	check(game.player.is_on_floor() and game.falls==0,"solid ground at "+str(local))

func _face(bud) -> void:
	aim(bud.global_position)
	await frames(22)

func _test() -> void:
	if CAPTURE_SIZES.has(mode):
		root.mode = Window.MODE_WINDOWED
		root.size = CAPTURE_SIZES[mode]
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.acid = true
	game.battled = true
	game.skills.core = true
	_stage(0)
	await _stand(Vector3(-21.8,0,0))
	await pilot._defeat(zone.sprout)
	await _stand(Vector3(-25,0,0))
	var first = zone._first
	await _face(first)
	check(first._lit==0 and not first.rooted,"no response to aim before absorption")
	await snap("dormant")
	await pilot._sip()
	await _face(first)
	check(first._lit==1 and first._focus==0 and not first.rooted,"wakes on absorption, beyond reach")
	check(zone.hint(game.player.position-zone.position).is_empty(),"no solution prompt")
	await snap("learned")
	await _stand(Vector3(-26,0,-1.8))
	aim(game.player.position+Vector3.RIGHT*3)
	await frames(20)
	check(first._focus==0,"off-axis inside range")
	await snap("off_axis")
	await _face(first)
	check(first._chord==1 and not first.rooted,"correct aim lights the stone without raising a bridge")
	await snap("aligned")
	var clock: float = first._spill.get_shader_parameter("phase")
	paused = true
	await frames(15)
	check(first._spill.get_shader_parameter("phase")==clock,"pause freezes light")
	paused = false
	Input.action_press("garden_skill")
	await frames(3)
	Input.action_release("garden_skill")
	aim(game.player.position+Vector3.RIGHT*3)
	await frames(10)
	check(first._chord==1 and game.skills.winding>0,"committed cast retains the original aim")
	await frames(55)
	check(first.rooted and first._chord==0 and first._jade.visible,"cast opens jade, light settles")
	await snap("rooted")
	await _stand(Vector3(-26,0,-21.6))
	aim(zone._pair[0].global_position)
	await frames(5)
	check(game.skills.cooldowns[1]>0 and zone._pair[0]._focus==0,"cooldown prevents a premature response")
	await frames(24)
	await _face(zone._pair[0])
	check(zone._pair[0]._focus==1 and zone._pair[0]._chord==0 and zone._pair[1]._focus==0,"one warm stone does not count as a pair")
	await snap("partial")
	await _stand(Vector3(-27.5,0,-25))
	await _face(zone._pair[1])
	check(zone._pair.all(func(b): return b._chord==1),"both stones sing on the same axis")
	await snap("pair")
	await pilot._spikes(zone._pair[1].position)
	check(zone._pair.all(func(b): return b.rooted),"both marked stones open in one cast")
	await _stand(Vector3(27,0,-26.8))
	await _face(zone._amber)
	check(zone._amber.husk!=null and zone._amber._focus==1 and zone._amber._chord==0,"amber catches acid but never advertises a viable spike cast")
	await snap("amber")
	await pilot._acid(zone.AMBER)
	await frames(50)
	check(not zone._amber.husk and zone._amber._chord==1 and not zone._amber.rooted,"acid reveals the unrooted amethyst")
	await snap("stripped")
	await _stand(Vector3(2,0,-49))
	await _face(zone._heart)
	check(zone._cross.all(func(b): return b._chord==0),"sealed hub blocks both lines")
	await pilot._acid(zone.HEART)
	await _face(zone._heart)
	check(zone._heart._chord==1 and zone._cross[0]._chord==1 and zone._cross[2]._chord==0,"only the aimed seam lights")
	await snap("cross")
	_stage(1)
	game.skills.known = 2
	await _stand(Vector3(24.6,0,-76))
	await _face(zone.shoots[3])
	check(zone.shoots[3]._lit==0,"cape waits for a pearl")
	zone._source_shore = zone.last_shore
	zone.held = 3
	game.skills.equip(2)
	await frames(21)
	check(zone.shoots[3]._lit==0,"no false signal while wearing shell")
	game.skills.equip(1)
	await _face(zone.shoots[3])
	check(zone.shoots[3]._chord==1,"pearl and stone affinity light cape")
	await snap("pearl")
	_stage(2)
	await _stand(Vector3(0,0,-51.8))
	await _face(zone.rows[7])
	check(zone.rows[7]._lit==0,"central pair waits for lightning")
	zone.charged[3] = true
	await _face(zone.rows[7])
	check(zone.rows[6]._chord==1 and zone.rows[7]._chord==1,"charged central pair responds")
	await snap("crown")
	await _finish()
