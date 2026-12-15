extends "res://tests/return_play.gd"
# Staging uses actual island/foe spawns and existing input mapping. No forced damage or movement of targets.
var zone

func _stage_zone(index:int) -> void:
	var route=game.route
	zone=route.open_zone(game,index)
	route.unlocked=4+index
	route.landed=4+index
	game.checkpoint=zone.position+zone.ENTRY

func _stand(local:Vector3,ticks:=75)->void:
	game.player.position=zone.position+local+Vector3.UP*0.03
	game.player.velocity=Vector3.ZERO
	game.knock=Vector3.ZERO
	game.target=game.player.position
	await frames(ticks)
	check(game.player.is_on_floor() and game.falls==0,"standing on actual floor at "+str(game.player.position-zone.position))

func _mouse(bug,pressed:bool)->void:
	var button=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_RIGHT
	button.button_mask=MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	button.pressed=pressed
	button.position=game.eye.unproject_position(bug.body.position+game.OFFSET)
	button.global_position=button.position
	if pressed:
		check(root.get_visible_rect().has_point(button.position),"target on screen "+str(button.position)+" in "+str(root.get_visible_rect()))
	Input.parse_input_event(button)
	Input.flush_buffered_events()

func _attack(label:String, bug, ticks:int, partner=null)->Dictionary:
	var before:Vector3=bug.body.position
	var distance:float=game.player.position.distance_to(before)
	var hp:int=game.health
	var prior:int=bug.life
	var casts:=0
	var max_move:=0.0
	var from_post:=0.0
	var cast:float=bug.cast
	var blocked:=false
	var last_deflection:float=game.deflected
	var warned:=false
	var alerted:=false
	var answered:=false
	_mouse(bug,true)
	aim(before)
	check(Input.is_action_pressed("garden_acid"),"mouse right maps to garden_acid")
	for tick in ticks:
		await physics_frame
		if bug.cast>cast:
			casts+=1
		cast=bug.cast
		max_move=maxf(max_move,before.distance_to(bug.body.position))
		from_post=maxf(from_post,bug.post.distance_to(bug.body.position))
		if partner and partner.alert>0:
			alerted=true
			if partner.wind>0 or partner.cast>0:
				answered=true
		if not warned and bug.wind>0.31:
			warned=true
			await snap(label+"_wind")
		if not blocked and game.deflected>last_deflection:
			blocked=true
			await snap(label+"_guard")
		last_deflection=game.deflected
		if bug.life==0:
			break
	_mouse(bug,false)
	print("SHOT ",label," distance=%.2f hp=%d->%d casts=%d max_move=%.2f player_hp=%d->%d"%[distance,prior,bug.life,casts,max_move,hp,game.health])
	return {"move":max_move,"from_post":from_post,"casts":casts,"blocked":blocked,"alerted":alerted,"answered":answered}

