extends RefCounted
## Plan coordinates, clockwise in XZ. Short straight runs seat the bridges,
## the spring lips and the marked jump lanes. Everything else can turn.

const CAUSEWAY := [
	2.2,2.95, 2.7,2.82, 3.05,2.49, 3.47,2.43, 3.58,2.68, 3.9,2.51,
	4.72,2.7, 5.18,3.04, 5.6,2.96, 5.6,5.75, 4.93,5.51, 4.74,5.64,
	4.13,5.55, 3.69,5.32, 3.46,5.37, 3.21,5.63, 2.68,5.79, 2.2,5.59]
const FALLS := [
	8.8,-3.04, 9.16,-3.35, 11.97,-3.35, 12.22,-3.16, 12.18,-2.62,
	12.51,-2.29, 12.36,-2.13, 12.62,-1.86, 12.71,-1.2, 12.25,-0.4,
	8.83,-0.4, 8.67,-0.89, 8.85,-1.24, 9.17,-1.36, 9.09,-1.72,
	8.78,-1.96, 8.63,-2.63, 8.88,-2.75]
const SPUR := [
	5.28,-7.9, 5.5,-8.12, 5.68,-7.98, 6.03,-8.25, 6.25,-8.19,
	6.25,-5.92, 6.38,-5.79, 6.38,-5.29, 6.03,-5.16, 5.79,-5.36,
	5.57,-5.21, 5.28,-5.54]

const LOOKOUT := [
	-6.78,2.77, -6.13,1.96, -4.74,1.48, -3.69,1.67, -2.72,1.19,
	-1.98,0.88, -0.46,1.03, 0.63,1.68, 0.94,2.27, 2.2,2.85,
	2.2,5.78, 1.46,6.12, 0.9,6.93, -0.12,7.03, -1.3,6.76,
	-2.65,7.65, -4.48,7.65, -5.38,7.13, -5.6,6.12, -6.67,5.6,
	-7.12,4.76, -6.68,3.8]
const CLEARING := [
	5.6,2.65, 6.09,2.1, 6.02,1.05, 6.96,0.08, 7.79,-0.36, 8.44,-0.4,
	12.51,-0.4, 13.3,-0.05, 14.33,0.07, 15.18,1.06, 15.32,2.4,
	14.96,3.48, 15.39,4.14, 16.03,4.69, 15.78,6.44, 14.97,7.24,
	14.5,7.33, 13.79,8.2, 12.02,8.2, 10.77,7.54, 9.56,7.32,
	8.6,8.12, 7.37,7.96, 6.38,7.13, 6.23,6.36, 5.6,5.96]
const LEDGE := [
	6.25,-8.29, 6.85,-8.93, 7.34,-10.51, 8.54,-11.03, 9.41,-10.91,
	10.43,-10.23, 11.57,-10.1, 12.91,-10.64, 14.18,-10.32,
	15.17,-9.11, 14.75,-7.89, 15.19,-7.13, 14.58,-6.32, 13.22,-5.7,
	12.4,-4.7, 9.02,-4.7, 8.84,-4.91, 8.67,-4.7, 7.47,-4.7, 6.25,-5.92]
const ARCH := [
	-3.91,-9.7, -0.1,-9.7, 0.65,-9.06, 1.9,-9.24, 3.13,-8.85,
	4.0,-8.25, 4.0,-5.09, 3.31,-4.35, 3.68,-3.15, 3.28,-1.89,
	2.04,-1.37, 1.16,-0.3, -0.54,-0.3, -1.66,-1.21, -2.69,-1.7,
	-3.83,-1.58, -4.87,-0.98, -5.88,-1.56, -6.3,-2.62, -5.91,-3.33,
	-6.26,-4.76, -5.53,-5.86, -5.72,-7.14, -4.59,-8.21]
const REEDS := [
	-7.14,3.62, -6.87,2.19, -6.11,1.23, -5.13,1.07, -4.3,1.59, -3.08,1.38,
	-1.91,0.77, -0.76,1.08, -0.48,2.01, 0.25,2.58, 0.25,6.05,
	-0.24,6.57, -0.22,7.65, -4.45,7.65, -5.16,7.13, -6.58,7.08,
	-7.04,6.21, -6.68,5.29, -7.33,4.57]
