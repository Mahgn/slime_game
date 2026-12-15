extends "res://tests/return_play.gd"
## Staged landings. Travel between both banks uses ordinary movement only.
func _test() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(12)
	var route = game.route
	game.acid = true
	game.battled = true
	game.grove = route._open_props(game,route.Grove)
	route.unlocked = 2
	route.landed = 1
	await _cross(1,"grove")
	route.sun = route._open_props(game,route.SunPath)
	route.unlocked = 3
	route.landed = 2
	await _cross(2,"sun")
	for index in 3:
		route.open_zone(game,index)
		route.unlocked = 4+index
		route.landed = route.unlocked-1
		if index>0:
			await _cross(3+index,"reef" if index==1 else "crown")
	var crown = route.zones.back()
	var walk = preload("res://tests/return_crown_walk.gd").new()
	walk.t = self
	walk.zone = crown
	walk.game = game
	walk.start = crown.position
	for n in 2:
		var side := 2*n-1
		var label := "hollow" if n==0 else "summit"
		await _place(crown.position+Vector3(33*side,0.04,-52))
		crown.hidden[n].activate()
		await wait_bridge(crown.hidden[n])
		await snap(label+"_bank")
		for p in [Vector2(37.8,1.6),Vector2(42.4,2.35),Vector2(46,0),Vector2(52,0)]:
			if not await walk._go(p.x*side,-52+p.y*side):
				break
			if p.x<44 or p.x==52:
				await snap(label+str(int(p.x)))
		if n==0:
			await walk.hollow()
		check(game.skills.found==n+1,label+" seed")
	check(game.falls==0,"all routes without falls")
	Input.action_press("garden_right")
	for tick in 170:
		if game.falls: break
		await physics_frame
	Input.action_release("garden_right")
	await frames(12)
	var refuge: Vector3 = crown.position+Vector3(52,0,-52)
	check(game.falls==1 and game.player.position.distance_to(refuge)<0.26 and game.player.is_on_floor(),
			"fall returns to the east garden")
	await _finish()


func _place(at: Vector3) -> void:
	game.checkpoint = at
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.target = at
	await frames(52)


func _cross(index: int,label: String) -> void:
	var link = game.route.bridges[index]
	var a: Vector3 = link.position-link.basis.z*link.ORIGIN_OFFSET
	var b: Vector3 = a-link.basis.z*link.span
	check(is_equal_approx(a.y,game.route.BANK.y) and is_equal_approx(a.y,b.y),label+" banks at ground level")
	a.z += 1.0
	b.z -= 1.0
	await _place(a+Vector3.UP*0.04)
	link.activate()
	await wait_bridge(link)
	await snap(label+"_bank")
	var highest_step := 0.0
	var largest_error := 0.0
	var grounded := true
	for direction in [-1,1]:
		var key_name := "garden_up" if direction<0 else "garden_down"
		var dest := b if direction<0 else a
		var captured := false
		Input.action_press(key_name)
		for tick in 230:
			var p: Vector3 = game.player.position
			if (dest.z-p.z)*direction<0.08: break
			var view: Vector3 = game.eye.position
			await physics_frame
			grounded = grounded and game.player.is_on_floor()
			highest_step = maxf(highest_step,view.distance_to(game.eye.position))
			largest_error = maxf(largest_error,absf(game.player.position.y-a.y))
			if direction<0 and not captured and p.z<(a.z+b.z)*0.5:
				captured = true
				await snap(label+"_mid")
		Input.action_release(key_name)
		await frames(5)
		check(game.player.position.distance_to(dest)<0.14,label+" walked to "+str(dest))
	if index==5:
		for lane in [-0.027,0.12,-0.36,0.4]:
			await _place(Vector3(a.x+lane,a.y+0.04,a.z))
			await move_to("up",b.z-1.25)
			await move_to("down",b.z+4.0)
			await move_to("up",b.z-1.25)
			check(game.player.is_on_floor() and game.falls==0,"turn on bridge, lane "+str(lane))
	print(label," peak camera step=",highest_step," foot offset=",largest_error)
	check(grounded and highest_step<0.40 and largest_error<0.08,label+" smooth traversal")
