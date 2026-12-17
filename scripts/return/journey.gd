extends Node3D
## A single Thunderflower seen through breaks in the clouds. Its young
## plants keep the progress of the actual bells and gardens, even on return.
const Dawn = preload("res://scripts/return/dawn_garden.gd")
const Pollen = preload("res://scripts/return/pollen.gd")
const WINDOWS := [36.4,130.0,230.0,330.0]
const COLORS := [Color("ffb540"),Color("ff86ba"),Color("87eaff")]
const Bolt = preload("res://scripts/return/lightning.gd")
var sky: Node3D
var bolt: Bolt
var _petals := ShaderMaterial.new()
var _sight := -1
var _send := -1.0
var _sent := 0
var _start := Vector3.ZERO
var _lights: Array[Pollen] = []
var plants: Array[Dawn.Sprig] = []
var growth := PackedFloat32Array()


func _build_signal(game,petals: ArrayMesh) -> void:
	sky = Node3D.new()
	bolt = Bolt.new()
	add_child(sky)
	sky.hide()
	var bud := MeshInstance3D.new()
	bud.mesh = petals
	bud.rotation.x = 0.28
	bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petals.shader = Dawn.Petals
	_petals.set_shader_parameter("opened",0.26)
	_petals.set_shader_parameter("wilt",0.32)
	bud.material_override = _petals
	sky.add_child(bud)
	sky.add_child(_crag())
	sky.add_child(bolt)
	bolt.position = Vector3.UP*0.59
	bolt.pool.hide()
	bolt.light.hide()
	for color in COLORS:
		var light := Pollen.new()
		add_child(light)
		light.build(game,color)
		_lights.append(light)


func build(game) -> void:
	var route = game.route
	var form: ArrayMesh = route.opening.petals if route.opening else Dawn.petal_form()
	var leaves: StandardMaterial3D = route.opening.leaves if route.opening else Dawn.foliage()
	if not game.hunt:
		_build_signal(game,form)
	var sites: Array[Vector3] = [
		route.GLADE+Vector3(-3.45,0,-4.5),route.GLADE+Vector3(3.45,0,-4.5),
		route.SUN+Vector3(2.8,0,-51.5)
	]
	for i in route.REGIONS.size():
		sites.append(route.ECHO+Vector3(-3.25 if i%2==0 else 3.25,0,-79.8-100.0*i))
	for side in [-1,1]:
		sites.append(route.COURT+Vector3(side*3.35,0,2.85))
	for site in sites:
		var sprig := Dawn.Sprig.new()
		add_child(sprig)
		var variant := 4+plants.size()%2
		sprig.grow(game,form,leaves,variant)
		sprig.position = site
		sprig.revive(variant,1.34,0.0,1.0)
		sprig.hide()
		plants.append(sprig)
		growth.append(0.0)


func _restored(game,i: int) -> bool:
	if i<2:
		return game.grove and game.grove.tuned[i+1]
	if i==2:
		return game.route.sun and game.route.sun.complete
	if i<6:
		return game.route.zones.size()>i-3 and game.route.zones[i-3].complete
	return game.heart and game.heart.life==0


func advance(game,dt: float) -> void:
	if game.route.unlocked<2:
		return
	var p: Vector3 = game.player.position
	for i in plants.size():
		var sprig := plants[i]
		var distance := p.distance_squared_to(sprig.position)
		var nearby: bool = distance<28.0*28.0 and game.route.unlocked>=clampi(i+1,2,7)
		if sprig.visible!=nearby:
			sprig.visible = nearby
		if not nearby or growth[i]>=1.0 or not _restored(game,i):
			continue
		if growth[i]==0.0 and distance>10.5*10.5:
			continue
		var amount := minf(1.0,growth[i]+dt*0.82)
		if growth[i]<0.46 and amount>=0.46:
			game.fx.burst(sprig.head.global_position,game.WARM,0.7)
		growth[i] = amount
		sprig.revive(4+i%2,1.34,smoothstep(0.22,1.0,amount),1.0-smoothstep(0.0,0.75,amount))
	if not sky:
		return
	if game.heart and game.heart.life==0:
		_heal(game)
	elif _sight>=0:
		_signal(game,dt)


func _signal(game,dt: float) -> void:
	# The light freed at home recognises the source of the storm. Later
	# echoes leave from the flowers the family has just brought back.
	var near_exit: bool = absf(game.player.position.z+WINDOWS[_sight]-4.0)<3.7 and absf(game.player.position.x-game.route.GLADE.x)<5.9
	if not (_sent & (1<<_sight)) and near_exit and game.route.unlocked>=_sight+2:
		if _sight==0 or growth[_sight+1]>=0.46:
			_start = game.slime.flower_point() if _sight==0 else plants[_sight+1].head.global_position
			_sent |= 1<<_sight
			_send = 0.0
			game.fx.burst(_start,game.WARM,0.47)
	if _send<0.0:
		return
	_send += dt
	if _send<1.0:
		_lights[0].fly(game,_start,sky.to_global(Vector3.UP*1.6),_send,1.45)
	else:
		_lights[0].hide()
		if _send-dt<1.0:
			game._sound("petal",-9)
	if _send<1.54:
		bolt.charge(Vector3.ZERO,Vector3.ZERO,_send-0.54)
	elif _send-dt<1.54:
		bolt.strike(false)
	else:
		bolt.advance(dt)
	var glow := smoothstep(0.8,1.04,_send)*(1.0-smoothstep(1.48,1.96,_send))
	_petals.set_shader_parameter("healed",glow*0.73)
	_petals.set_shader_parameter("charge",smoothstep(1.12,1.55,_send)*(1.0-smoothstep(1.55,1.93,_send)))
	if _send>2.1:
		_send = -1.0