const REEF := [
	5.6,2.57, 6.02,1.37, 6.91,0.68, 7.82,0.55, 8.33,-0.4,
	12.07,-0.4, 12.68,0.05, 13.65,-0.42, 14.42,-0.18, 15.14,0.88,
	14.67,2.04, 14.93,3.22, 15.77,4.17, 15.63,5.79, 14.37,6.83,
	13.74,8.2, 11.97,8.2, 11.02,7.33, 9.89,7.17, 8.63,8.02,
	7.41,7.9, 6.72,7.29, 6.55,6.36, 5.6,6.01]
const SANCTUARY := [
	6.47,-13.66, 7.11,-14.74, 8.52,-14.81, 9.48,-15.6, 13.34,-15.6,
	14.02,-15.21, 15.28,-15.11, 16.04,-14.11, 15.62,-12.78, 16.28,-12.06,
	15.72,-10.96, 14.5,-10.53, 14.01,-9.4, 10.26,-9.4, 9.73,-10.12,
	8.73,-9.61, 7.54,-9.96, 6.99,-10.94, 7.45,-11.86, 6.74,-12.59]
const CHIME := [
	-2.2,-9, 2.2,-9, 3.47,-8.5, 4.67,-8.71, 5.61,-7.45, 5.21,-6.15,
	6.46,-5.05, 6.8,-3.21, 5.85,-1.77, 6.5,-0.34, 6.5,3.54,
	5.77,4.6, 6.39,5.51, 6.1,6.94, 4.11,7.04, 2.26,9,
	-2.19,9, -3.12,7.92, -4.43,7.21, -5.71,7.15, -6.75,6.09,
	-6.33,4.98, -5.55,3.46, -6.5,1.93, -6.5,-1.95, -6.09,-3.19,
	-6.97,-4.82, -6.54,-6.06, -5.13,-6.69, -4.36,-8.03]
const WEST_CHIME := [
	-29.1,-3.69, -27.54,-4.36, -26.73,-6.17, -25.19,-6.95, -23.82,-6.57,
	-21.81,-7.32, -19.28,-7.24, -18.3,-6.15, -18.63,-4.29, -17.51,-3.48,
	-16.5,-2, -16.5,1.88, -17.95,2.8, -18.72,4.94, -20.31,5.35,
	-21.27,4.83, -23.16,5.18, -24.44,6.12, -26.28,6.71, -27.8,6.03,
	-28.13,4.66, -29.59,3.86, -29.93,2.71, -29.04,0.6, -29.81,-1.35]
const EAST_CHIME := [
	16.5,-3.53, 17.48,-4.35, 18.18,-6.76, 19.57,-7.37, 21.6,-6.64,
	23.04,-7.06, 25.9,-7.44, 27.1,-6.68, 27.32,-5.31, 29.41,-4.19,
	29.83,-2.88, 29.12,-1.77, 28.95,-0.21, 29.89,1.17, 29.51,2.96,
	28.45,3.54, 27.15,5.72, 25.54,6.61, 23.83,6.13, 22.09,6.91,
	20.26,6.63, 19.02,5.39, 19.23,3.91, 18.4,2.22, 16.5,0.33]


static func trace(coords: Array) -> PackedVector2Array:
	var rim := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		rim.append(Vector2(coords[i], coords[i + 1]))
	return rim


