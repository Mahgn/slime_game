extends Node3D
## A dormant amethyst bud, with an optional amber shell. After the wave passes
## through, the shell of purple scales sinks and a second fan of jade grows.
const UP := Vector3.UP
const SHELL := [Color("652c34"),Color("c5752b"),Color("ffe16d")]
const DORMANT := [Color("332255"),Color("9d58ec"),Color("f7dcff")]
const OPEN := [Color("184556"),Color("2ac6b6"),Color("ecfff0")]

var husk: StaticBody3D
var vein: ShaderMaterial
var rooted := false
var _growth := 0.0
var _flash := 0.0
var _purple: MeshInstance3D
var _jade: MeshInstance3D
var _amber: MeshInstance3D
var _glint := ShaderMaterial.new()
var _spill := ShaderMaterial.new()
var _attuned := false
var _lit := 0.0
var _focus := 0.0
var _chord := 0.0
var _acid_target := false


func build(garden, cover: StaticBody3D) -> void:
	_bed(garden)
	husk = cover
	if husk:
		_amber = _fan(SHELL,6,0.38,1.14,0.28)
	_purple = _fan(DORMANT,2,0.51,1.15,0.22)
	_jade = _fan(OPEN,7,0.83,1.41,0.21)
	_glint.shader = preload("res://shaders/return/halo.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*2.7
	quad.material = _glint
	var light := MeshInstance3D.new()
	light.mesh = quad
	light.position = UP*0.68+Vector3.BACK*0.32
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light)
	var pool := MeshInstance3D.new()
	var floor_quad := PlaneMesh.new()
	floor_quad.size = Vector2.ONE*3.1
	_spill.shader = preload("res://shaders/return/vein_light.gdshader")
	floor_quad.material = _spill
	pool.mesh = floor_quad
	pool.position = UP*0.046
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	pose(0.0,0.0)


# The bevel and broken lip are part of the bank's stone batch. Leave the
# crystal roots in the dark seam and vary the outcrop without reseeding it.
func _bed(garden) -> void:
	garden._contact(position,1.03)
	var phase := fposmod(position.x*1.35+position.z*2.7,TAU)
	var base := position+UP*0.04
	var rim := PackedVector3Array()
	var count := 12
	for i in count:
		var ray := Vector3.RIGHT.rotated(Vector3.DOWN,TAU*i/count+phase)
		var r := 0.63+0.086*sin(2.5*i+phase)+0.04*sin(5.3*i)
		rim.append(ray*r*Vector3(1,1,0.81))
	for i in count:
		var a := rim[i-1]
		var b := rim[i]
		var lip := UP*(0.043+0.028*sin(3.4*i+phase))
		var tile := Color("9b9ba8").lerp(Color("86a3a2"),0.5+0.48*sin(phase+i*1.7))
		garden._tri(base,base+a,base+b,Color("39395a"))
		var x := a.lerp(b,0.034)
		var z := b.lerp(a,0.034)
		var left := base+x*0.83+lip
		var right := base+z*0.83+lip
		garden._quad(base+x*0.55,left,right,base+z*0.55,tile)
		garden._quad(left,position+x*1.1-UP*0.02,position+z*1.1-UP*0.02,right,tile.darkened(0.17))


static func inlay(garden, a: Vector3, b: Vector3, hue: Color, margin := 0.45) -> void:
	var side := a.direction_to(b).cross(UP)
	var start := a.move_toward(b,margin)
	var end := b.move_toward(a,margin)
	var p := start+UP*0.018
	for i in 7:
		var turn := 0.058*sin(i*3.76+a.x*1.7+a.z) if i!=6 else 0.0
		var q := start.lerp(end,(i+1)/7.0)+side*turn+UP*0.018
		var edge := side*0.062
		garden._quad(p-edge,p+edge,q+edge,q-edge,Color("3b3e5a"))
		var strip := side*0.018
		var lift := UP*0.008
		garden._quad(p-strip+lift,p+strip+lift,q+strip+lift,q-strip+lift,hue,true)
		if i==3:
			var mid := p.lerp(q,0.5)+UP*0.012
			var axis := (q-p)*0.52
			garden._quad(mid-axis,mid+edge*1.56,mid+axis,mid-edge*1.56,hue,true)
		p = q


func strip() -> void:
	husk.collision_layer = 0
	husk = null
	_amber.hide()
	_flash = 1.0


func pulse() -> void:
	_flash = 1.0


# A partial hit warms only the touched facets. All crystals in a valid
# cast open together, including the shared stone of the two diagonals.
static func resonate(game, dt: float, buds: Array, enabled := true, hub = null) -> void:
	if game.player.position.distance_squared_to(buds[0].global_position)>400.0:
		return
	var center: bool = hub!=null and hub._sense(game,enabled)
	var complete_line := false
	for i in range(0,buds.size(),2):
		var paired := i+1<buds.size()
		var a: bool = buds[i]._sense(game,enabled)
		var b: bool = paired and buds[i+1]._sense(game,enabled)
		var joined: bool = a and (not paired or b) and (hub==null or center)
		complete_line = complete_line or joined
		buds[i].pose(game.time,dt,a,joined)
		if paired:
			buds[i+1].pose(game.time,dt,b,joined)
			if buds[i].vein:
				buds[i]._trace(buds[i+1],game)
	if hub:
		hub.pose(game.time,dt,center,complete_line)


