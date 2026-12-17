extends Control
## Interface is drawn in viewport coordinates and shows just one contextual action.
const TITLE := preload("res://assets/ash-vault/CormorantGaramond.ttf")
const INK := Color("0d1926")
const PAPER := Color("fff5d9")
const GOLD := Color("f5cd80")
const ACID := Color("d8ff73")
const DEW := preload("res://shaders/return/dew.gdshader")
const Menu := preload("res://scripts/return/menu.gd")
const SEED_ICON := Vector2(240,37) # dew.gdshader, relative to the first drop
const FLIGHT_TIME := 0.72
const BLOOM_TIME := 0.36

class SeedFlight:
	var origin: Vector2
	var elapsed := 0.0

var _flights: Array[SeedFlight] = []
var _bloom := 0.0
var dew := ColorRect.new()
var dew_material := ShaderMaterial.new()
var menu: Menu
var game
var ui := ThemeDB.fallback_font
var paused := false
var previous_mouse: int
var previous_hint := ""
var _deadlines := {}
var reveal := 0.0

func build(owner_game: Node3D) -> void:
	game = owner_game
	game.skills.harvested.connect(_take_seed)
	dew_material.shader = DEW
	dew.material = dew_material
	dew.name = "Dew"
	dew.size = Vector2(260,62)
	dew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew.show_behind_parent = true
	dew.hide()
	add_child(dew)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _exit_tree() -> void:
	Input.mouse_mode = previous_mouse

func _input(event: InputEvent) -> void:
	if game==null or paused or not event.is_pressed() or event.is_echo():
		return
	var restart := event.is_action_pressed("garden_reset")
	if not restart and not event.is_action_pressed("garden_pause"):
		return
	get_viewport().set_input_as_handled()
	if game.won:
		get_tree().call_deferred("change_scene_to_file",game.scene_file_path if restart else Menu.TITLE)
		return
	paused = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.charge = 0.0
	game.jump_buffer = 0.0
	menu = Menu.new()
	menu.in_game = true
	menu.restart_from_play = restart
	if game.route:
		for zone in game.route.zones:
			var found := 0
			for seed in zone.seeds:
				if not seed.visible:
					found += 1
			menu.seed_counts.append(found)
	menu.resumed.connect(_resume,CONNECT_ONE_SHOT)
	add_child(menu)

func _resume() -> void:
	# A moving platform may have a pending physics sync from before pause.
	# Avoid reactivating the world midway through a physics tick.
	if Engine.is_in_physics_frame():
		await get_tree().process_frame
	remove_child(menu)
	menu.queue_free()
	menu = null
	paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	game.wait_for_jump_release = Input.is_action_pressed("garden_jump") or Input.is_action_just_released("garden_jump")

func _process(dt: float) -> void:
	if game==null:
		return
	dew.visible = game.battled and not paused and not game.won
	if dew.visible:
		if not get_tree().paused:
			_advance_seeds(dt)
		_update_dew()
	if not paused:
		reveal = minf(reveal+dt*6,1.)
	queue_redraw()

func _letters(s: String,center: Vector2,font: Font,px: int,c: Color,stroke := 0) -> void:
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var at := (center+Vector2(-w*0.5,(font.get_ascent(px)-font.get_descent(px))*0.5)).round()
	if stroke>0:
		draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,stroke,Color(INK,0.65*c.a))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _update_dew() -> void:
	var s = game.skills
	dew_material.set_shader_parameter("life",float(game.health))
	dew_material.set_shader_parameter("hurt",game.hurt)
	dew_material.set_shader_parameter("phase",game.time)
	dew_material.set_shader_parameter("acid",1.0-game.shot_cd/game.SHOT_COOLDOWN if game.acid else -1.0)
	dew_material.set_shader_parameter("echo",s.active if s.core else -1)
	# Show the empty counter on the first flight. The sixth leaf only opens on arrival.
	dew_material.set_shader_parameter("seeds",maxi(1,_seed_count()) if s.core and s.found else 0)
	dew_material.set_shader_parameter("casting",s.guard>0 or s.winding>0)
	if s.active:
		dew_material.set_shader_parameter("readiness",1.0-s.cooldowns[s.active]/s.DELAYS[s.active])

func _diamond(p: Vector2,r: float,c: Color,aspect := 1.0) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*aspect,p+Vector2.DOWN*r,p+Vector2.LEFT*r*aspect]),c)

