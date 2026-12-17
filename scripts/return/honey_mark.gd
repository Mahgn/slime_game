extends Node3D

const PodMesh = preload("res://scripts/return/honey_pod.gd").PodMesh


func build(_game) -> void:
	# Attached to the inner edge of the right wing case, so it lifts with it.
	position = Vector3(0.105, 0.248, -0.138)
	var skin := PodMesh.new()
	_leaf(skin)
	_drop(skin, Vector3.ZERO, Vector3(0.112, 0.095, 0.123))
	_drop(skin, Vector3(0.155, -0.005, 0.098), Vector3(0.061, 0.069, 0.072))
	var mark := MeshInstance3D.new()
	mark.mesh = skin.finish()
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)


func _leaf(skin: PodMesh) -> void:
	# A folded blade with a pale vein and an upturned tip.
	const RIBS := [-1.0, -0.87, -0.07, -0.055, 0.055, 0.07, 0.85, 1.0]
	const TINT := [
		Color("ffc229"), Color("fff875"), Color("ffce15"), Color("fffed1"),
		Color("fffed1"), Color("ff950a"), Color("ffda0c"), Color("fff863")
	]
	for row in 21:
		var t := row / 20.0
		var arch := sin(t * PI)
		var spine := Vector3(0.09 * arch, 0.53 * t + 0.067 * sin(t * TAU), -0.76 * t)
		var width := 0.245 * pow(maxf(0.0, arch), 0.76) * smoothstep(0.06, 0.38, t)
		width += 0.018 * (1.0 - t)
		var twist := 0.03 + 0.33 * t
		var side := Vector3(cos(twist), -sin(twist), 0.0)
		for col in RIBS.size():
			var u: float = RIBS[col]
			var p := spine + side * width * u
			p.y += width * (0.32 * absf(u) + 0.08 * u * sin(10.0 * t))
			p.z -= width * u * u * 0.27
			var shade := Color("bd5410").lerp(TINT[col], smoothstep(0.0, 0.36, t))
			skin.point(p, shade, row, col, RIBS.size())


func _drop(skin: PodMesh, center: Vector3, radii: Vector3) -> void:
	var light := Vector3(0.54, 0.8, 0.26).normalized()
	for row in 13:
		var lat := PI * (row / 12.0 - 0.5)
		for col in 17:
			var a := TAU * col / 16.0
			var normal := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
			var sun := maxf(normal.dot(light), 0.0)
			var shade := Color("b8460e").lerp(Color("ffb509"), smoothstep(0.0, 0.75, sun))
			shade = shade.lerp(Color("fffc9a"), smoothstep(0.64, 0.95, sun))
			shade = shade.lerp(Color.WHITE, smoothstep(0.9, 0.97, sun))
			skin.point(center + normal * radii, shade, row, col, 17)