# One arc between neighbouring compass points. X advances towards the next
# shore, Y measures distance along the current one. Varying both lets a cape
# turn back into a cove. The last two arcs straddle the slanting reef bridge.
const ARCS := [
	[0.42,0.87, 0.59,0.88, 0.76,0.74, 0.84,0.56, 1.03,0.43],
	[0.38,1.08, 0.58,1.03, 0.86,0.78, 0.91,0.61, 0.83,0.43],
	[0.43,0.91, 0.58,0.67, 0.76,0.62, 0.97,0.64, 1.1,0.39],
	[0.43,0.78, 0.62,0.71, 0.76,0.53, 0.84,0.35],
	[0.36,0.92, 0.55,0.87, 0.71,1.02, 0.89,0.88, 0.98,0.62, 0.87,0.42],
	[0.44,1.05, 0.67,0.92, 0.72,0.69, 0.62,0.54, 0.78,0.4],
	[0.39,0.84, 0.63,0.92, 0.81,0.89, 0.98,0.68, 0.96,0.46],
	[0.44,0.75, 0.57,0.74, 0.72,0.88, 0.91,0.75, 1.09,0.54, 1.04,0.38],
	[0.43,0.95, 0.58,0.94, 0.74,0.87, 0.82,0.76, 0.86,0.51, 1.04,0.4],
	[0.41,1.03, 0.63,0.99, 0.87,0.87, 0.98,0.65, 0.91,0.44],
	[0.35,1.06, 0.61,0.96, 0.87,0.79, 0.98,0.47],
	[0.42,0.93, 0.61,0.97, 0.86,0.94, 0.96,0.7, 0.99,0.46],
]


# A landing is shared by meshes that can be built in either order. Derive
# the same cut from its world centre, even under a rotated bridge pivot.
const HALF_WIDTH := 1.625

static func joint(world: Vector2) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i((world * 100.0).round()))
	var sign_y := -1.0 if rng.randi() % 2 else 1.0
	var line := PackedVector2Array([Vector2(-HALF_WIDTH, 0)])
	for q in [Vector2(-1.16,-0.17),Vector2(-0.49,0.31),Vector2(0.23,0.22),
			Vector2(0.64,-0.29),Vector2(1.23,-0.16)]:
		line.append(Vector2(q.x+rng.randf_range(-0.14,0.14),sign_y*q.y*rng.randf_range(0.72,1.22)))
	line.append(Vector2(HALF_WIDTH, 0))
	return line


static func stitch(rim: PackedVector2Array, center: Vector2, normal: Vector2, origin: Vector3) -> void:
	var tangent := -normal.orthogonal()
	for i in rim.size():
		var closest := Geometry2D.get_closest_point_to_segment(center,rim[i],rim[(i+1)%rim.size()])
		if closest.distance_squared_to(center) < 0.000001:
			var line := joint(Vector2(origin.x,origin.z)+center)
			for j in line.size():
				rim.insert(i+1+j,center+tangent*line[j].x+normal*line[j].y)
			return
	assert(false, "Missing landing at %s" % center)


# Starting at north, clockwise. Uppercase docks interlock with rising
# stones. Lowercase docks stay flat for a leaf or ferry.
static func bank(center: Vector2, half: Vector2, docks: String, arcs: Vector4i,
		ferry: String, origin: Vector3) -> PackedVector2Array:
	var rim := PackedVector2Array()
	const DIR := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	const TIPS := [0.85, 1.09, 0.74, 1.02, 0.9, 0.8, 1.04, 0.94]
	for i in 4:
		var side := "NESW"[i]
		var normal: Vector2 = DIR[i]
		var tangent: Vector2 = DIR[(i + 1) % 4]
		var start := half * normal
		var end := half * tangent
		if side in docks.to_upper():
			var pad := 2.85 if side == "W" and side in ferry else (3.2 if side in ferry else 1.93)
			rim.append(center + start - tangent * pad)
			rim.append(center + start + tangent * pad)
			if side in docks:
				var offset := Vector2.DOWN if side == "W" and side in ferry else Vector2.ZERO
				stitch(rim, center + start + offset, normal, origin)
		else:
			var tip: float = TIPS[(arcs[i] + arcs[(i + 3) % 4] * 3) % TIPS.size()]
			rim.append(center + start * tip)
		var arc: Array = ARCS[arcs[i]]
		for j in range(0, arc.size(), 2):
			rim.append(center + end * arc[j] + start * arc[j + 1])
	return rim


static func distance_to_edge(p: Vector2, rim: PackedVector2Array) -> float:
	var best := INF
	for i in rim.size():
		var q := Geometry2D.get_closest_point_to_segment(p, rim[i - 1], rim[i])
		best = minf(best, q.distance_squared_to(p))
	return sqrt(best)
