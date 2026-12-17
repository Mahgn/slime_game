extends Node3D
## The HUD flight and the sprout share one clock and one planting site.
## A full harvest opens the flowers to the last chords of the home theme.
## The young flowers share the healed guardian's furled and open poses.
const Flower = preload("res://scripts/return/thunderflower.gd")
const Petals = preload("res://shaders/return/thunderflower.gdshader")
const UP := Vector3.UP
# Local x, stem height and z. The shallow crescent leaves all four faces clear
# and stays above the row of buttons in the foreground.
const SITES := [
	Vector3(-3.30,0.64,1.42), Vector3(3.00,0.74,1.52),
	Vector3(-2.02,0.53,2.38), Vector3(1.86,0.57,2.48),
	Vector3(-0.66,0.51,2.83), Vector3(0.53,0.43,2.77)]
const START := [0.23,0.39,0.72,0.94,1.21,1.37]
const FLIGHT := 0.80
const SIZE := [0.26,0.24,0.31,0.28,0.25,0.30]
const POLLEN := 5

var _plants: Array[Sprig] = []
var _dust := MultiMesh.new()
var _view: Basis
var _time := 0.0
var _first := 0


class Sprig extends "res://scripts/return/garden.gd":
	var head := MeshInstance3D.new()
	var flower := ShaderMaterial.new()
	var halo: Node3D

	func grow(game, form: ArrayMesh, leaves: StandardMaterial3D, i: int) -> void:
		var site: Vector3 = SITES[i]
		position = site.slide(UP)
		var lean := Vector3(signf(site.x)*0.13,0,0.06)
		var neck := lean+UP*site.y
		var knee := neck*0.52-lean
		_tube([Vector3.ZERO,knee,neck],[0.064,0.046,0.071],1.0,6,Color("193948"),Color("89ca7d"))
		patch(Vector3.ZERO,0.87)
		for j in 11:
			var ray := Vector3.RIGHT.rotated(UP,j*2.4+i*0.77)
			var spread := 0.52+0.29*sin(0.61+j*1.1)
			var root := knee*(0.07+0.35*absf(sin(j*2.2)))
			var tip := root+ray*spread+UP*(0.21+0.17*cos(j*2.4))
			var bend := root.lerp(tip,0.57)+UP*0.14
			var edge := ray.cross(UP)*(0.12+0.055*cos(j))
			var tint := Color("32978a").lerp(Color("aecf69"),0.5+0.5*sin(j*1.6+i))
			_leaf(root,bend,tip,edge,Color("0c3341"),tint,j%2==0)
		_plants.build(self,"Calyx",leaves)
		# No autonomous clock. The parent supplies the time of the ending.
		set_process(false)
		flower.shader = Petals
		flower.set_shader_parameter("healed",0.15+floorf(i*0.5)*0.32)
		head.mesh = form
		head.material_override = flower
		head.position = neck
		head.rotation = Vector3(0.25+0.13*sin(i),i*0.38,0)
		head.custom_aabb = AABB(Vector3(-2.6,-0.1,-2.6),Vector3(5.2,3.4,5.2))
		add_child(head)
		halo = game.world.halo(Vector3.ZERO,Color(1.0,0.72,0.18,0.74),1.42)
		halo.reparent(self,false)
		halo.position = neck+Vector3(0,0.30,0.27)

	func pose(t: float, i: int, full: bool) -> void:
		visible = t>0.0
		if not visible:
			return
		var stem := smoothstep(0.0,0.68,t)
		var size := smoothstep(0.16,0.8,t)
		var opened := smoothstep(0.49,1.51,t) if full else 0.0
		scale = Vector3(0.33+0.67*stem,0.01+0.99*stem,0.33+0.67*stem)
		head.scale = Vector3.ONE*(0.01+0.99*size)*SIZE[i]
		head.rotation.z = signf(position.x)*(0.36*(1.0-opened)+0.085)+0.06*sin(t*1.84+i)
		flower.set_shader_parameter("clock",t+0.83*i)
		flower.set_shader_parameter("opened",opened)
		halo.visible = full and t>0.82

	func revive(i: int, size: float, opened: float, wilt: float) -> void:
		pose(1.6,i,true)
		scale *= size
		head.rotation.x = 0.26+0.97*wilt
		head.rotation.z = -0.14-0.31*wilt
		flower.set_shader_parameter("opened",opened)
		flower.set_shader_parameter("wilt",wilt)
		halo.visible = opened>0.38


