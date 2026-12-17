extends Node3D
## A bud stays open only while its mirror feeds it. The last garden splits
## sunlight in two. A lash always turns exactly one dial, including in shadow.
const Prism = preload("res://scripts/return/sun_prism.gd")
const TurnGuide = preload("res://scripts/return/sun_turn_guide.gd")
const AXES := [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
const HEIGHT := Prism.CENTER
# The garden bakes the foot shadows from these same local positions.
const LAYOUTS := [
	{"source": Vector3(-4,0,-1), "emission": 1,
		"mirrors": [Vector3(0,0,-1)], "aim": [0],
		"flowers": [Vector3(4,0,-1)]},
	{"source": Vector3(20,0,3.8), "emission": 1,
		"mirrors": [Vector3(28,0,3.8), Vector3(28,0,-3.6)], "aim": [2,2],
		"flowers": [Vector3(22,0,-3.6)]},
	{"source": Vector3(25,0,-42), "emission": 0, "split": 0,
		"mirrors": [Vector3(25,0,-48), Vector3(19.5,0,-48), Vector3(30.5,0,-48), Vector3(30.5,0,-53.5)],
		"aim": [0,3,2,1],
		"flowers": [Vector3(19.5,0,-53.5), Vector3(26.5,0,-53.5)]}
]

var directions: Array[int] = []
var lit: Array[bool] = []
var complete := false
var mirrors: Array[StaticBody3D] = []
var flowers: Array[StaticBody3D] = []
var source: StaticBody3D
var power: Array[bool] = []
var rays: Array[MeshInstance3D] = []
var _initial: Array[int] = []
var guide: TurnGuide
var _settle := 0.0
var _split := -1
var _emission: int
var _age := 0.0

func build(game,index: int,pace := Callable()) -> void:
	var layout: Dictionary = LAYOUTS[index]
	_emission = layout.emission
	_split = layout.get("split",-1)
	source = _piece(game, "source", layout.source,_split>=0)
	_initial.assign(layout.aim)
	directions.assign(layout.aim)
	for i in layout.mirrors.size():
		if pace.is_valid():
			await pace.call()
		mirrors.append(_piece(game, "mirror", layout.mirrors[i], i==_split))
		power.append(false)
	guide = TurnGuide.new()
	add_child(guide)
	for at in layout.flowers:
		if pace.is_valid():
			await pace.call()
		flowers.append(_piece(game, "target", at))
		lit.append(false)
	if pace.is_valid():
		await pace.call()
	for i in mirrors.size()+1+int(_split>=0):
		_make_ray()
	_trace(game)
	advance(0.0)

func _piece(game,kind: String,at: Vector3,split := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 4
	add_child(body)
	var prism := Prism.new()
	body.add_child(prism)
	prism.build(kind,split)
	game._hitbox(body,0.64,1.98)
	return body

func _make_ray() -> void:
	var ray := MeshInstance3D.new()
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2(0.64, 1.0)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/return/sun_ray.gdshader")
	ray.mesh = ribbon
	ray.material_override = glow
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.extra_cull_margin = 0.32
	add_child(ray)
	rays.append(ray)

func _light_segment(ray: MeshInstance3D, origin: StaticBody3D, end: StaticBody3D,
		axis: Vector3, span: float) -> void:
	# Stop just inside the receiving socket. A free beam fades out in open air.
	var inset := Prism.SUN_RADIUS if origin == source else Prism.SOCKET_RADIUS
	var tip := 0.0
	if end == source:
		tip = Prism.SUN_RADIUS
	elif end != null:
		tip = Prism.SOCKET_RADIUS if mirrors.has(end) else Prism.BUD_RADIUS
	var length := span - inset - tip
	ray.position = origin.position + HEIGHT + axis * (inset + length * 0.5)
	ray.basis = Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(1, length, 1))
	var glow := ray.material_override as ShaderMaterial
	glow.set_shader_parameter("span", length)
	glow.set_shader_parameter("open_end", end == null)
	glow.set_shader_parameter("age", _age)
	ray.show()

func _trace(game) -> void:
	power.fill(false)
	for ray in rays:
		ray.hide()
	var before := lit.duplicate()
	lit.fill(false)
	var used := _follow(source,null,_emission,0)
	if _split>=0 and power[_split]:
		_follow(mirrors[_split],source,(directions[_split]+2)%4,used)
	complete = not lit.has(false)
	for i in flowers.size():
		if lit[i] and not before[i]:
			game.music.bloom(i+1)
			game.fx.burst(flowers[i].global_position+HEIGHT,game.WARM,1.18)

func _receiver(from: StaticBody3D,axis: Vector3) -> StaticBody3D:
	var end: StaticBody3D
	var span := INF
	for candidate: StaticBody3D in mirrors+flowers+[source]:
		var v := candidate.position-from.position
		if v.dot(axis)>0 and v.cross(axis).is_zero_approx() and v.length()<span:
			span = v.length()
			end = candidate
	return end

func _follow(from: StaticBody3D,previous: StaticBody3D,direction: int,used: int) -> int:
	while used<rays.size():
		var axis: Vector3 = AXES[direction]
		var end := _receiver(from,axis)
		if end!=null and end==previous:
			# A reflection straight back follows the already lit segment.
			break
		var span := from.position.distance_to(end.position) if end else 2.85
		_light_segment(rays[used], from, end, axis, span)
		used += 1
		if end==null or end==source:
			break
		var flower := flowers.find(end)
		if flower>=0:
			lit[flower] = true
			break
		var i := mirrors.find(end)
		if power[i]:
			break
		power[i] = true
		previous = from
		from = end
		direction = directions[i]
	return used

func advance(dt: float) -> void:
	_age += dt
	_settle = maxf(0.0,_settle-dt)
	source.get_child(0).pose(dt,_emission,true,complete,can_reset())
	for i in mirrors.size():
		mirrors[i].get_child(0).pose(dt,directions[i],power[i],complete)
	for i in flowers.size():
		flowers[i].get_child(0).pose(dt,0,lit[i],lit[i])
	for ray in rays:
		if ray.visible:
			(ray.material_override as ShaderMaterial).set_shader_parameter("age", _age)

func turn(game,i: int) -> void:
	if complete:
		return
	directions[i] = (directions[i]+1)%4
	guide.hide()
	_settle = 0.36
	game._sound("change",-2)
	_trace(game)

func can_reset() -> bool:
	return _split>=0 and not complete and directions!=_initial

func _target(game,aim: Vector3) -> int:
	var best := -1
	var score := 0.64
	for i in mirrors.size():
		var v: Vector3 = mirrors[i].global_position-game.player.position
		var dot: float = v.slide(Vector3.UP).normalized().dot(aim)
		if absf(v.y)<1.32 and v.length()<game.REACH+0.46 and dot>score:
			best = i
			score = dot
	return best

func preview(game) -> void:
	# Use the lash cone for selection and the optical path for prediction.
	# Rebuild only as the target changes. While the needle moves, let the
	# player see the result before offering another quarter turn.
	if complete or _settle>0.0:
		guide.hide()
		return
	var i := _target(game,game.swipe if game.impact>0.0 else game.facing)
	if i<0:
		guide.hide()
		return
	var mirror := mirrors[i]
	var next := (directions[i]+1)%4
	if guide.mirror!=i or guide.direction!=next:
		var axis: Vector3 = AXES[next]
		guide.position = mirror.position+HEIGHT
		guide.draw_turn(i,next,_receiver(mirror,axis),i==_split,_receiver(mirror,-axis) if i==_split else null)
	guide.show()

func strike(game,connect_now: bool) -> Vector3:
	if complete:
		return Vector3.INF
	var best := _target(game,game.swipe)
	if best<0:
		# A deliberate lash at the sun resets only this garden. Never
		# steal a swing from a dial or erase progress after a fall.
		var offset: Vector3 = source.global_position-game.player.position
		if not can_reset() or absf(offset.y)>=1.32 or offset.length()>=game.REACH+0.46 \
				or offset.slide(Vector3.UP).normalized().dot(game.swipe)<0.975:
			return Vector3.INF
		var sun_point: Vector3 = source.global_position+HEIGHT-game.swipe*0.4
		if connect_now:
			directions.assign(_initial)
			guide.hide()
			_settle = 0.36
			game._sound("change",-2)
			game.fx.burst(sun_point,game.WARM,1.0)
			game.slime.tug(game.swipe,true)
			_trace(game)
		return sun_point
	var point: Vector3 = mirrors[best].global_position+HEIGHT-game.swipe*0.4
	if connect_now:
		turn(game,best)
		game.slime.tug(game.swipe,true)
		game.fx.hit(point,game.swipe,true)
	return point
