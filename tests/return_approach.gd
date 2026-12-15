extends SceneTree
## A short approach in both the working tree and the previous Windows pack.
## Leave the family on the first bank and hold forward through the last jump.
var game
var out := ""
var baseline := false
var failed := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg=="--baseline":
			baseline = true
	if out:
		RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ",label)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _capture(label: String) -> void:
	if not out:
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var path := out + ("/old_" if baseline else "/new_") + label + ".png"
	_check(root.get_texture().get_image().save_png(path)==OK, "capture "+label)

func _run() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _frames(8)
	if out:
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.unresizable = true
		root.size = Vector2i(1440,810)
	game.acid = true
	game.battled = true
	var route = game.route
	game.player.position = Vector3(1.95,2.94,-9.02)
	game._camera(2.0)
	await _frames(8)
	var sleeping = route.get("_bank")
	var waiting = route.get("_sentry")
	_check(not game.path and not game.bank_guard and not route.unlocked, "the first arch is not unlocked at the right edge")
	if not baseline:
		_check(sleeping and sleeping.is_visible_in_tree() and not sleeping.can_process() and
			waiting and waiting.body.is_visible_in_tree() and not waiting.body.can_process() and
			not game.bugs.has(waiting), "the far bank already has lilies and an inactive sentry")
	await _capture("bank_side")
	game.player.position = game.HOME + Vector3.UP*0.04
	await _frames(200)
	var bank = game.path
	if not baseline:
		_check(bank==sleeping and bank.can_process() and waiting==game.bank_guard and
			waiting.body.can_process() and game.bugs.count(waiting)==1,"bank wakes once without replacing its occupants")
	game._damage(game.bank_guard,game.bank_guard.life)
	for leaf in bank.lilies:
		leaf.bloom()
	game.player.position = route.BANK+bank.CLEARING
	await _frames(260)
	var bridge = route.bridges[1]
	_check(bank.cleared and bank.steps.min()==bank.BANK and bridge._elapsed<0.0, "cleared bank alone does not open the bridge")
	game.player.position = route.BANK+bank.BUDS[2]+Vector3.UP*0.04
	await _frames(6)
	_check(bridge._elapsed<0.0 and bank.limit==bank.LEAF,"leaf is not the shore")
	Input.action_press("garden_jump")
	await _frames(30)
	Input.action_press("garden_up")
	Input.action_release("garden_jump")
	var landed := -1
	var activated := -1
	var caught := -1
	var seated := -1
	var gap := false
	for tick in 370:
		await physics_frame
		var p: Vector3 = game.player.position
		if landed<0 and game.player.is_on_floor() and p.z<route.BANK.z-9.45:
			landed = tick
			print("LAND ",p," distance to edge ",p.z-bridge.position.z)
		if landed<0:
			continue
		if bridge._elapsed>=0.0 and activated<0:
			activated = tick
		if bridge.ready_to_cross and seated<0:
			seated = tick
		if bank.gathered() and caught<0:
			caught = tick
		if not game.player.is_on_floor():
			gap = true
		if tick-landed in [15,47,82]:
			await _capture("arch_"+str(tick-landed))
		if p.z<route.GLADE.z+7.7 or (baseline and tick-landed>=15):
			Input.action_release("garden_up")
	Input.action_release("garden_up")
	print("Ticks at 60Hz from landing to rise ",activated-landed," to family ",caught-landed," to seated ",seated-landed)
	_check(landed>=0 and activated>=landed and caught>landed and seated>=activated,"measured rise and catch-up")
	if baseline:
		_check(activated>=caught, "previous bridge waits for family")
	else:
		_check(activated==landed and activated<caught,"no waiting for family or additional step")
		_check(not gap and game.falls==0 and route.landed==2,"no stop, jump or unsupported frame on the run into the grove")
	await _frames(190)
	_check(route.hops.is_empty() and bank.gathered() and game.family[2].position.distance_to(route.GLADE+route.SEATS[2])<0.1,"youngest arrives at grove")
	if out:
		await _shores(route)
	if is_instance_valid(game.cavern):
		game.cavern.stop()
		game.cavern.stream = null
	game.queue_free()
	await _frames(12)
	OS.delay_msec(210)
	await _frames(8)
	print("FAILED CHECKS ",failed)
	quit(failed)

func _shores(route) -> void:
	game.set_physics_process(false)
	route.set_process(false)
	route.sun = route._open_props(game,route.SunPath)
	for i in 3:
		for tick in 900:
			route.prepare_next(game,i)
			if route._prepared:
				break
			await process_frame
		var coast = route._pending
		_check(route._prepared and not coast.can_process() and coast.visible!=baseline,"distant shore prepared "+str(i))
		var loc: Vector3 = coast.position+Vector3.BACK*(11.7+8.0 if i==0 else 21.1)
		game.player.position = loc
		game._camera(2.0)
		await _frames(3)
		# The test teleports a hundred metres between samples. Warm the
		# shadow atlas at this camera as it would be on a real approach.
		RenderingServer.render_loop_enabled = true
		for frame in 4:
			await RenderingServer.frame_post_draw
		var tag: String = route.REGIONS[i]
		await _capture(tag+"_approach")
		var pos: Vector3 = game.eye.position
		var zone = route.open_zone(game,i)
		await _capture(tag+"_open")
		_check(game.eye.position==pos and zone==coast and zone.visible, "same camera and ground at activation "+tag)
		game.player.position = loc+Vector3.FORWARD*5.0
		game._camera(2.0)
		await _capture(tag+"_edge")
