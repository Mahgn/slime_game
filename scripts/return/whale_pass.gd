extends Node3D
## A continuous shot. Positions are relative to the actual point of capture,
## so running or jumping during the warning doesn't snap the player to a mark.
const Maw = preload("res://scripts/return/sky_maw.gd")
const Wake = preload("res://scripts/return/whale_wake.gd")
const UP := Vector3.UP
const STRIKE := 6.90
const CLOSE := 7.32
const LAND := 14.0
const READY := LAND+2.94
const SPAN := 2.45
var wake: Wake
var target: Vector3
var size: float
var altitude: float
var drop: Vector3
var _start: Vector3
var _end: Vector3
var _initial: Vector3
var _lens: float
var _view: Basis
var _mass: float
var _tiny: float

func begin(game,landing: Vector3,mass: float,tiny: float) -> void:
	_start = game.player.position
	_end = landing
	_initial = game.target
	_lens = game.eye.size
	_view = game.eye.basis
	_mass = mass
	_tiny = tiny
	wake = Wake.new()
	add_child(wake)
	wake.build()

func advance(game,maw: Maw,t: float) -> void:
	var u := t-STRIKE
	var after := maxf(u,0.0)
	var bank := smoothstep(6.52,10.22,t)
	# Tilt into the dive, pull up with the whole body, then roll the near
	# fin towards the sky. The jaws never turn towards the landing.
	maw.basis = Basis.from_euler(Vector3(0.13-0.64*bank,-0.23+0.93*bank,
			-0.28+0.87*bank-0.28*smoothstep(9.54,11.8,t))).scaled(Vector3.ONE*SPAN)
	var bite := _start+Vector3(0.0,6.90,0)
	var reach := Vector3(3.55*u+0.59*after*after,-0.94*u+1.45*after*after,
			0.63*u-0.97*after*after)
	maw.position = bite+reach-maw.basis*Maw.MOUTH
	var gape := smoothstep(4.09,6.12,t)*(1.0-smoothstep(6.98,CLOSE,t))
	maw.pose(t,gape,clampf((t-7.12)/1.78,0.0,1.0))
	maw.visible = t<11.95

	# The loose end of a stretched strand survives. It stays low until the
	# jaw has gone over it, then gets tossed above the orchard by the wake.
	drop = _survivor(t)
	var pull := smoothstep(4.36,STRIKE,t)
	var body := _start.lerp(bite,pull)+Vector3(1.38,-0.61,0)*sin(PI*pull)
	var consume := smoothstep(6.62,7.04,t)
	var stretch := 0.32*sin(pull*PI)
	if t<7.04:
		game.player.position = body.lerp(maw.transform*Maw.MOUTH,consume)
		game.slime.scale = Vector3(1.0-stretch*0.48,1.0+stretch,1.0-stretch*0.48)*_mass*maxf(0.012,1.0-consume)
		game.gaze = Vector3(-0.74,0,0.67)
	else:
		var form := smoothstep(9.68,10.42,t)
		var squash := _impact(t)
		game.slime.scale = _tiny*lerpf(0.6,1.0,form)*Vector3(1.0+squash,1.0-1.42*squash,1.0+squash)
		game.player.position = drop-UP*(0.39*form*(1.0-smoothstep(13.45,LAND,t)))
		game.slime.visible = form>0.0
		var since := t-LAND
		game.slime.eyes_shut = smoothstep(-0.09,0.01,since)*(1.0-smoothstep(0.31,0.57,since))
		# First look back up the bank, then hear the beetle rustling to the right.
		var glance := -0.96*smoothstep(0.67,1.08,since)+1.78*smoothstep(1.38,1.89,since)
		glance += 0.39*smoothstep(2.04,2.50,since)
		game.gaze = Vector3.BACK.rotated(UP,glance)
	wake.advance(t,_start,body+UP*0.65,drop,maw)
	_camera(game,maw,t,body)

func _survivor(t: float) -> Vector3:
	if t>=LAND:
		return _end
	var shear := smoothstep(6.09,7.46,t)
	var rise := smoothstep(7.70,11.02,t)
	var gust := _start+Vector3(2.17+1.23*shear+3.68*rise,5.12-2.85*shear+9.22*rise,
			0.49+1.65*shear+3.14*rise)
	var down := clampf((t-10.53)/(LAND-10.53),0,1)
	var path := gust.lerp(_end,smoothstep(0.0,1.0,down))
	path.y = lerpf(gust.y,_end.y,down*down)
	return path+Vector3(-1.38*sin(down*TAU),0.0,-0.61*sin(down*PI))

func _impact(t: float) -> float:
	var since := maxf(0,t-LAND)
	var dive := smoothstep(12.54,13.89,t)*(1.0-smoothstep(13.92,LAND,t))
	var puddle := smoothstep(0.0,0.06,since)*(1.0-smoothstep(0.26,0.65,since))
	var rebound := maxf(0.0,since-0.44)
	return -0.13*dive+0.32*puddle+0.14*exp(-since*9.0)*sin(26.0*since)-0.16*exp(-rebound*4.9)*sin(13.0*rebound)

func _camera(game,maw: Maw,t: float,body: Vector3) -> void:
	var reveal := smoothstep(3.0,5.39,t)
	var close := smoothstep(5.36,6.92,t)
	var sweep := smoothstep(7.07,9.58,t)
	var dive := smoothstep(9.24,11.32,t)
	var recover := smoothstep(12.37,14.52,t)
	altitude = smoothstep(7.36,9.34,t)*(1.0-smoothstep(11.25,13.29,t))
	var yaw := 0.29*reveal-0.63*sweep+0.54*dive
	var pitch := 0.33*reveal+0.13*close-0.14*sweep-0.68*dive
	var roll := -0.063*reveal+0.18*sweep-0.19*dive
	game.eye.basis = Basis.from_euler(Vector3(0.0,yaw,0.0)*(1.0-recover))*_view*Basis.from_euler(
			Vector3(pitch,0.0,roll)*(1.0-recover))
	var opening := _start+Vector3(-3.7,4.65,0.0)
	var jaws := body.lerp(drop,0.45)+Vector3(-1.03,0.43,0.0)
	var track := maw.position.lerp(drop,0.44)+Vector3(0.5,0.0,0.0)
	var home := Vector3(lerpf(_end.x,-13.7,0.38)+0.87,0.67,_end.z-0.43)
	target = _initial.lerp(opening,reveal).lerp(jaws,close).lerp(track,sweep)
	var release := smoothstep(LAND+1.62,READY,t)
	target = target.lerp(drop+Vector3(0.0,-0.8,0.0),dive)
	target = target.lerp(_end+UP*0.52,smoothstep(13.46,14.23,t)).lerp(home,release)
	size = lerpf(lerpf(_lens,17.4,reveal),8.65,close)
	size = lerpf(lerpf(size,22.7,sweep),8.1,dive)
	size = lerpf(size,3.98,smoothstep(13.08,14.63,t))
	size = lerpf(size,11.67,release)
