extends RefCounted
var t
var game
var zone
var start: Vector3

func _go(x: float,z: float,y := 0.0) -> bool:
	var goal := start+Vector3(x,y,z)
	var keys := ["garden_right","garden_left","garden_down","garden_up"]
	for i in 900:
		var v: Vector3 = goal-game.player.position
		var active := [v.x>0.12,v.x< -0.12,v.z>0.12,v.z< -0.12]
		for k in 4:
			if active[k] and not Input.is_action_pressed(keys[k]):
				Input.action_press(keys[k])
			elif not active[k] and Input.is_action_pressed(keys[k]):
				Input.action_release(keys[k])
		if not true in active or game.falls>0:
			break
		await t.frames(1)
	for action in keys:
		Input.action_release(action)
	await t.frames(5)
	var at: Vector3 = game.player.position-start
	return t.check(game.falls==0 and at.distance_to(Vector3(x,y,z))<0.24,
		"walk to (%s,%s) reached %s"%[x,z,at])


func _sip() -> void:
	Input.action_press("garden_absorb")
	await t.frames(45)
	Input.action_release("garden_absorb")
	await t.frames(2)


func _acid(local: Vector3) -> void:
	for i in 60:
		if game.shot_cd<=0: break
		await t.frames(1)
	await t.shoot(start+local)
	await t.frames(21)


func _spikes(local: Vector3,label := "",dodge := false) -> void:
	for i in 140:
		if game.skills.cooldowns[1]<=0: break
		await t.frames(1)
	t.aim(start+local)
	await t.frames(2)
	Input.action_press("garden_skill")
	await t.frames(2)
	Input.action_release("garden_skill")
	if dodge:
		Input.action_press("garden_right")
	await t.frames(22)
	if dodge:
		Input.action_release("garden_right")
	if label!="":
		await t.snap(label)
	await t.frames(4)


func _defeat(guard) -> bool:
	for i in 8:
		if guard.life==0: break
		if guard.kind==2 and game.player.position.distance_to(guard.body.position)<game.REACH:
			t.aim(guard.body.position)
			Input.action_press("garden_whip")
			await t.frames(3)
			Input.action_release("garden_whip")
			await t.frames(26)
			continue
		for j in 60:
			if game.shot_cd<=0: break
			await t.frames(1)
		await _acid(guard.body.position-start)
		await t.frames(11)
	return t.check(guard.life==0,"defeated guard")