func _take_seed(at: Vector3) -> void:
	var flight := SeedFlight.new()
	flight.origin = game.eye.unproject_position(at)/size
	_flights.append(flight)

func _seed_count() -> int:
	if game.won and game.sowing:
		return game.sowing.remaining()
	# Progress and healing are immediate. Only the displayed number waits.
	return game.skills.found-_flights.size()

func _advance_seeds(dt: float) -> void:
	_bloom = maxf(0.0,_bloom-dt)
	for i in range(_flights.size()-1,-1,-1):
		var flight := _flights[i]
		flight.elapsed += dt
		if flight.elapsed>=FLIGHT_TIME:
			_flights.remove_at(i)
			_bloom = BLOOM_TIME

func _seed_path(site: Vector2,t: float,sowing: bool) -> Vector2:
	if sowing:
		# Fan out on either side of the family, then curve in towards the soil.
		var side := signf(site.x-size.x*0.5)
		var leave := SEED_ICON+Vector2((site.x-SEED_ICON.x)*0.13,site.y*0.36)
		var turn := site+Vector2(side*size.x*0.15,-site.y*0.46)
		return SEED_ICON.bezier_interpolate(leave,turn,site,lerpf(t,smoothstep(0.0,1.0,t),0.36))
	var lift := minf(186.0,site.y*0.68)
	# Come in from below, leaving the number to the right unobscured.
	var approach := SEED_ICON+Vector2(12.0,lift*0.59)
	return site.bezier_interpolate(site+Vector2(34,-lift),approach,SEED_ICON,t*t*(2.0-t))

func _seed_glow(p: Vector2,r: float,strength: float) -> void:
	for i in 16:
		var k := i/16.0
		draw_circle(p,r*(0.78+k*2.35),Color("ffb448",strength*(1.0-k)*0.1),true,-1,true)

func _draw_flight(site: Vector2,t: float,sowing := false) -> void:
	var p := _seed_path(site,t,sowing)
	var r := 7.0+6.0*sin(PI*t) if sowing else lerpf(16.0,7.0,t)
	# Follow the same curve as the seed, so the tail also tapers in a slow frame.
	var trail := PackedVector2Array()
	var glow := PackedColorArray()
	var core := PackedColorArray()
	var opacity := smoothstep(0.05,0.26,t)*(1.0-smoothstep(0.85,1.0,t))
	for i in 16:
		var k := i/15.0
		var q := _seed_path(site,t-k*minf(0.18,t),sowing)
		var fade := opacity*(1.0-k)
		trail.append(q)
		glow.append(Color("ffb448",0.38*fade))
		core.append(Color(PAPER,0.83*fade))
		if i%5==3:
			_diamond(q+Vector2(sin(i)*14,cos(i)*13),2.6-k,Color(PAPER,opacity),0.64)
	if opacity>0.0:
		draw_polyline_colors(trail,glow,r*0.92,true)
		draw_polyline_colors(trail,core,r*0.28,true)
	_seed_glow(p,r,0.84)
	_grain(p,r,0.38-0.8*t if sowing else 0.38*t)

func _grain(p: Vector2,r: float,angle: float) -> void:
	draw_set_transform(p,angle,Vector2(r,r*1.28))
	var outline := PackedVector2Array([Vector2(0,-1),Vector2(.74,-.35),Vector2(.92,.24),
			Vector2(.56,.82),Vector2(-.18,1),Vector2(-.86,.52),Vector2(-.79,-.26)])
	draw_polygon(outline,PackedColorArray([PAPER,GOLD,Color("ffbc39"),Color("fa8527"),
			Color("ffbb39"),GOLD,PAPER]))
	draw_polyline(outline+PackedVector2Array([outline[0]]),PAPER,0.10,true)
	_diamond(Vector2(-.32,-.24),.46,PAPER,.4)
	draw_set_transform(Vector2.ZERO)

func _seed_pulse(at: Vector2,pulse: float) -> void:
	# Don't triangulate diamonds after they have shrunk below a pixel.
	if pulse>0.08:
		_seed_glow(at,8.0+5.0*(1.0-pulse),0.6*pulse)
		for i in 5:
			var ray := Vector2.UP.rotated(i*TAU/5.0)
			_diamond(at+ray*(11+10*(1.0-pulse)),3.6*pulse,Color(PAPER,pulse),0.64)

