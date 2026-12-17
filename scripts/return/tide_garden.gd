extends "res://scripts/return/echo_garden.gd"
## Reef banks bend around the two hidden coves at opposite ends of the west channel.

const CENTERS := [
	Vector3.ZERO, Vector3(0,0,-25), Vector3(-27,0,-25), Vector3(-27,0,-51),
	Vector3(0,0,-51), Vector3(27,0,-51), Vector3(27,0,-76), Vector3(0,0,-76),
	Vector3(-27,0,0), Vector3(-27,0,-76)
]
const HALF := [
	Vector2(8,8), Vector2(9,8), Vector2(8,9), Vector2(8,7),
	Vector2(9,9), Vector2(9,8), Vector2(9,8), Vector2(8,8),
	Vector2(6,7), Vector2(7,7)
]


func _lay_reef() -> void:
	spring_sites = []
	tapered = true
	light_corner = Vector2(-60,-86)
	light_span = 100.0
	var hues := ["71c2ce","639db7","498d97","abbf99","88a2c6","4f9fa3","a288a2","e7bc8c","bf92a7","84cacf"]
	var safes := [Vector3(0,0,5.75),Vector3(0,0,-18.5),Vector3(-20.5,0,-25),
		Vector3(-27,0,-45.5),Vector3(-7,0,-51),Vector3(19.2,0,-51),
		Vector3(27,0,-70),Vector3(5,0,-76),Vector3(-27,0,-5),Vector3(-27,0,-71)]
	const DOCKS := ["NS","SW","NES","NES","eW","Nw","SW","NE","N","S"]
	const COASTS := [Vector4i(6,1,3,8),Vector4i(8,0,3,9),Vector4i(9,8,0,6),Vector4i(9,2,3,9),
		Vector4i(8,3,2,11),Vector4i(6,0,7,9),Vector4i(1,8,3,9),Vector4i(8,3,2,6),
		Vector4i(7,3,0,6),Vector4i(9,10,6,1)]
	for i in CENTERS.size():
		var p: Vector3 = CENTERS[i]
		await terrace(p.x,p.z,HALF[i].x*2,HALF[i].y*2,Color(hues[i]),DOCKS[i],COASTS[i],safes[i])
	# Keep the middle of every bank free, including the hidden landings.
	await _pace()
	await _tree(Vector3(5.3,0,-6.8),1.1,false)
	await _pace()
	_reef(Vector3(-5.4,0,-5.7),1.2)
	await _pace()
	_reef(Vector3(6.7,0,4.6),0.52)
	_lamp(Vector3(-5.9,0,5.25))
	await _pace()
	_tower(Vector3(6,0,-31.1),1.78)
	await _pace()
	_reef(Vector3(-6.7,0,-31.32),1.42)
	await _pace()
	_reef(Vector3(-8,0,-28.96),0.85)
	await _pace()
	_reef(Vector3(6.4,0,-19.29),0.66)
	await _pace()
	await _tree(Vector3(-32.8,0,-32.1),1.14,false)
	await _pace()
	await _tree(Vector3(-29.95,0,-33.1),0.79,false)
	await _pace()
	_reef(Vector3(-21.26,0,-32.7),1.09)
	await _pace()
	_reef(Vector3(-33.71,0,-19.35),0.61)
	await _pace()
	_tower(Vector3(-22,0,-18.48),0.69)
	await _pace()
	_reef(Vector3(-32.9,0,-55.9),0.95)
	await _pace()
	_reef(Vector3(-20.9,0,-56.31),1.46)
	_lamp(Vector3(-33.48,0,-46.47))
	_lamp(Vector3(-23.56,0,-56.41))
	await _pace()
	await _tree(Vector3(6.83,0,-58),1.24,false)
	await _pace()
	_reef(Vector3(4.3,0,-59),1.0)
	await _pace()
	_tower(Vector3(-7.35,0,-54.5),2.02)
	await _pace()
	_reef(Vector3(-5.14,0,-43.29),0.86)
	await _pace()
	_reef(Vector3(33.16,0,-56.79),1.3)
	await _pace()
	await _tree(Vector3(20.3,0,-56.85),1.02,false)
	await _pace()
	_reef(Vector3(19.18,0,-46.71),0.64)
	await _pace()
	_tower(Vector3(33.61,0,-45.67),0.83)
	await _pace()
	_reef(Vector3(20.17,0,-81.56),1.54)
	await _pace()
	_reef(Vector3(34.84,0,-80.29),1.02)
	await _pace()
	await _tree(Vector3(31.67,0,-82.89),1.1)
	await _pace()
	_reef(Vector3(32.75,0,-69.43),0.57)
	await _pace()
	await _tree(Vector3(-5.22,0,-82.27),1.09)
	await _pace()
	_reef(Vector3(5.18,0,-82.13),1.35)
	await _pace()
	_reef(Vector3(-6.71,0,-71.73),0.68)
	_lamp(Vector3(5.11,0,-70.95))
	await _pace()
	_reef(Vector3(-31.44,0,-4.3),1.22)
	await _pace()
	_reef(Vector3(-32.29,0,-1.91),0.8)
	await _pace()
	_reef(Vector3(-23.42,0,-5.61),1.05)
	await _pace()
	await _flowering_tree(Vector3(-31.84,0,-80.47))
	await _pace()
	_reef(Vector3(-22.56,0,-81.1),0.93)
	await _pace()
	_reef(Vector3(-32.46,0,-72.23),0.67)
	for at: Vector3 in [Vector3(-25,0,-17), Vector3(-25,0,-6), Vector3(-25,0,-57), Vector3(-25,0,-70)]:
		await _pace()
		_bellflowers(at)
	# Wet channels break through the coral and split into narrow falls.
	const FOAM := Color("91ffed")
	const SHELL := Color("ffad94")
	await _pace()
	_cascade(3.7,0,1.63,2)
	await _pace()
	_cascade(-30.8,-25,1.24,1)
	await _pace()
	_cascade(-30.3,-51,1.54,0)
	await _pace()
	_cascade(1.7,-51,1.77,3)
	await _pace()
	_meadow(Vector2(4.7,5.6),Vector2(2.5,2.5),FOAM)
	_meadow(Vector2(-5.5,-3.8),Vector2(-2.6,-2.4),SHELL)
	_meadow(Vector2(5.2,-4.7),Vector2(3.2,-2.1),FOAM)
	_meadow(Vector2(-6.3,-29.6),Vector2(-1.9,-28.1),FOAM)
	await _pace()
	_meadow(Vector2(5.0,-20.4),Vector2(3.3,-23.3),SHELL)
	_meadow(Vector2(-31.5,-30.1),Vector2(-28.5,-28.6),FOAM)
	_meadow(Vector2(-31.1,-18.3),Vector2(-30.4,-22.1),SHELL)
	_meadow(Vector2(-20.7,-28.8),Vector2(-22.8,-26.5),SHELL)
	await _pace()
	_meadow(Vector2(-31.1,-46.5),Vector2(-29.6,-48.5),FOAM)
	_meadow(Vector2(-23.6,-55.1),Vector2(-21.7,-53.7),FOAM)
	_meadow(Vector2(3.1,-44.3),Vector2(1.4,-48.3),FOAM)
	_meadow(Vector2(-5.2,-56.8),Vector2(-3.3,-53.7),SHELL)
	await _pace()
	_meadow(Vector2(4.1,-57.7),Vector2(2.4,-53.2),FOAM)
	_meadow(Vector2(21.7,-55.8),Vector2(24.1,-53.2),FOAM)
	_meadow(Vector2(32,-46.7),Vector2(27.8,-48),SHELL)
	_meadow(Vector2(33.3,-79.7),Vector2(30.6,-78.6),SHELL)
	await _pace()
	_meadow(Vector2(21.1,-72.3),Vector2(24.7,-71.6),FOAM)
	_meadow(Vector2(-5.2,-80.8),Vector2(-2.8,-77.6),FOAM)
	_meadow(Vector2(4.5,-72.4),Vector2(2.5,-73.5),SHELL)
	_meadow(Vector2(-30.8,-1.7),Vector2(-29.1,2.7),FOAM)
	await _pace()
	_meadow(Vector2(-23.8,-79.4),Vector2(-22.6,-76.6),SHELL)


