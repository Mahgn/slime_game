extends Node3D
## At the last rim the player can draw back the gel lost in the opening.

const ARRIVAL := 2.85
const HOLD := 1.18
var bead := MeshInstance3D.new()
var _called := false
var _pull := 0.0
var _lip := Vector3.ZERO
var regained := 1.0
var _caught := 0
var _chance := 0
var _tasting := 0.0
var _from := Vector3.ZERO

func build(game) -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.33
	drop.height = 0.78
	var gel := ShaderMaterial.new()
	gel.shader = preload("res://shaders/return/whale_bead.gdshader")
	drop.material = gel
	bead.mesh = drop
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bead)
	game.world.halo(Vector3.ZERO,Color(0.55,1.0,0.41,0.88),2.6).reparent(bead,false)
	bead.hide()

func available(game) -> bool:
	if not game.heart or game.heart.life>0 or game.heart.elapsed<ARRIVAL or game.won:
		return false
	var offset: Vector3 = game.player.position-game.home
	return game.player.is_on_floor() and absf(offset.y)<0.06 and absf(offset.x)<2.65 \
			and offset.z<2.32 and offset.z> -3.55 and not game.absorbing

# On the later crossings the whale dives behind solid scenery. Catch a
# pearl in the updraft beside the bridge before its mouth goes out of sight.
func passing(game,maw,bit: int,drift := 0.0,bank := Vector3.ZERO) -> void:
	if _tasting>0.0:
		return
	_chance = 0
	bead.hide()
	if not bit or (_caught & bit):
		return
	_from = maw.to_global(Vector3(2.94,-0.91,0.0))+game.eye.basis.z*0.52
	var size := 1.0
	if drift>0.0:
		var rise := smoothstep(0.7,1.96,drift)
		var sink := smoothstep(3.66,4.65,drift)
		var side := 1.0 if bit==4 else -1.0
		var eddy := bank+Vector3(side*(2.94+0.32*cos(3.0*drift)),1.44-3.1*sink,9.28)
		_from = _from.lerp(eddy,rise)+Vector3.UP*sin(PI*rise)*1.02
		# Come forward along the view ray as the gel breaks free, so it
		# clears the crowns instead of passing through the cliff face.
		_from += game.eye.basis.z*9.0*smoothstep(0.70,1.14,drift)*(1.0-rise)
		size = smoothstep(0.56,0.88,drift)*(1.0-sink)
		if size<0.24:
			return
	_from.y += 0.085*sin(game.time*6.0)
	var screen: Rect2 = game.get_viewport().get_visible_rect()
	if not screen.grow(-32).has_point(game.eye.unproject_position(_from)):
		return
	_chance = bit
	bead.global_position = _from
	bead.scale = Vector3.ONE*size*(0.91+0.09*sin(game.time*5.0))
	bead.show()

func can_taste(game) -> bool:
	return _chance!=0 and not game.absorbing and game.cast<=0 and game.fall<=0 \
			and (game.sip<=0 or _tasting>0)

func taste(game,dt: float) -> void:
	if not can_taste(game) or not Input.is_action_pressed("garden_absorb"):
		if _tasting>0.0:
			cancel(game)
		return
	_tasting = minf(1.0,_tasting+dt/0.64)
	var draw := smoothstep(0.0,1.0,_tasting)
	var target: Vector3 = game.player.position+game.OFFSET
	game.sip = _tasting
	game.fx.siphon(_from,target,_tasting)
	bead.global_position = _from.lerp(target,draw)+Vector3.UP*sin(draw*PI)*0.84
	bead.scale = Vector3.ONE*(0.92-0.42*draw)
	game.slime.scale = Vector3.ONE*(regained+0.05*draw)
	if _tasting>=1.0:
		_caught |= _chance
		regained += 0.05
		cancel(game)
		game.fx.burst(target,game.TEAL,0.72)
		game._sound("absorb",-6)

func cancel(game) -> void:
	if _pull>0.0 or _tasting>0.0:
		_chance = 0
		_tasting = 0.0
		bead.hide()
		_pull = 0.0
		game.sip = 0.0
		game.slime.scale = Vector3.ONE*regained
		game.fx.stop_siphon()

func advance(game,dt: float,mass: float,sound) -> bool:
	if not _called and game.heart.elapsed>0.64:
		_called = true
		sound.distant()
	if not available(game):
		cancel(game)
		return false
	if game.cast<=0.0 and game.player.velocity.length_squared()<0.1:
		game.gaze = (_lip-game.player.position).slide(Vector3.UP).normalized()
	if not Input.is_action_pressed("garden_absorb") or game.cast>0.0:
		cancel(game)
		return false
	_pull = minf(1.0,_pull+dt/HOLD)
	game.sip = _pull
	game.slime.scale = Vector3.ONE*lerpf(regained,mass,smoothstep(0.22,1.0,_pull))
	game.fx.siphon(_lip,game.player.position+game.OFFSET,_pull)
	if _pull<1.0:
		return false
	game.fx.stop_siphon()
	game.sip = 0.0
	game._sound("absorb",-3)
	return true

func frame(game,maw) -> void:
	var t: float = game.heart.elapsed
	var away: float = smoothstep(0.18,3.8,game.finish)
	maw.visible = away<1.0 and t>0.48 and game.player.position.distance_squared_to(game.home)<900.0
	bead.visible = maw.visible and t>1.95 and not game.won
	if not maw.visible:
		return
	var approach := 1.0-smoothstep(0.48,ARRIVAL,t)
	var breath := sin(game.time*2.7)
	maw.position = game.home+Vector3(-3.8,2.1+0.16*breath,-6.8) \
			+Vector3(-15,8,-5)*approach+Vector3(19,7,-9)*away
	maw.scale = Vector3.ONE*1.55
	maw.rotation = Vector3(0.04*breath,-0.79+1.14*away+0.32*approach,-0.06-0.18*approach+0.51*away)
	var gape := (0.54+0.075*breath+0.28*_pull)*smoothstep(1.42,ARRIVAL,t)
	maw.pose(game.time,gape*(1.0-smoothstep(0.0,0.46,game.finish)),1.0-_pull)
	_lip = maw.to_global(Vector3(3.0,-0.33,0.0))
	if bead.visible:
		var draw := smoothstep(0.15,1.0,_pull)
		bead.global_position = _lip.lerp(game.player.position+game.OFFSET,draw)+Vector3.UP*sin(draw*PI)*0.84
		bead.scale = Vector3.ONE*smoothstep(1.95,ARRIVAL,t)*(1.0+0.10*breath-0.5*draw)