func _draw_seeds() -> void:
	for flight in _flights:
		_draw_flight(flight.origin*size,flight.elapsed/FLIGHT_TIME)
	var pulse := _bloom/BLOOM_TIME
	_seed_pulse(SEED_ICON,pulse)
	_letters("%d/6"%_seed_count(),Vector2(266,37-2*pulse),ui,16+roundi(3*pulse),PAPER.lerp(GOLD,pulse),3)

func _draw_sowing() -> void:
	var garden = game.sowing
	var last: float = garden.since_launch(game.skills.found-1)
	if last>=garden.FLIGHT+BLOOM_TIME:
		return
	var pulse := 0.0
	for i in game.skills.found:
		var elapsed: float = garden.since_launch(i)
		if elapsed<0.0 or elapsed>=garden.FLIGHT+BLOOM_TIME:
			continue
		# The camera is still settling. Reproject even after impact.
		var at: Vector2 = game.eye.unproject_position(garden.soil(i))
		if elapsed<garden.FLIGHT:
			pulse = maxf(pulse,1.0-smoothstep(0.0,0.19,elapsed))
			_draw_flight(at,elapsed/garden.FLIGHT,true)
		else:
			_seed_pulse(at,1.0-(elapsed-garden.FLIGHT)/BLOOM_TIME)
	var fade := 1.0-smoothstep(0.14,0.50,last)
	if fade>0.0:
		_seed_glow(SEED_ICON,8.0+3.0*pulse,pulse)
		_grain(SEED_ICON,(7.0+1.5*pulse)*fade,0.38)
		_letters("%d/6"%_seed_count(),Vector2(266,37-2*pulse),ui,16,Color(PAPER.lerp(GOLD,pulse),fade),3)

# Teach each action once. Pulling fruit and absorbing prey share E.
func _offer(key: String,label: String) -> Array:
	if not _deadlines.has(label):
		_deadlines[label] = game.time+3.4
	return [key,label] if game.time<_deadlines[label] else []

func _hint() -> Array:
	if game.fall>0 or game.sip>0:
		return []
	if game.awaiting_reunion():
		return ["E","Завершить главу"]
	if not game.preferences.show_hints:
		return []
	if game.chase and (game.chase.ending.available(game) or game.chase.ending.can_taste(game)):
		return ["E","Удерживать"]
	var p: Vector3 = game.player.position
	if game.chase and game.chase.cinematic():
		return []
	if game.chase and game.chase.resting:
		if game.chase.explored_bank:
			return _offer("ЛКМ","Удар хлыстом")
		return ["WASD","Движение"]
	if game.player.is_on_floor():
		if game.route and game.route.unlocked>0:
			var action: Array = game.route.hint(game)
			if not action.is_empty():
				return action
		for bug in game.bugs:
			if bug.life or bug.eaten or (bug.kind and not game.skills.core):
				continue
			if p.distance_to(bug.body.position)<=2.36 and game._ray(p+game.OFFSET,bug.body.position+game.OFFSET,1).is_empty():
				if game.chase and bug==game.chase.hunter:
					return ["E","Удерживать"] if game.chase.close_age>=0.76 else []
				return _offer("E","Удерживать для поглощения")
	if not game.route:
		return []
	var skills = game.skills
	var elapsed: float = game.time-skills.learned_at
	if elapsed<2.8 and not skills.pending:
		if skills.known==0:
			return [] if game.chase else _offer("ПКМ","Плевок")
		return ["Q",skills.NAMES[skills.active]]
	if elapsed<6.0 and skills.known==2 and not skills.danger():
		return _offer("Tab","Сменить приём вне боя")
	if game.route.unlocked==0:
		if not game.moving:
			return _offer("WASD","Движение")
		if game.chase and game.chase.above():
			if p.x> -36.8 and p.x< -32.3:
				return _offer("Пробел","Зажать и отпустить для прыжка")
			if game.chase.meals<2:
				return _offer("E","Притянуть плод")
			return []
		if game.chase and game.chase.controls(game.chase.hunter) and not game.chase.above():
			return _offer("ЛКМ","Удар хлыстом")
		if game.chase and game.acid and p.x< -6.8 and not is_instance_valid(game.chase.roots):
			return _offer("Пробел","Зажать и отпустить для прыжка")
		if not game.bridge_roots and not game.acid and game.bugs[0].life>0 and p.x>5.25:
			return _offer("ЛКМ","Удар хлыстом")
		if game.acid and game.gates.is_empty() and not game.jump_strength and p.x>7.5:
			return _offer("Пробел","Зажать и отпустить для прыжка")
	return []

