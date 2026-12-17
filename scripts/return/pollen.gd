extends Node3D
## A draught of light passed from one living thing to another.
const Dawn = preload("res://scripts/return/dawn_garden.gd")
var _trail: Array[MeshInstance3D] = []


func build(game, color := Color(1.0,0.64,0.15)) -> void:
	hide()
	var speck := Dawn.firefly(color)
	for i in 9:
		var point := MeshInstance3D.new()
		point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		point.mesh = speck
		add_child(point)
		_trail.append(point)
	var halo: Node3D = game.world.halo(Vector3.ZERO,Color(color,0.65),1.53)
	halo.reparent(self,false)


func fly(game, a: Vector3, b: Vector3, t: float, height: float, bow := 0.31, strength := 1.0) -> void:
	show()
	var lift := Vector3(bow,height,0.0)*4.0
	position = a.lerp(b,t)+lift*t*(1.0-t)
	for i in _trail.size():
		var point := _trail[i]
		var u := t-0.021*i
		point.visible = u>=0.0 and (t<1.0 or i==0)
		if not point.visible:
			continue
		var size := 3.08+0.30*sin(game.time*11.0) if i==0 else 1.65-0.17*i
		point.basis = game.eye.global_basis.scaled(Vector3.ONE*size*strength)
		point.position = a.lerp(b,u)+lift*u*(1.0-u)-position