func _heal(game) -> void:
	# Same gesture as the gift at the waterfall. Follow the real family
	# positions so a late arrival on the last bridge also reads correctly.
	var core: Vector3 = game.heart.position+Vector3.UP*0.67
	for i in 3:
		var age: float = game.heart.elapsed-i*0.12
		if age<0.0:
			continue
		if age<0.75:
			var bend: float = [-1.85,0.56,1.72][i]
			_lights[i].fly(game,game.family[i].flower_point(),core,age/0.75,1.25,bend,1.52)
		elif _lights[i].visible:
			_lights[i].hide()
			game.fx.burst(core,COLORS[i],0.74)


func frame(game) -> void:
	if not sky or not sky.is_inside_tree():
		return
	var window := -1
	for i in WINDOWS.size():
		if game.hunt and i==0:
			continue
		if absf(game.target.z+WINDOWS[i])<24.0:
			window = i
			break
	if window!=_sight:
		_sight = window
		sky.visible = window>=0
		if _send>=0.0:
			_send = -1.0
			bolt.clear()
			_lights[0].hide()
		var whole: bool = game.heart and game.heart.life==0
		_petals.set_shader_parameter("healed",1.0 if whole else 0.0)
		_petals.set_shader_parameter("opened",1.0 if whole else 0.26)
		_petals.set_shader_parameter("wilt",0.0 if whole else 0.32)
		_petals.set_shader_parameter("charge",0.0)
	if window<0:
		return
	var offset: Vector3 = game.target-Vector3(game.route.GLADE.x,3.65,-WINDOWS[window])
	var depth := 9.5+smoothstep(8.0,21.0,absf(offset.z))*12.0
	var height := 1.45+0.52*offset.z-4.9*smoothstep(7.0,14.0,-offset.z)
	sky.position = game.target+game.eye.basis*Vector3(8.06-offset.x*0.40,height,-depth)
	sky.scale = Vector3.ONE*(0.89+0.12*window)
	_petals.set_shader_parameter("clock",game.time)


func _crag() -> MeshInstance3D:
	# A broken rim and an uneven taper recede into the cloud layer.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := PackedVector3Array()
	var colors := [Color("578c84"),Color("37716c"),Color("252f52"),Color("212648")]
	for k in 4:
		var ring := PackedVector3Array()
		for j in 29:
			var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/29.0)
			var radius: float = [0.0,2.26,1.92,0.18][k]
			var edge := radius*(1.0+0.095*sin(j*5.09)+0.064*cos(j*2.15+k))
			var h: float = [0.06,-0.12,-0.62,-2.61][k]
			var split := 0.62*sin(j*2.1) if k==3 else 0.0
			ring.append(ray*(edge+absf(split))+Vector3(0,h+0.10*k*sin(j*2.8)+split,0))
		if k>0:
			for j in ring.size():
				var tint := 0.79+0.15*sin(j*2.51)
				mesh.set_color(colors[k-1]*tint)
				mesh.add_vertex(prev[j-1])
				mesh.add_vertex(prev[j])
				mesh.set_color(colors[k]*tint)
				mesh.add_vertex(ring[j])
				if k>1:
					mesh.add_vertex(ring[j])
					mesh.add_vertex(ring[j-1])
					mesh.set_color(colors[k-1]*tint)
					mesh.add_vertex(prev[j-1])
		if k==1:
			_overhang(mesh,ring)
		prev = ring
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.set_material(mat)
	var rock := MeshInstance3D.new()
	rock.mesh = mesh.commit()
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return rock


func _overhang(mesh: SurfaceTool, rim: PackedVector3Array) -> void:
	# Silhouetted windblown leaves and trailing vines in the rock's draw.
	for j in [0,2,4,8,11,14,16,17,20,24,25,27]:
		var foot := rim[j]
		for i in 5:
			var ray := Vector3.RIGHT.rotated(Vector3.UP,i*2.4+j)
			var tip := foot+ray*0.39+Vector3.UP*(0.29+0.18*sin(i+j))
			mesh.set_color(Color("245553"))
			mesh.add_vertex(foot-ray.cross(Vector3.UP)*0.15)
			mesh.add_vertex(foot+ray.cross(Vector3.UP)*0.15)
			mesh.set_color(Color("86b57b"))
			mesh.add_vertex(tip)
		for i in 3+j%5:
			var leaf := foot+Vector3(0.13*sin(j+i),-0.28,0)
			mesh.set_color(Color("367776"))
			mesh.add_vertex(foot)
			mesh.add_vertex(foot+Vector3.RIGHT*(0.15 if i%2 else -0.15))
			mesh.set_color(Color("225368"))
			mesh.add_vertex(leaf)
			foot = leaf
