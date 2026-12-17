extends "res://tests/return_play.gd"
## Exercise real strikes, bolts and trap damage with the patrols held at
## their posts. The chapter walk separately covers moving targets.
const Hunt = preload("res://scripts/return/hunt.gd")
const Pounce = preload("res://scripts/return/beetle_pounce.gd")
const Route = preload("res://scripts/return/route.gd")
const Menu = preload("res://scripts/return/menu.gd")
const CENTER := Hunt.Pod.CENTER
const DT := 1.0/60

func _test() -> void:
	game = load(Menu.FIRST).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(5)
	game.set_physics_process(false)
	var ch: Hunt = game.chase
	ch.phase = Hunt.Phase.BEYOND
	var grazer := ch.grazer
	game.player.position = Vector3(4.5,0.04,4.3)
	game._dissolve(game.bridge_roots,game.bridge_roots.position)
	check(ch.graze(game,grazer,1.1) and not ch.graze(game,grazer,0.06),"last bite ends after the roots open")
	var bank = game.route._sentry
	bank.body.process_mode = Node.PROCESS_MODE_INHERIT
	game.bugs.append(bank)
	game.grove = game.route._open_props(game,Route.Grove)
	game.grove._open_forks(game)
	game.route.sun = game.route._open_props(game,Route.SunPath)
	var nursery = game.route.open_zone(game,0)
	var tide = game.route.open_zone(game,1)
	ch._fruit(game,game.player.position,DT)
	ch._fruit(game,game.player.position,DT)
	await frames(2)
	var guards := [bank,game.grove.guards[0],game.route.sun.guards[0],nursery.court[1],tide.guards[2]]
	var start := Hunt.BERRIES.size()
	if not check(ch.pods.size()==start+guards.size(),"each later patrol has one planted fruit"):
		await _finish()
		return
	for i in guards.size():
		var at := ch.pods[start+i].position
		var floor_hit: Dictionary = game._ray(at+Vector3.UP*0.3,at-Vector3.UP*0.16,1)
		check(not floor_hit.is_empty() and absf(floor_hit.position.y-at.y)<0.08,"fruit on stone "+str(at))
		check(at.distance_to(guards[i].post)<Hunt.BLAST_RADIUS and game._ray(at+CENTER,guards[i].post+CENTER,1).is_empty(),"guard in clear reach "+str(at))
	var berry := ch.pods[start].position
	game.player.position = berry+Vector3.LEFT*2.0
	game.swipe = Vector3.RIGHT
	check(game._strike(false).is_equal_approx(berry+CENTER) and ch.ripe[start]>0,"aiming at crossing fruit keeps it intact")
	game._strike(true)
	game._strike(true)
	check(ch.ripe[start]==0 and bank.life==bank.max_life-1,"one lash triggers one explosion")
	var grove_berry := ch.pods[start+1].position
	game.player.position = grove_berry+Vector3.RIGHT*3.1
	game._fire(game.player,Vector3.LEFT)
	for i in 16:
		game._projectiles(DT)
	check(game.bolts.is_empty() and ch.ripe[start+1]==0 and guards[1].life==guards[1].max_life-1,"player spit triggers a grove ambush")
	var sun_berry := ch.pods[start+2].position
	var sun_guard = guards[2]
	game._fire(sun_guard.body,sun_guard.post.direction_to(sun_berry))
	for i in 28:
		game._projectiles(DT)
	check(game.bolts.is_empty() and ch.ripe[start+2]==0 and sun_guard.life==sun_guard.max_life-1,"garden guard hits its own fruit")
	var ambush := ch.pods[start+3].position
	var spitter = nursery.court[1]
	game.player.position = spitter.post+spitter.post.direction_to(ambush)*3.9
	spitter.delay = 0.0
	for i in 72:
		Pounce.advance(game,spitter,DT,true)
		if ch.ripe[start+3]==0:
			break
	check(ch.ripe[start+3]==0 and spitter.body.position.distance_to(spitter.post)>0.5,"charge hits fruit in nursery")
	check(spitter.rush==0 and spitter.runup==0 and spitter.stagger>1.4 and not spitter.pounce_next,"interrupted spitter gives a counterattack window")
	check(nursery.court[0].life==nursery.court[0].max_life,"distant sprout unaffected")
	var tide_berry := ch.pods[start+4].position
	game.player.position = tide_berry+Vector3.BACK*2
	game.swipe = Vector3.FORWARD
	var wall := StaticBody3D.new()
	game.add_child(wall)
	wall.position = tide_berry+Vector3.BACK*0.23
	game._hitbox(wall,0.09,1.5)
	await frames(2)
	check(not ch.lash_fruit(game,true).is_finite() and not ch.hit_pod(game,game.player.position+CENTER,tide_berry+CENTER+Vector3.BACK*0.35),"thin wall blocks lash and swept shots")
	wall.queue_free()
	await frames(2)
	tide.guards[1].wind = 0.41
	game._strike(true)
	check(tide.guards[1].wind==0 and tide.guards[1].life==tide.guards[1].max_life-1 and tide.guards[2].life==tide.guards[2].max_life-1,"one trap interrupts both tide guards")
	game._return(false)
	check(ch.ripe[start+4]==0,"fall keeps burst trap spent")
	game._damage(bank,bank.max_life)
	game._return(true)
	check(ch.ripe[start+4]==1 and ch.ripe[start]==0,"defeat replenishes traps only at surviving posts")
	await _finish()