func _reef(p: Vector3, size: float) -> void:
	p = _seat(p,0.82*size)
	_reserve(p,0.59*size)
	_contact(p,1.24*size)
	# Keep the shade on the paving, without painting it on the rock above it.
	_outcrop(p,0.62*size,0.24*size,Color("48777230"),true)
	garden.sway(p)
	var growth := RandomNumberGenerator.new()
	growth.seed = hash(p)
	var axis := Vector3.RIGHT.rotated(UP,growth.randf_range(-0.49,0.49))
	var deep := axis.cross(UP)
	var hue := Color("ff7958").lerp(Color("ee76a9"),growth.randf())
	var lean := growth.randf_range(-0.32,0.32)
	var wide := growth.randf_range(0.82,1.15)
	# Author the forks in one local space. The submerged rings of both main
	# stems overlap, then turn away from one another above the holdfast.
	for sign_x: int in [-1,1]:
		var out := axis*sign_x
		var across := out*wide
		var height := growth.randf_range(1.81,2.52)+lean*sign_x
		var crest := across*growth.randf_range(0.26,0.73)+axis*lean+deep*growth.randf_range(-0.47,0.44)
		var spine: Array[Vector3] = [
			-UP*0.085+out*0.05, UP*0.24+out*0.075,
			UP*0.47+across*0.22, UP*(height*0.46)+across*0.31+crest*0.17+deep*sign_x*0.10,
			UP*(height*0.67)+crest*0.65+across*0.13, UP*(height*0.87)+crest+out*0.033,
			UP*height+crest+out*growth.randf_range(-0.17,0.07)]
		_arm(spine,[0.29,0.207,0.158,0.121,0.096,0.064,0.047],size,7,Color("572855"),hue)
		for j in [2,3]:
			# The lower bough is wide and low, the upper one rises behind it.
			var start: Vector3 = spine[j]
			var run := across*growth.randf_range(0.86,1.23)+deep*growth.randf_range(-0.3,0.32)
			var rise := UP*growth.randf_range(0.59,1.29)
			if j==3:
				run = run*0.63-deep*sign_x*0.30
			var fork: Array[Vector3] = [start,start+run*0.37+rise*0.11,
				start+run*0.74+rise*0.35,start+run*0.96+rise*0.67,start+run+rise]
			var root_color := Color("572855").lerp(hue,smoothstep(0.0,0.76,float(j)/6.0))
			_arm(fork,[0.109,0.1,0.079,0.059,0.043],size,6,root_color,hue)
			_sprig(growth,fork[2],-out,size,hue)
			_sprig(growth,fork[3],out,size,hue)
		_sprig(growth,spine[4],-out,size,hue)
		_sprig(growth,spine[5],out,size,hue)
		_sprig(growth,spine[2],deep*sign_x,size,hue.lerp(Color("883268"),0.46))
	# A younger, lighter fork grows towards either the viewer or the cliff.
	var reach := deep*growth.randf_range(-0.38,0.26)+axis*lean*0.52
	var rise := UP*growth.randf_range(1.54,2.13)
	var young: Array[Vector3] = [UP*0.24,rise*0.32+reach*0.66,rise*0.55+reach,
		rise*0.78+reach+axis*0.13,rise+reach*0.89]
	var pearl := hue.lerp(Color("ffb377"),0.54)
	_arm(young,[0.132,0.107,0.085,0.065,0.044],size,6,Color("802852"),pearl)
	_sprig(growth,young[2],axis,size,pearl)
	_sprig(growth,young[3],-axis,size,pearl)
	# Rounded plates overlap the two stems and spill down the sloping rock.
	for i in 6:
		var ray := axis.rotated(UP,i*2.4)
		var r := growth.randf_range(0.41,0.56)
		_plate(p+(ray*0.11+UP*(0.05+i*0.036))*size,ray,r*size,hue.lerp(Color("93438d"),0.54))
	_fringes(p+(deep*0.42-axis*0.11)*size,deep,size)
	halo(p+UP*1.63*size,Color(hue,0.2),3.12*size)


