extends RefCounted
## One world-space index for the entire ascent, including moving bridge pieces.
## A footprint is in every cell it reaches, so a clump only needs one lookup.

const CELL := 2.5
const BUG_REACH := [1.09, 0.96, 1.15]

class Foot:
	var at: Vector3
	var reach: float
	var travel: Vector2
	var strength: float

var _cells := {}
var _previous := {}
var _current := {}


func _active(node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion() \
		and node.is_visible_in_tree() and node.can_process()


func capture(game, delta: float) -> void:
	_cells.clear()
	# Only consecutive sightings count. IDs don't keep removed actors alive.
	_previous = _current
	_current = {}
	# Hero first: equal pressures keep the hero's direction.
	if game.health > 0 and _active(game.player) and _active(game.slime):
		_add(game.player, 0.93, delta)
	for ally in game.family:
		if _active(ally):
			_add(ally, 0.30 + 0.63 * ally.scale.x, delta)
	for bug in game.bugs:
		if bug and bug.life > 0 and not bug.eaten and _active(bug.body) and _active(bug.model) and bug.body.collision_layer:
			_add(bug.body, BUG_REACH[bug.kind], delta)
	var heart = game.heart
	if _active(heart) and heart.life > 0 and _active(heart.bulb) and _active(heart.flower) and heart.bulb.collision_layer:
		_add(heart.bulb, heart.CONTACT + 0.46, delta)


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())


func _add(actor: Node3D, reach: float, delta: float) -> void:
	var id := actor.get_instance_id()
	var at := actor.global_position
	var foot: Foot = _previous.get(id)
	if not foot:
		foot = Foot.new()
		foot.at = at
	_current[id] = foot
	var step := at - foot.at
	foot.at = at
	foot.reach = reach
	foot.travel = Vector2(step.x, step.z)
	# A render frame can be shorter than the physics tick that moved the body.
	var speed := foot.travel.length() / maxf(delta, 1.0 / Engine.physics_ticks_per_second)
	if delta <= 0.0 or speed > 11.0 or step.length_squared() > 1.0:
		speed = 0.0  # Respawn or change of island, not a step.
	foot.strength = clampf((speed - 0.1) / 4.1, 0.0, 1.0)
	var center := Vector2(at.x, at.z)
	var start := center - foot.travel if foot.strength > 0.0 else center
	var low := _cell(center.min(start) - Vector2.ONE * reach)
	var high := _cell(center.max(start) + Vector2.ONE * reach)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(foot)


func root_cell(root: Vector3) -> Vector2i:
	return _cell(Vector2(root.x, root.z))


# A footprint was expanded into every cell it reaches by _add. Each clump
# belongs to just one cell. Keep recovering clumps in the same set.
func collect(beds: Dictionary, active: Dictionary) -> void:
	for cell in _cells:
		var bed = beds.get(cell)
		if bed:
			for i in bed:
				active[i] = true


func sample(root: Vector3) -> Vector3:
	var nearby = _cells.get(root_cell(root))
	if not nearby:
		return Vector3.ZERO
	# Use maximum pressure, never sum or cancel two opposing footprints.
	var best := Vector3.ZERO
	for foot: Foot in nearby:
		var height := absf(root.y - foot.at.y)
		var across := Vector2(root.x - foot.at.x, root.z - foot.at.z)
		if height >= 0.5 or across.length_squared() >= foot.reach * foot.reach:
			continue
		var radial := 1.0 - smoothstep(0.25 * foot.reach / 0.93, foot.reach, across.length())
		var press := radial * (1.0 - smoothstep(0.12, 0.5, height))
		if press > best.z:
			best = Vector3(across.x, across.y, press)
			if press == 1.0:
				break
	return best


## World X/Z unit direction and strength. A stationary foot can press grass
## indefinitely, but only actual travel close to the floor can scatter leaves.
func sweep(root: Vector3) -> Vector3:
	var nearby = _cells.get(root_cell(root))
	if not nearby:
		return Vector3.ZERO
	var best := Vector3.ZERO
	for foot: Foot in nearby:
		if foot.strength <= best.z:
			continue
		var height := absf(root.y - foot.at.y)
		if height >= 0.30:
			continue
		# Closest point on this step, even if an entire leaf was crossed in one frame.
		var gap := Vector2(root.x - foot.at.x, root.z - foot.at.z)
		var t := clampf(-gap.dot(foot.travel) / foot.travel.length_squared(), 0.0, 1.0)
		gap += foot.travel * t
		var distance := gap.length() / foot.reach
		var force := foot.strength * (1.0 - smoothstep(0.06, 0.30, height)) * (1.0 - smoothstep(0.10, 1.0, distance))
		if force <= best.z:
			continue
		# The centre is carried forward, the sides fan away from the track.
		var forward := foot.travel.normalized()
		var side := gap - forward * gap.dot(forward)
		var direction := (forward + side * (2.6 / foot.reach)).normalized()
		best = Vector3(direction.x, direction.y, force)
	return best
