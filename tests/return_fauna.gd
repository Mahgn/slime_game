extends SceneTree
## Exercise the same articulated models used in the garden. Geometry checks
## complement the rendered comparisons: shaders and occlusion need a camera.
const Bug := preload("res://scripts/return/beetle_enemy.gd")
const Stone := preload("res://scripts/return/stone_bloom.gd")
const Shell := preload("res://scripts/return/shellback.gd")
const Flower := preload("res://scripts/return/thunderflower.gd")
const DT := 1.0 / 60.0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _run() -> void:
	var bridge := Bug.new(Vector3.ZERO, Bug.Role.BRIDGE)
	var terrace := Bug.new(Vector3.ZERO, Bug.Role.TERRACE)
	_check(not bridge.model.terrace and terrace.model.terrace, "beetle roles select distinct bodies")
	_exercise(bridge.model, "bridge")
	_exercise(terrace.model, "terrace")
	bridge.body.free()
	terrace.body.free()
	_exercise(Stone.new(), "stone")
	_exercise(Shell.new(), "shell")
	_flower()
	print("FAILED CHECKS ", failures)
	quit(1 if failures else 0)


func _exercise(rig: Node3D, label: String) -> void:
	root.add_child(rig)
	rig.build_beetle()
	var geometry := {}
	for piece: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		var points := PackedVector3Array()
		for surface in piece.mesh.get_surface_count():
			points.append_array(piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		geometry[piece] = points
	var valid := not geometry.is_empty()
	var worst := ""
	var lowest := INF
	var resting := INF
	var heading := Vector3.RIGHT.rotated(Vector3.UP, 0.63)
	var wing_gap := 0.0
	for phase in ["idle", "windup", "cast", "hurt", "down", "absorb"]:
		for tick in 21:
			var u := tick/20.0
			if phase == "down" or phase == "absorb":
				rig.collapse(DT, u if phase == "absorb" else 0.0)
			else:
				rig.pose(DT, heading, u if phase == "windup" else 0.0,
						1.0-u if phase == "cast" else 0.0, u if phase == "hurt" else 0.0,
						Vector3.ZERO, phase == "windup")
			if phase == "windup" and tick == 20:
				_check(rig._body.basis.z.dot(heading) > 0.999, label+" aims at locked target")
			if rig._mouth and phase in ["idle", "windup"] and tick == 20:
				var wings := rig.find_children("Elytron","MeshInstance3D",true,false)
				var gap: float = wings[0].global_position.distance_to(wings[1].global_position)
				if phase == "idle":
					wing_gap = gap
				else:
					_check(gap > wing_gap + 0.15 and rig._mouth.visible, label+" spreads wings and presents shot")
			for part: MeshInstance3D in geometry:
				var frame := part.global_transform
				valid = valid and frame.is_finite()
				var points: PackedVector3Array = frame * geometry[part]
				for point in points:
					if phase == "idle":
						resting = minf(resting, point.y)
					if point.y < lowest:
						lowest = point.y
						worst = "%s %s %.2f" % [part.name,phase,u]
	_check(valid, label+" finite pose transforms")
	_check(resting < 0.025 and lowest > -0.003, "%s grounded min %.5f m at %s" % [label,lowest,worst])
	_check(rig._fall == 1.0 and rig._body.scale.y < 0.52, label+" folds through absorption")
	rig.free()


func _flower() -> void:
	var flower := Flower.new()
	root.add_child(flower)
	flower.build()
	var body := flower.get_child(0) as MeshInstance3D
	var data := body.mesh.surface_get_arrays(0)
	var closed: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var flat: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var height: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var fits := closed.size() == flat.size() and flat.size() == height.size()
	var width := 0.0
	var spread := 0.0
	for i in closed.size():
		var opened := Vector3(flat[i].x, height[i].x, flat[i].y)
		fits = fits and body.custom_aabb.has_point(closed[i]) and body.custom_aabb.has_point(opened)
		width = maxf(width, absf(closed[i].x))
		spread = maxf(spread, absf(opened.x))
	_check(fits, "flower mesh fits bounds in both poses")
	_check(spread > width*1.35, "petals spread beyond the bud")
	flower.free()