static func petal_form() -> ArrayMesh:
	var source := Flower.new()
	source.build()
	var form := source.petal_mesh
	source.free()
	return form

static func foliage() -> StandardMaterial3D:
	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.vertex_color_is_srgb = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.roughness = 0.95
	return leaves

func bloom(game) -> void:
	# Reuse both poses from the guardian. Each sprig has its own material.
	var form: ArrayMesh = game.heart.flower.petal_mesh if game.heart else null
	if not form:
		# Standalone scenes can end without the guardian.
		form = petal_form()
	var leaves := foliage()
	# Plant in pairs from the outside in, centring a lone last bud.
	var count: int = game.skills.found
	_first = SITES.size()-count-count%2
	for i in count:
		var sprig := Sprig.new()
		add_child(sprig)
		sprig.grow(game,form,leaves,_first+i)
		if i==count-1 and count%2==1:
			sprig.position.x = 0.0
		_plants.append(sprig)

	if count<SITES.size():
		advance(0.0)
		return
	_view = game.eye.global_basis
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.mesh = firefly()
	_dust.instance_count = POLLEN*SITES.size()
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = _dust
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(swarm)
	advance(0.0)


func soil(i: int) -> Vector3:
	return _plants[i].global_position


func since_launch(i: int) -> float:
	return _time-START[i]


func remaining() -> int:
	for i in _plants.size():
		if since_launch(i)<0.0:
			return _plants.size()-i
	return 0


func advance(dt: float) -> void:
	_time += dt
	var full := _plants.size()==SITES.size()
	for i in _plants.size():
		var age := since_launch(i)-FLIGHT
		_plants[i].pose(age,_first+i,full)
		if not full:
			continue
		for j in POLLEN:
			var id := i*POLLEN+j
			var phase := id*2.4
			var life := maxf(0.0,age-0.8-0.24*j)
			var t := fmod(life*(0.27+0.038*sin(phase)),1.0)
			var at: Vector3 = SITES[i]
			# Carry the sparks away from the little ones as they rise.
			at.x += signf(at.x)*(3.58-absf(at.x))*smoothstep(0.0,0.71,t)
			at.x += sin(t*TAU+phase)*(0.15+0.57*t)
			at.y += 0.23+t*(2.24+0.78*cos(phase))
			at.z += cos(t*TAU-phase)*0.41-0.76*t
			var glimmer := 0.89+0.32*sin(life*6.2+phase)
			var brightness := smoothstep(0,0.13,t)*(1.0-smoothstep(0.68,1.0,t))
			var basis := _view.scaled(Vector3.ONE*maxf(0.001,brightness*glimmer))
			_dust.set_instance_transform(id,Transform3D(basis,at))


static func firefly(tint := Color(1.0,0.64,0.15)) -> ArrayMesh:
	# A pinprick of light and a translucent amber fringe in the same batch.
	var points := SurfaceTool.new()
	points.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/12)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/12)
		var inner := tint.lerp(Color.WHITE,0.53)
		var outer := Color(tint,0.0)
		points.set_color(Color("ffffed"))
		points.add_vertex(Vector3.ZERO)
		points.set_color(inner)
		points.add_vertex(a*0.036)
		points.add_vertex(b*0.036)
		points.set_color(Color(inner,0.3))
		points.add_vertex(a*0.036)
		points.add_vertex(b*0.036)
		points.set_color(outer)
		points.add_vertex(b*0.19)
		points.add_vertex(b*0.19)
		points.add_vertex(a*0.19)
		points.set_color(Color(inner,0.3))
		points.add_vertex(a*0.036)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	points.set_material(mat)
	return points.commit()
