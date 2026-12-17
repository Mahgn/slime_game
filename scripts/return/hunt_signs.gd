extends "res://scripts/return/bloom.gd"
## One reusable surface per charging beetle. All motion is driven by the
## same physics clock as the charge, sticky recovery and interrupted pull.
const HONEY := Color("ffac39")
const UP := Vector3.UP
var _brush: Brush
var _time := 0.0
var _dir := Vector3.ZERO
var _length := 0.0
var _weight := 0.0

func _paint(at: Vector3,time: float,draw: Callable) -> void:
	show()
	_time = time
	if not _brush:
		_brush = _spawn(at,0,draw)
		_brush.set_process(false)
	else:
		_brush.position = at
		_brush.painter = draw
		_brush.paint()

func charge(at: Vector3,time: float,dir: Vector3,reach: float,strength: float) -> void:
	_dir = dir
	_length = reach
	_weight = strength
	_paint(at,time,_gust)

func _gust(fx: Brush) -> void:
	# Two feet scraping back, then loose pollen skimming the ground in
	# front of the horns. The gust stops at the first fruit or obstruction.
	var flank := _dir.cross(UP)
	for i in 8:
		var t := fposmod(_time*2.7 + i*0.381,1.0)
		var side := 1.0 if i%2 else -1.0
		var point := flank*side*(0.39+t*0.42)-_dir*(0.12+t*0.82)
		point.y = 0.09+0.19*sin(t*PI)
		fx.disc(point,0.07+0.18*t,Color("ffe7ba",_weight*0.46*sin(PI*t)),true)
	for i in 14:
		var t := fposmod(_time*1.94+i*0.618,1.0)
		var dist := lerpf(0.58,_length,t)
		if dist>_length:
			continue
		var point := _dir*dist+flank*(0.37*sin(14.5*i)+t*0.16*cos(7.0*i))
		point.y = 0.09+0.11*sin(t*PI+i)**2
		var k := sin(PI*t)*_weight
		fx.drop(point,0.048*k,Color("ffd89b",k),-_dir*(0.14+0.41*k))

func stuck(at: Vector3,time: float,left: float) -> void:
	_weight = smoothstep(0.0,0.32,left)
	_paint(at,time,_drips)

func _drips(fx: Brush) -> void:
	for i in 7:
		var t := fposmod(_time*1.38+i*0.431,1.0)
		var ray := Vector3.RIGHT.rotated(UP,TAU*i/7)
		var foot := ray*(0.64+0.075*cos(7.0*i))+UP*0.09
		var bead := foot-ray*(1.0-t)*0.14+UP*(0.71-0.69*t*t)
		fx.bead(foot,0.096*_weight,HONEY,fx.right,1.39)
		fx.drop(bead,0.074*_weight,HONEY,(UP-ray*0.18)*0.32*t)
		if i%2==0:
			fx.glint(foot+UP*0.08,0.13*sin(PI*t)*_weight,PEARL)

func float_sap(at: Vector3,time: float,to: Vector3,near_time: float) -> void:
	_dir = to-at
	_weight = near_time
	_paint(at,time,_taster)

func _taster(fx: Brush) -> void:
	var pulse := 0.5+0.5*sin(_time*5.1)
	fx.disc(Vector3.ZERO,0.81+0.14*pulse,Color(ACID,0.34),true,20)
	fx.glint(fx.up*0.32-fx.right*0.16,0.04+0.13*pulse,PEARL)
	# A little of the filling pulls free, but springs back before reaching
	# the slime. Only the player's hold can draw out the entire sac.
	for i in 2:
		var t := clampf((fposmod(_weight,1.85)-0.12*i)/1.22,0,1)
		var pull := sin(PI*smoothstep(0,1,t))
		if pull<0.03:
			continue
		var point := _dir*pull*(0.72-0.18*i)+UP*0.39*sin(PI*pull*0.78)
		fx.bead(point,(0.114-0.04*i)*pull,ACID,_dir,1.45)