func _test()->void:
	game=load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await frames(12)
	game.acid=true
	game.battled=true
	game.skills.core=true
	_stage_zone(0)
	await _stand(zone.ENTRY,275)
	check(zone._to_sprout.ready_to_cross,"walkway to the first sprout is ready")
	await _stand(Vector3(-17.8,0,0),15)
	check(zone.hint(Vector3(-17.8,0,0)).is_empty(),"no instruction on approach")
	check(not zone.sprout.engaged and game.skills.fx.get_child_count()==0,"no staged attack on approach")
	await frames(32)
	check(not zone._buds.any(func(bud): return bud.rooted) and not zone._to_twins.ready_to_cross,"all buds wait for a player cast")
	check(game.find_child("HUD",true,false)._hint().is_empty(),"no pop-up before the first sprout")
	await snap("nursery_arrival")
	game.skills.known=1
	game.skills.equip(1)
	zone._to_twins.activate()
	await frames(230)
	await _stand(Vector3(-28,0,-22.9),38)
	await snap("twins")
	await _stand(Vector3(-7.65,0,-25))
	var result:=await _attack("nursery_spitter",zone.court[1],145,zone.court[0])
	check(result.move>0.65 and result.casts>0,"spitter steps aside and fires under sustained attack")
	check(result.alerted,"nearby bloom is alerted")
	await _stand(Vector3(-48.7,0,-25),35)
	await _stand(Vector3(0,0,-76),40)
	check(zone._tokens[0].visible and not zone._tokens[1].visible,"the arch shows one of two seeds")
	await snap("arch_one")
	_stage_zone(1)
	game.health=game.HEARTS
	var shell=zone.guards[0]
	var initial:int=shell.life
	await _stand(zone.ENTRY,42)
	check(shell.life==initial and not shell.engaged and game.health==4 and game.skills.fx.get_child_count()==0,"quiet approach without a fake shield")
	check(zone.hint(zone.ENTRY).is_empty(),"no combo instructions before first contact")
	await snap("tide_arrival")
	await _stand(Vector3(0,0,4.57),17)
	var origin:Vector3=shell.body.position
	check(shell.wind>0 and shell.runup>0 and game.skills.danger(),"a charge is telegraphed at 5.4 m")
	await snap("tide_lane")
	var wind:float=shell.wind
	paused=true
	await frames(23)
	check(shell.wind==wind and shell.body.position==origin,"pause freezes charge")
	paused=false
	await frames(35)
	await snap("tide_rush")
	await frames(42)
	print("TIDE range5.4 movement=",origin.distance_to(shell.body.position)," hp=",game.health)
	check(origin.distance_to(shell.body.position)>3 and game.health==3,"rush reaches a standing target")
	game._clear()
	check(shell.body.position==origin and not shell.engaged and not shell.rush,"clear restores patrol")
	await _stand(Vector3(0,0,0.82),4)
	var hp:int=game.health
	await frames(166)
	print("TIDE close start=1.65 max_m=",shell.body.position.distance_to(origin)," hp=",game.health," dist_end=",game.player.position.distance_to(origin))
	check(shell.body.position.distance_to(origin)>0.42 and game.health<hp,"close wave followed by repositioning")
	game._clear()
	await _stand(Vector3(0,0,4.57),85)
	var dir:Vector3=shell.dir
	Input.action_press("garden_right")
	await frames(39)
	check(dir.dot(shell.dir)>0.99 and shell.rush>0,"rush stays on the marked lane")
	await frames(12)
	Input.action_release("garden_right")
	await frames(18)
	check(game.health==hp-1 and shell.brace==0 and shell.delay>0,"sidestep avoids locked rush and exposes flank")
	_stage_zone(2)
	game.health=game.HEARTS
	game.skills.known=2
	game.skills.equip(2)
	await _stand(Vector3(7,0,-26),220)
	await _stand(Vector3(17,0,-26))
	await snap("crown_open")
	result=await _attack("crown_shell",zone.patrol[2],200,zone.patrol[3])
	check(result.move>1.0 and result.casts>0,"east guardian leaves post to intercept")
	check(result.alerted and result.answered,"east bloom joins the guardian on the open approach")
	result=await _attack("crown_east",zone.patrol[3],166)
	check(result.blocked and zone.patrol[3].life>0,"east bloom deflects repeated shots from the bridge")
	check(game.health<game.HEARTS and not zone.ridge[1].ready_to_cross,"cannot open the east exit without retaliation")
	game._clear()
	game.health=game.HEARTS
	await _stand(Vector3(-20.4,0,-26),83)
	var bloom=zone.patrol[0]
	check(bloom.wind>0 and bloom.span>5.6 and game.skills.danger(),"west bloom telegraphs a real attack before blocking swap")
	await snap("crown_rift")
	result=await _attack("crown_west",bloom,127)
	check(result.blocked and bloom.life>0 and game.health<game.HEARTS,"standing fire from the west bridge is deflected")
	check(bloom.blocks(-bloom.guard_dir,bloom.post+bloom.guard_dir*7.0) and not bloom.blocks(bloom.guard_dir,bloom.post-bloom.guard_dir*7.0),"directional plates leave back open")
	check(not bloom.blocks(-bloom.guard_dir,bloom.post+bloom.guard_dir*4.9),"close attack bypasses plates")
	await frames(12)
	await snap("crown_shield")
	await _finish()
