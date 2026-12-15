extends "res://tests/return_heart.gd"
## Isolate the last volley. The attack and movement run through normal physics.

func _wait_bolt(n: int) -> bool:
	for i in 100:
		if heart.bolts_left==n and heart.mark.visible:
			return true
		await physics_frame
	return check(false,"no warning for "+str(n))

func _near(spot: Vector3) -> bool:
	var p: Vector3 = game.player.position-heart.position
	return (p-spot).slide(Vector3.UP).length()<heart.STORM_RADIUS

func play() -> void:
	heart = game.heart
	await frames(60)
	await walk("up",39)
	heart.life = 1
	heart.retry(false)
	await click(MOUSE_BUTTON_RIGHT)
	if not await _wait_bolt(3):
		return
	await walk("left",27)
	if not await _wait_bolt(2):
		return
	check(game.health==4,"evaded first strike")
	await walk("right",27)
	check(heart.echo_mark.visible and _near(heart.echo_mark.position)
			and not _near(heart.mark.position) and heart.threatened,
			"backtracking into the previous circle is risky even outside the current one")
	if not await _wait_bolt(1):
		return
	check(game.health==3,"previous mark deals a hit")
	await walk("left",14)
	print("Overlap ",game.player.position-heart.position," ",heart.mark.position," ",heart.echo_mark.position)
	check(heart.echo_mark.visible and _near(heart.mark.position) and _near(heart.echo_mark.position),
			"standing inside both circles")
	await frames(42)
	check(game.health==2 and heart.bolts_left==0 and not heart.echo_mark.visible,
			"two bolts spend just one heart and leave no extra circle")