func _prompt(items: Array) -> void:
	if items.is_empty():
		previous_hint = ""
		return
	var key: String = items[0]
	var label: String = items[1]
	if previous_hint!=label:
		reveal = 0.0
		previous_hint = label
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK,0.89*reveal)
	box.set_corner_radius_all(22)
	var a := ui.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var b := ui.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	var gap := 27.0 if a>0 else 0.0
	var w := a+b+gap+46.
	var p := Vector2(size.x/2,size.y-52.+7.*(1.-reveal))
	draw_style_box(box,Rect2(p-Vector2(w/2,23.),Vector2(w,46.)))
	if a>0:
		_letters(key,p-Vector2((b+gap)*0.5,0),ui,16,Color(GOLD,reveal))
		var separator := p+Vector2((a-b)*0.5,0)
		draw_line(separator+Vector2.UP*8,separator+Vector2.DOWN*8,Color(GOLD,0.38*reveal),1.)
	_letters(label,p+Vector2((a+gap)*0.5,0),ui,18,Color(PAPER,reveal))

func _meter(center: Vector2,n: float,c: Color,r: float) -> void:
	draw_arc(center,r,-PI*0.5,1.5*PI,48,Color(INK,0.78),5.0,true)
	draw_arc(center,r,-PI*0.5,(maxf(n,0.001)*2.-0.5)*PI,48,c,2.4,true)

func _health(point: Vector3,life: int,spacing: float,total := 3) -> void:
	var center: Vector2 = game.eye.unproject_position(point)
	for i in total:
		var pos := center+Vector2((i-(total-1)*0.5)*spacing,0)
		_diamond(pos,spacing*0.5,INK)
		if i<life:
			_diamond(pos,spacing*0.5-1.8,GOLD)

func _draw() -> void:
	if game==null:
		return
	var mid := size*0.5
	if paused or (game.chase and game.chase.cinematic()):
		return
	if game.won:
		var elapsed: float = game.finish
		if game.sowing:
			_draw_sowing()
			elapsed = game.sowing.since_launch(game.skills.found-1)
		var t := smoothstep(0.52,1.44,elapsed)
		var title := "Сад рассвета" if game.skills.found==6 else "Сад ожил"
		_letters("Снова цел" if game.hunt else title,Vector2(mid.x,84-9*t),TITLE,64,Color(PAPER,t),5)
		if elapsed>=1.7:
			_prompt(["","R    Сыграть ещё раз       Esc    Главное меню"])
		return
	if game.hurt>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.76,0.08,0.11,game.hurt*0.16))
	if game.fall>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.79*game.fall))
	if game.battled:
		if game.preferences.show_hints:
			if game.acid:
				var echo: float = game.chase.venom.pulse if game.chase else 0.0
				_letters("ПКМ",Vector2(155,60),ui,13,PAPER.lerp(Color("d2ff48"),echo),3)
			if game.skills.core and game.skills.active:
				_letters("Q",Vector2(197,60),ui,13,PAPER,3)
		if game.skills.core and game.skills.found:
			_draw_seeds()
		if game.heart and game.heart.life>0 and game.player.position.distance_to(game.heart.position)<10.5:
			_health(game.heart.position+Vector3.UP*3.12,game.heart.life,15.0)
	for bug in game.bugs:
		if not bug.eaten and bug.life>0 and bug.life<(5 if bug.kind==2 else 3) and game.player.position.distance_to(bug.body.position)<11.0:
			_health(bug.body.position+Vector3.UP*1.76,bug.life,11.0,5 if bug.kind==2 else 3)
	# Follow the crown as it compresses. The sprout stays upright while feeding.
	var height := 1.94 if game.sip > 0 else lerpf(1.87, 1.54, game.charge)
	var meter_at: Vector2 = game.eye.unproject_position(game.player.position+Vector3.UP*height*game.slime.scale.y)
	if game.sip>0:
		_meter(meter_at,game.sip,ACID,13)
	elif game.charge>0.0:
		_meter(meter_at,game.charge,GOLD if game.charge>=1 else PAPER,11)
	_prompt(_hint())
	if game.mouse_active:
		var c: Vector2 = game.cursor
		draw_circle(c,4.2,INK)
		draw_circle(c,2.4,PAPER)
		for dir in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
			draw_line(c+dir*6,c+dir*10,INK,3.,true)
			draw_line(c+dir*6,c+dir*10,PAPER,1.5,true)
