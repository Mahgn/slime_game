extends SceneTree
## Compare the previous pack and source from the same camera. Check the
## actual skirt of each trunk against the floor at its own elevation.
## Crown has six trees per wing plus one on the lower island. Four
## upper-bank cascades reach the rim, including the eastern garden.
const EXPECTED_TREES := {"start":6,"bank":6,"glade":11,"sun":11,"nursery":13,"tide":8,"crown":13,"court":4}
const NEW_STREAMS := {"sun":2,"nursery":3,"tide":4,"crown":4,"court":0}
var game
var out := ""
var baseline := false
var errors := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg == "--baseline":
			baseline = true
	if out:
		RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
	print("PASS " if ok else "FAIL ", label)

func _view(label: String, local: Vector3, bank, zoom := 0.0) -> void:
	if not out:
		return
	game.player.position = bank.position + local + Vector3.UP*0.04
	game.target = game.player.position
	game._camera(5.0)
	if zoom > 0.0:
		game.eye.size = zoom
	await process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	_check(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK, "capture "+label)

func _inspect(label: String, bank) -> void:
	var garden = bank.garden
	var beds = garden.leaves
	var roots := {}
	var unsupported := 0
	for tree in beds.trees:
		roots[Vector2(tree.root.x,tree.root.z)] = tree.root.y
	var vertices := 0
	for part in garden.find_children("Garden*", "MeshInstance3D", false, false):
		var mesh: Array = part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var anchors: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV]
		var bends: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV2]
		vertices += points.size()
		for i in points.size():
			if bends[i].y != 0.0 or bends[i].x > 0.30 or not roots.has(anchors[i]):
				continue
			var foot := points[i]
			foot.y = roots[anchors[i]]
			if not beds._ground(foot):
				if not unsupported:
					print(label, " floating root ", anchors[i], " at ", foot)
				unsupported += 1
	var springs: Array = bank.find_children("Spring*", "MeshInstance3D", false, false)
	var inner := 0
	for root_position in garden._roots:
		var bed = beds._ground(root_position)
		if bed and bank.Shore.distance_to_edge(Vector2(root_position.x,root_position.z),bed.rim)>1.65:
			inner += 1
	print(label," trees=",roots.size()," overhang=",unsupported," grass=",garden._roots.size(),
		" interior=",inner," water=",springs.size()," vertices=",vertices)
	_check(vertices > 0,label+" tree meshes")
	if not baseline:
		_check(roots.size()==EXPECTED_TREES[label] and unsupported==0, label+" roots on their own terrace")
		if label in NEW_STREAMS:
			_check(inner>(8 if label=="court" else 65),label+" interior plantings")
			_check(springs.size()==NEW_STREAMS[label],label+" streams")
			for stream in springs:
				var lip: Vector3 = stream.position
				var flow: Vector3 = stream.basis.z * 0.6
				_check(beds._ground(lip-flow) and not beds._ground(lip+flow)
					and stream.get_active_material(0)==bank.water,label+" waterfall at edge "+str(lip))

func _run() -> void:
	game = load("res://scenes/return/ascent.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	var route = game.route
	route.set_process(false)
	if out:
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.size = Vector2i(1280,720)
	_inspect("start",game.world)
	_inspect("bank",route.gardens[0])
	_inspect("glade",route.gardens[1])
	route.sun = route._open_props(game,route.SunPath)
	var sun = route.gardens[2]
	_inspect("sun",sun)
	await _view("sun",Vector3(0,0,2),sun)
	await _view("sun_east",Vector3(25,0,1.3),sun)
	await _view("tree",Vector3(-3.64,1.42,-27.1),sun,5.4)
	await _view("perch",Vector3(0,0,-23),sun)
	var nursery = route.open_zone(game,0)
	_inspect("nursery",nursery)
	await _view("nursery",Vector3(0,0,1.8),nursery)
	await _view("twins",Vector3(-25,0,-22.3),nursery)
	await _view("pool",Vector3(27,0,-24.3),nursery)
	var tide = route.open_zone(game,1)
	_inspect("tide",tide)
	await _view("tide",Vector3(0,0,2.1),tide)
	await _view("reef",Vector3(-27,0,-21.3),tide)
	await _view("lagoon",Vector3(-27,0,-50),tide)
	var crown = route.open_zone(game,2)
	_inspect("crown",crown)
	await _view("crown",Vector3(0,0,2),crown)
	await _view("hub",Vector3(-2,0,-50.7),crown)
	await _view("west",Vector3(-26,0,-50.5),crown)
	game.heart = route._open_props(game,route.Heart)
	_inspect("court",route.gardens[3])
	await _view("court",Vector3(0,0,4.2),route.gardens[3])
	await _view("rose",Vector3(-3.2,0,-1),route.gardens[3])
	await preload("res://tests/return_teardown.gd").dispose(game)
	print("FAILED CHECKS ",errors)
	quit(1 if errors else 0)
