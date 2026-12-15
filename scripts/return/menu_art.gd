extends Control
## Painted in the same 1280 × 720 space as the menu contents.
const GOLD := Color("f5cb83")
const LIGHT := Color("fff0b7")
# Wings share their outline with the visitor in the garden.
const FORE := [Vector2(0,0), Vector2(4,-8), Vector2(11,-12), Vector2(16,-12.5),
		Vector2(15,-7), Vector2(12,-2), Vector2(7,0.5)]
const HIND := [Vector2(0,0), Vector2(8,-1), Vector2(11,2), Vector2(10,6),
		Vector2(6,7), Vector2(4,10), Vector2(3,5)]
var beat := 0.0
var flight: Tween
var hovering := false
var target := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)

func follow(point: Vector2, live: bool) -> void:
	hovering = live
	set_process(live)
	if target == point:
		return
	if flight:
		flight.kill()
	if live and target != Vector2.ZERO:
		flight = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flight.tween_property(self, "position", point, 0.16)
	else:
		position = point
	target = point

func _process(delta: float) -> void:
	beat += delta
	queue_redraw()

func _draw() -> void:
	var flutter := 0.0
	if hovering:
		flutter = (0.5 + 0.5 * sin(beat * 13.0)) * (0.24 + 0.76 * pow(maxf(sin(beat * 2.3), 0.0), 4))
	var scale_factor := 1.0 if hovering else 0.64
	draw_set_transform(Vector2(0, 1.5 * sin(beat * 3.3)), 0.27, Vector2.ONE * scale_factor)
	for side in [-1, 1]:
		for outline in [HIND, FORE]:
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for p: Vector2 in outline:
				points.append(Vector2(p.x * side * (1.0 - 0.54 * flutter), p.y - p.x * flutter * 0.29))
				colors.append(Color("ff9c36").lerp(Color("fffbd3"), p.length() / 19.0))
			draw_polygon(points, colors)
			draw_polyline(points, Color(LIGHT, 0.56), 0.85, true)
	draw_line(Vector2(0, -3), Vector2(0, 4), LIGHT, 2.0, true)
	draw_circle(Vector2(0, -3), 1.6, LIGHT, true, -1, true)

static func shade(in_game: bool, expanded: bool) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 512
	texture.height = 1
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.21, 0.39, 0.59, 1.0])
	var ink := Color("07192b")
	gradient.colors = PackedColorArray([Color(ink, 0.91), Color(ink, 0.72), Color(ink, 0.29), Color(ink, 0.03), Color(ink, 0)])
	if expanded:
		gradient.colors = PackedColorArray([Color(ink, 0.97), Color(ink, 0.94), Color(ink, 0.85), Color(ink, 0.22), Color(ink, 0.06)])
	if in_game:
		for i in gradient.get_point_count():
			var c := gradient.get_color(i)
			gradient.set_color(i, Color(c, lerpf(c.a, 1.0, 0.49)))
	texture.gradient = gradient
	return texture

static func knob(diameter: int) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = diameter
	texture.height = diameter
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.53, 0.55, 0.69, 0.74, 0.89, 1.0])
	gradient.colors = PackedColorArray([LIGHT, GOLD, Color("453929"), Color("453929"), GOLD, LIGHT, Color(LIGHT, 0)])
	texture.gradient = gradient
	return texture
