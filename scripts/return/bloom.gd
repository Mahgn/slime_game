extends Node3D

## One transparent surface per moving effect. All times are local to the node,
## including the glints and trails. No independent shader clock or emitters.
const JELLY := Color("40f4de")
const ACID := Color("d2ff48")
const PEARL := Color("ffffdf")
var _ink := ShaderMaterial.new()


func _init() -> void:
	_ink.shader = preload("res://shaders/return/glaze.gdshader")


func burst(at: Vector3, color: Color, size: float = 1.0) -> void:
	_spawn(at, 0.38, _splash.bind(color, size))


func _spawn(at: Vector3, duration: float, painter: Callable) -> Brush:
	var fx := Brush.new()
	fx.mesh = fx.geometry
	fx.material_override = _ink
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.position = at
	fx.duration = duration
	fx.painter = painter
	add_child(fx)
	fx.paint()
	return fx


class Brush extends MeshInstance3D:
	var geometry := ImmediateMesh.new()
	var duration: float
	var painter: Callable
	var age := 0.0
	var right := Vector3.RIGHT
	var up := Vector3(0, 0.788, -0.616)

	func _process(delta: float) -> void:
		age += delta
		if duration > 0.0 and age >= duration:
			queue_free()
			return
		paint()

	func paint() -> void:
		var camera := get_viewport().get_camera_3d()
		if camera:
			right = camera.global_basis.x
			up = camera.global_basis.y
		geometry.clear_surfaces()
		geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		painter.call(self)
		geometry.surface_end()

	func vertex(p: Vector3, color: Color, uv := Vector2(3, 3)) -> void:
		geometry.surface_set_uv(uv)
		geometry.surface_set_color(color)
		geometry.surface_add_vertex(p)

	# Two cross sections of a ribbon. The outer and inner edges may have
	# different colours, e.g. a luminous tip with a transparent wake.
	func band(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
			outer: Color, inner: Color) -> void:
		vertex(a, outer)
		vertex(b, inner)
		vertex(c, outer)
		vertex(c, outer)
		vertex(b, inner)
		vertex(d, inner)

	func disc(at: Vector3, radius: float, color: Color, soft := false, sides := 12) -> void:
		var rim := Color(color, 0.0) if soft else color
		var a := at + right * radius
		for i in range(1, sides + 1):
			var angle := TAU * i / sides
			var b := at + (right * cos(angle) + up * sin(angle)) * radius
			vertex(at, color)
			vertex(a, rim)
			vertex(b, rim)
			a = b

	func glint(at: Vector3, radius: float, color: Color) -> void:
		var x := right * radius
		var y := up * radius
		band(at + y, at - x * 0.16, at + x * 0.16, at - y, color, color)
		band(at + y * 0.16, at - x * 0.72, at + x * 0.72, at - y * 0.16, color, color)

	# Position the long axis in the image plane. Keep the UV light direction
	# fixed in camera space even when a droplet turns back towards the hero.
	func bead(at: Vector3, radius: float, color: Color, axis := Vector3.RIGHT, stretch := 1.0) -> void:
		var view := right.cross(up)
		var heading := axis.slide(view).normalized()
		if heading.is_zero_approx():
			heading = right
		var x := heading * (radius * stretch)
		var y := view.cross(heading) * radius
		var u := Vector2(right.dot(heading), up.dot(heading))
		var v := Vector2(-u.y, u.x)
		vertex(at - x - y, color, -u - v)
		vertex(at + x - y, color, u - v)
		vertex(at - x + y, color, -u + v)
		vertex(at - x + y, color, -u + v)
		vertex(at + x - y, color, u - v)
		vertex(at + x + y, color, u + v)

	func drop(at: Vector3, radius: float, color: Color, tail: Vector3) -> void:
		var cross_axis := tail.cross(right.cross(up)).normalized() * radius
		vertex(at + cross_axis, color)
		vertex(at - cross_axis, color)
		vertex(at + tail, Color(color, color.a * 0.18))
		disc(at, radius, color, false, 9)
		disc(at + (up - right) * radius * 0.33, radius * 0.38, Color(PEARL, color.a), false, 7)


func _splash(fx: Brush, color: Color, size: float) -> void:
	var t := fx.age / fx.duration
	var spread := 1.0 - pow(1.0 - t, 3)
	var fade := 1.0 - smoothstep(0.31, 1.0, t)
	var flash := 1.0 - smoothstep(0.0, 0.41, t)
	if flash > 0.0:
		fx.disc(Vector3.ZERO, size * 0.96, Color(color, 0.83 * flash), true, 20)
		fx.glint(Vector3.ZERO, size * 0.59 * flash, PEARL)
	for i in range(13):
		var angle := i * 2.39996
		var ray := fx.right * cos(angle) + fx.up * sin(angle)
		var speed := 0.53 + 0.31 * absf(cos(i * 3.9))
		var offset := ray * (0.04 + speed * spread)
		offset += Vector3.UP * (0.88 * t - 1.32 * t * t)
		var radius := size * fade * (0.042 + 0.06 * absf(sin(i * 5.3)))
		if i % 3 == 2:
			fx.glint(offset * size, radius * (1.5 + 0.6 * sin(t * TAU + i)), Color(PEARL, fade))
		else:
			var tail := (-ray * 0.37 * (1.0 - t) + Vector3.UP * t * 0.12) * size * fade
			fx.drop(offset * size, radius, Color(color, fade), tail)