func _sprig(growth: RandomNumberGenerator, start: Vector3, out: Vector3, size: float, hue: Color) -> void:
	var reach := out.rotated(UP,growth.randf_range(-0.8,0.8))*growth.randf_range(0.14,0.38)
	var rise := UP*growth.randf_range(0.19,0.53)
	_arm([start,start+reach*0.56+rise*0.22,start+reach*0.9+rise*0.58,start+reach+rise],
		[0.054,0.046,0.039,0.032],size,5,hue.lerp(Color("883268"),0.26),hue)


func _arm(spine: Array[Vector3], radii: Array[float], size: float, sides: int, base: Color, hue: Color) -> void:
	var bed := garden._plants
	var across := Vector3.RIGHT
	var last := spine.size()-1
	# Transport the same cross-section around each bend. All rings share a
	# wind anchor and each fork starts inside its parent's ring at that height.
	for i in spine.size():
		var tangent := (spine[mini(i+1,last)]-spine[maxi(i-1,0)]).normalized()
		var front := tangent.cross(across).normalized()
		across = front.cross(tangent)
		var core := bed.anchor+spine[i]*size
		var tint := base.lerp(hue,smoothstep(0.0,0.76,float(i)/last))
		if i==last:
			tint = hue.lerp(Color("fff3b6"),0.85)
		var first := bed.points.size()
		for j in sides:
			var a := TAU*j/sides
			var normal := across*cos(a)+front*sin(a)
			var color := tint.lerp(Color("78356f"),clampf(0.20+0.27*normal.x-0.34*normal.y,0.0,0.6))
			var ring := core+normal*radii[i]*size
			bed.point(ring,normal+tangent*(0.48 if i==last else 0.11),color,0.0,core.y)
		if i==last:
			bed.point(core+tangent*radii[i]*size*0.73,tangent,Color("fff6d2"),0.0,core.y)
		for j in sides:
			var n := first+j
			var m := first+(j+1)%sides
			if i:
				bed.quad(n-sides,m-sides,m,n)
			if i==last:
				bed.tri(n,m,first+sides)


