extends "res://tests/return_play.gd"
## Same view of a socket before the two wings reconnect, during the
## warning, and after the player catches a bolt and steps away.

func _stage(index: int):
	var zone = game.route.open_zone(game,index)
	game.route.unlocked = 4+index
	game.route.landed = 4+index
	return zone

func _stand(point: Vector3, ticks := 28) -> void:
	game.player.position = point+Vector3.UP*0.04
	game.target = game.player.position
	game.player.velocity = Vector3.ZERO
	await frames(ticks)
	check(game.player.is_on_floor(),"level paving at "+str(point))

func _detail(label: String) -> void:
	var size: float = game.eye.size
	game.eye.size = 4.8
	await snap(label)
	game.eye.size = size

func _closed(fan: MeshInstance3D) -> bool:
	var vertices := fan.mesh.get_faces()
	var edges := {}
	for t in range(0,vertices.size(),3):
		for i in 3:
			var a := vertices[t+i]
			var b := vertices[t+(i+1)%3]
			var edge := [a,b] if a<b else [b,a]
			edges[edge] = edges.get(edge,0)+1
	return not edges.is_empty() and edges.values().all(func(n): return n==2)

func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	game.acid = true
	game.battled = true
	game.skills.core = true
	game.skills.known = 2
	game.skills.equip(2)
	var nursery = _stage(0)
	var pair = nursery._pair
	await _stand(nursery.position+Vector3(-25,0,-22.3))
	check(_closed(pair[0]._purple) and _closed(pair[0]._jade) and _closed(nursery._heart._amber),
		"all facets close at the roots")
	await snap("amethyst")
	nursery.spikes(Vector3(-27,0,-25),Vector3.RIGHT)
	await frames(60)
	check(pair[0]._jade.visible and pair[1]._jade.visible,"both fans unfold")
	await snap("jade")
	await _stand(nursery.position+Vector3(-25,0,-23.9))
	await snap("jade_near")
	await _detail("jade_detail")
	var tide = _stage(1)
	await _stand(tide.position+Vector3(-28,0,-17.8))
	await snap("reef")
	var crown = _stage(2)
	var center: Vector3 = crown.position+crown.HUB
	var view := center+Vector3(-2,0,1.3)
	await _stand(view)
	var seal: ShaderMaterial = crown._seals[3]
	check(not crown._live(3) and not crown.circles[3].visible and not seal.get_shader_parameter("live"),"unpowered hub is quiet")
	await snap("asleep")
	crown.circuit = [true,true]
	await frames(18)
	check(crown._live(3) and crown.circles[3].visible and seal.get_shader_parameter("live"),"both wings wake the hub")
	await snap("ready")
	await _detail("ready_detail")
	await _stand(center,16)
	check(crown.focus==3 and crown.circles[3].scale.x<1.0 and seal.get_shader_parameter("warning")>0.0,"warning contracts towards the player")
	await snap("warning")
	Input.action_press("garden_skill")
	await frames(3)
	Input.action_release("garden_skill")
	await frames(48)
	check(crown.charged[3] and not crown.circles[3].visible,"shield catches bolt and ends warning")
	await snap("caught")
	await _stand(view,64)
	check(not crown._live(3) and not crown.bolt.visible,"spent socket stays charged after afterglow")
	check(seal.get_shader_parameter("caught") and not seal.get_shader_parameter("live")
		and seal.get_shader_parameter("warning")==0.0,"the charged inlay has no warning")
	await snap("charged")
	await _detail("charged_detail")
	await _finish()
