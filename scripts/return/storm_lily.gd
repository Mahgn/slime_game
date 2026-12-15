extends "res://scripts/return/lily.gd"
## A crossing bud rooted in the arena. Its leaf only lasts for one wave.

const HEIGHT := 0.40
const RISE := 0.32
const SINK := 0.68

# Draw through the blade's own curled surface. The six lobes echo storm_mark,
# then give way to the real strike indicator when the leaf grounds the bolt.
const VEINS := preload("res://shaders/return/storm_vein.gdshader")

var player: CharacterBody3D
var shadow: MeshInstance3D
var closing := false
var _age := 0.0
var _from := 0.0
var _veins := ShaderMaterial.new()
var _mark: MeshInstance3D
var _grounding := 0.0
var _game: Node

func plant(game,at: Vector3,index: int) -> void:
	_game = game
	player = game.player
	_mark = get_parent().mark
	shadow = game._shade(4.54)
	shadow.reparent(self,false)
	position = at
	build(index)
	_veins.shader = VEINS
	_veins.set_shader_parameter("heart", Vector2(-0.15, 0.12 + 0.06*cos(_phase)))
	_veins.set_shader_parameter("radius", RADIUS)
	clear()

func clear() -> void:
	_leaf.material_overlay = null
	hide()
	platform.collision_layer = 0
	bud.collision_layer = 0
	set_physics_process(false)

func grow(by_acid: bool) -> void:
	acid_bud = by_acid
	_grounding = 0.0
	bud.collision_layer = 8 if by_acid else 0
	position.y = -1.02
	_age = 0
	_elapsed = 0
	opened = false
	blooming = false
	closing = false
	_pose(0.0)
	_halo.show()
	show()
	set_physics_process(true)

func bloom() -> void:
	super.bloom()
	if blooming:
		_leaf.material_overlay = _veins
		_veins.set_shader_parameter("state", Vector3.ZERO)

func wilt() -> void:
	if not visible or closing:
		return
	bud.collision_layer = 0
	_leaf.material_overlay = null
	_halo.hide()
	closing = true
	_age = 0
	_from = position.y
	set_physics_process(true)

func grounds(spot: Vector3) -> bool:
	return opened and visible and not closing and (spot-global_position).slide(UP).length()<RADIUS+0.39

func occupied() -> bool:
	return player.is_on_floor() and absf(player.global_position.y-global_position.y)<0.05 \
			and grounds(player.global_position)

func _physics_process(dt: float) -> void:
	_age += dt
	if opened and not closing:
		var marked := _mark.visible and grounds(_mark.global_position)
		var grounded := marked or occupied()
		_grounding = move_toward(_grounding, 1.0 if grounded else 0.0, dt*8.0)
		# Avoid two equally bright, offset outlines when landing near the rim.
		_veins.set_shader_parameter("state", Vector3(_age, 0.22 if marked else 1.0, _grounding))
		return
	if closing:
		position.y = lerpf(_from,-1.05,smoothstep(0.0,SINK,_age))
		if position.y<=0.04:
			platform.collision_layer = 0
		if _age>=SINK:
			clear()
	elif not blooming:
		position.y = lerpf(-1.02,0.07,smoothstep(0.0,RISE,_age))
	else:
		var growth := smoothstep(0.14,0.91,(_elapsed+dt)/DURATION)
		position.y = lerpf(0.07,HEIGHT,growth)
		# A player standing over the bud rides up with the unfolding blade.
		# Never enable the solid cylinder inside the player.
		var local := player.global_position-global_position
		if local.y<0 and local.y>=-HEIGHT-0.01 and local.slide(UP).length()<RADIUS*growth+0.39:
			player.move_and_collide(UP*(-local.y+0.002))
	shadow.position.y = 0.02-position.y
	shadow.scale = Vector3.ONE*maxf(0.01,smoothstep(-0.15,HEIGHT,position.y))
	if not closing:
		super._physics_process(dt)
		if opened or blooming:
			_veins.set_shader_parameter("state", Vector3(_age, smoothstep(0.4,1.0,_elapsed/DURATION), 0.0))
			# Permanent crossing lilies sleep once open. Here the rim responds to landings.
			if opened:
				set_physics_process(true)
		elif acid_bud and in_stream(_game,bud,14.0*2.1):
			_halo.mesh.material.set_shader_parameter("hue", Color(0.36, 1.0, 0.52, 1.06))
			_halo.scale = Vector3.ONE*1.60