func _trace(other, game) -> void:
	# Acid can light an amber husk, but only spikes can connect the vein.
	var left := 0.0 if husk else maxf(_focus,_flash)
	var right := 0.0 if other.husk else maxf(other._focus,other._flash)
	vein.set_shader_parameter("energy",Vector4(left,right,_chord,_growth))
	if _growth<1.0 and (left>0.0 or right>0.0 or _chord>0.0):
		var aim: Vector3 = game.skills.direction if game.skills.winding>0 else game.facing
		# Follow the cast, even when approaching a seam from its far end.
		vein.set_shader_parameter("phase",-game.time if aim.dot(other.position-position)<0 else game.time)


func _sense(game, enabled: bool) -> bool:
	_attuned = false
	_acid_target = false
	if rooted or not enabled:
		return false
	if husk:
		_attuned = game.acid
		if _attuned and game.shot_cd<=0.0 and game.cast<=0.4 and game.sip<=0:
			# The amber skin catches the same foreground ray as a spit.
			var start: Vector3 = game.player.position+game.OFFSET
			_acid_target = game._ray(start,start+game.facing*30.0,13).get("collider")==husk
		return false
	var skill = game.skills
	_attuned = skill.active==1
	if not _attuned:
		return false
	if skill.winding>0:
		return skill.reaches(skill.origin,skill.direction,global_position)
	if skill.cooldowns[1]>0 or not game.player.is_on_floor() or game.sip>0:
		return false
	return skill.reaches(game.player.position,game.facing,global_position)


func pose(time: float, dt: float, reached := false, joined := false) -> void:
	if _growth>=1.0 and _flash<=0:
		return
	_lit = move_toward(_lit,float(_attuned),dt*3.4)
	_focus = move_toward(_focus,float(reached or _acid_target),dt*9.5)
	_chord = move_toward(_chord,float(joined),dt*7.0)
	if rooted:
		_growth = minf(1.0,_growth+dt*1.95)
	_flash = maxf(0.0,_flash-dt*1.84)
	var f := smoothstep(0.0,1.0,_growth)
	var breath := 0.5+0.5*sin(3.2*time)
	var size := Vector3(1,0.94+0.075*breath,1)*(1.0+_flash*0.21)
	if husk:
		_amber.scale = size*(1.0+_focus*0.14)
	_purple.visible = not husk and f<1.0
	_purple.scale = size*maxf(0.01,1.0-f)*Vector3(1.+0.26*_focus,0.8+0.2*_lit+0.29*_chord,1.)
	_jade.visible = f>0
	_jade.scale = Vector3(0.02+0.98*f,0.02+0.98*f+sin(PI*f)*0.28,0.02+0.98*f)
	_jade.rotation.y = -0.75*(1.0-f)
	var hue := Color("afff30") if husk else Color("ab67ff")
	var shine := _lit*(0.30+0.24*breath)+_focus*(0.76 if husk else 0.32)+_chord*0.4
	_glint.set_shader_parameter("hue",Color(hue.lerp(OPEN[2],f),0.11+0.72*shine+0.5*_flash+0.21*f))
	_spill.set_shader_parameter("hue",Color(hue,shine*(1.-f)))
	_spill.set_shader_parameter("chord",_focus if husk else _chord)
	_spill.set_shader_parameter("phase",time)


func _fan(palette: Array, count: int, spread: float, height: float, width: float) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var phase := sin(position.x+position.z*2.7)
	for i in count:
		var ray := Vector3.RIGHT.rotated(UP,TAU*i/count+0.18*phase)
		var point := ray*spread*(0.9+0.11*cos(phase+i*1.6))+UP*height*(0.62+0.18*sin(2.4*i+1.6))
		# Keep the dormant bud's three blades legible from a distance.
		if count==2:
			point = ray*spread+UP*height*(0.68+0.09*i)
		_blade(mesh,palette,ray*0.14,point,width)
	_blade(mesh,palette,Vector3.ZERO,UP*height+Vector3.RIGHT*0.065*phase,width*1.28)
	for i in 6:
		var axis := Vector3.RIGHT.rotated(UP,TAU*i/6.0+phase)
		var tip := axis*(0.41+0.1*sin(i*1.7))+UP*(0.19+0.093*cos(i*2.3))
		_blade(mesh,palette,axis*0.245,tip,0.105)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	var fan := MeshInstance3D.new()
	fan.mesh = mesh.commit()
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(fan)
	return fan


# A closed prism with its foot buried in the cluster. The old blades
# tapered to separate points, leaving triangles of light through the fan.
func _blade(mesh: SurfaceTool, palette: Array, foot: Vector3, tip: Vector3, width: float) -> void:
	var axis := foot.direction_to(tip)
	var center := foot.lerp(tip,0.69)
	var ray := Vector3.BACK.slide(axis).normalized()*width
	var sides := 5
	for i in sides:
		var a := TAU*i/sides
		var b := TAU*((i+1)%sides)/sides
		var root_a := foot+Vector3.BACK.rotated(UP,a)*width*0.86
		var root_b := foot+Vector3.BACK.rotated(UP,b)*width*0.86
		var high_a := center+ray.rotated(axis,a)
		var high_b := center+ray.rotated(axis,b)
		var shade: Color = palette[1].darkened(0.14+0.14*sin(i*2.5+1.))
		mesh.set_color(palette[0])
		for p in [foot,root_b,root_a,root_a,root_b]:
			mesh.add_vertex(p)
		mesh.set_color(shade)
		mesh.add_vertex(high_b)
		mesh.add_vertex(high_b)
		mesh.add_vertex(high_a)
		mesh.set_color(palette[0])
		mesh.add_vertex(root_a)
		mesh.set_color(shade.lerp(palette[2],0.15+0.23*float(i%2)))
		mesh.add_vertex(high_a)
		mesh.add_vertex(high_b)
		mesh.set_color(palette[2])
		mesh.add_vertex(tip)