# Low scalloped rims. The same growth repeats on the reef, on the outside
# of the pearl beds and beside the waterfalls, without new draw calls.
func _plate(root: Vector3, face: Vector3, radius: float, tint: Color) -> void:
	var bed := garden._plants
	var n := bed.point(root,UP,tint.darkened(0.53))
	for i in 9:
		var u := (i-4)*0.25
		var radial := face.rotated(UP,u*1.33)
		var wave := sin(4.6*i+root.x)
		var d := radius*(1.0-0.47*u*u+wave*0.078)
		var rim := root+(radial+UP*(0.43+wave*0.11))*d
		var a := bed.point(root.lerp(rim,0.82)-UP*0.072*d,UP-radial*0.37,tint)
		bed.point(rim,UP-radial*0.71,tint.lerp(Color("ffe7ae"),0.55))
		if i:
			bed.tri(n,a-2,a)
			bed.quad(a-2,a-1,a+1,a)


func _fringes(root: Vector3, out: Vector3, size: float) -> void:
	root -= UP*0.03
	for i in 7:
		var angle := (i-3)*0.58
		var direction := out.rotated(UP,angle)
		var reach := direction*(0.35+sin(2.4*i)*0.12)*size
		var rise := UP*(0.44+cos(4.75*i)*0.20)*size
		garden._leaf(root,root+reach*0.48+rise*0.73,root+reach+rise,direction.cross(UP)*0.09*size,
			Color("123e56"),Color("53be9d").lerp(Color("a9ebac"),sin(4.33*i)*0.36),true)


func _shell_bed(p: Vector3) -> void:
	# Leave the mouth and its timing ripple fully visible from the approach.
	_reserve(p,1.52)
	for side: int in [-1,1]:
		var axis := Vector3(side,0,0)
		var root := p+axis*1.56+Vector3.FORWARD*(0.75+side*0.11)
		garden.sway(root)
		_fringes(root,axis,1.16+side*0.23)
		for i in (4 if side>0 else 3):
			var angle := side*(0.56-i*0.32)
			var ray := axis.rotated(UP,angle)
			_plate(p+ray*1.49-UP*0.015,ray,0.39+0.088*sin(i*3.94+side),Color("418c88"))


func _spring(index: int, site := Vector4.ZERO, yaw := 0.0) -> void:
	super._spring(index,site,yaw)
	var lip := Vector3(site.x,site.y,site.z)
	var axes := Basis(UP,yaw)
	for side: int in [-1,1]:
		var root := _seat(lip+axes*Vector3(site.w*side*0.54,0,-0.56),0.34)
		var out := axes.x*side
		garden.sway(root)
		_fringes(root,out,0.87+side*0.12)
		_plate(root+axes.z*0.16-UP*0.016,out,0.49,Color("456d89"))
		_plate(root-axes.z*0.22-UP*0.016,out,0.36,Color("418c88"))
