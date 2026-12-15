extends SceneTree
## --script res://tests/return_vista.gd [-- --out=path]
## The sky is isolated here so landmarks can be checked even behind the level.
const Horizon = preload("res://scripts/return/horizon.gd")
const SKY = preload("res://shaders/return/sky.gdshader")
var failures := 0
var folder := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1

func _capture(label: String) -> void:
	await process_frame
	await process_frame
	if folder and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		_check(shot.save_png(folder.path_join(label+".png"))==OK,"save "+label)

func _run() -> void:
	if folder and DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		await process_frame
	var plane := ColorRect.new()
	plane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sky := ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter("drift",Vector2.ZERO)
	sky.set_shader_parameter("wind",3.5)
	sky.set_shader_parameter("evening",0.0)
	sky.set_shader_parameter("weather",Vector3.ZERO)
	plane.material = sky
	var horizon := Horizon.new()
	plane.add_child(horizon)
	var start := Time.get_ticks_usec()
	root.add_child(plane)
	print("Sky setup us ",Time.get_ticks_usec()-start)
	var landscape: SubViewport = horizon.get_node("Landscape")
	var mist: Sprite2D = horizon.get_node("Mist")
	var drops: MeshInstance2D = horizon.get_node("Rain")
	_check(landscape.get_child_count()==2 and landscape.transparent_bg and landscape.disable_3d,"skyline only")
	_check(landscape.size==Vector2i(Horizon.VIEW*0.5),"half-resolution sky buffer")
	_check(mist.texture==landscape.get_texture() and mist.scale*Vector2(landscape.size)==Horizon.VIEW,"sky coverage")
	_check(drops.get_index()>mist.get_index() and drops.get_viewport()==plane.get_viewport(),"sharp rain")
	var sheets := landscape.get_children()
	sheets.append(drops)
	var triangles := 0
	for sheet in sheets:
		var mesh: ArrayMesh = sheet.mesh
		_check(mesh.get_surface_count()==1,"single draw per layer")
		triangles += mesh.surface_get_array_index_len(0)/3
	print("Sky triangles ",triangles)
	_check(triangles<60000,"sky triangle budget")
	var arrays := drops.mesh.surface_get_arrays(0)
	var positions: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var seeds: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var rows := {}
	var depths := {}
	for i in range(0,positions.size(),4):
		rows[int(positions[i].y)] = true
		depths[int(seeds[i].r*10)] = true
		_check(seeds[i]==seeds[i+3],"consistent drop phase")
	_check(rows.size()>300 and depths.size()>=9,"staggered rain at several depths")
	for frame in [["grove",0,0.0,Vector3.ZERO],["dusk",24,1.0,Vector3.ZERO],
			["sun",78,0.08,Vector3.ZERO],
			["nursery",199,0.77,Vector3.RIGHT],["tide",284,0.19,Vector3.UP],
			["storm",377,0.89,Vector3.BACK],["dawn",448,0.68,Vector3.ZERO]]:
		var drift := Vector2(0,-frame[1])*0.016
		sky.set_shader_parameter("drift",drift)
		sky.set_shader_parameter("evening",frame[2])
		sky.set_shader_parameter("weather",frame[3])
		await _capture(frame[0])
		var scroll: Vector2 = mist.material.get_shader_parameter("scroll")
		var near_shift := (sheets[1] as MeshInstance2D).position
		var texels := landscape.canvas_transform * near_shift
		_check(texels.is_equal_approx(texels.round()),"stable texels "+frame[0])
		_check((near_shift+scroll*Horizon.VIEW).is_equal_approx(-drift*Horizon.VIEW*Horizon.NEAR),"parallax "+frame[0])
		for sheet in sheets:
			if sheet.name == "Rain":
				_check(sheet.visible==(frame[3].z>0),"rain "+frame[0])
				if not sheet.visible:
					continue
			else:
				_check(sheet.material.get_shader_parameter("scroll")==scroll,"mist alignment "+frame[0])
			_check(sheet.material.get_shader_parameter("weather")==frame[3],"weather "+frame[0])
			_check(sheet.material.get_shader_parameter("drift")==drift,"drift "+frame[0])
		if frame[0]=="storm":
			sky.set_shader_parameter("wind",3.69)
			await _capture("gust")
			paused = true
			sky.set_shader_parameter("wind",10.0)
			await process_frame
			await process_frame
			_check(is_equal_approx(drops.material.get_shader_parameter("wind"),3.69),"storm paused")
			_check(is_equal_approx(sheets[1].material.get_shader_parameter("wind"),3.69),"skyline paused")
			paused = false
			sky.set_shader_parameter("wind",3.5)
	var cavern := root.get_node_or_null("GameSettings/CavernAmbience") as AudioStreamPlayer
	if cavern:
		cavern.stop()
		cavern.stream = null
	plane.queue_free()
	await create_timer(0.25).timeout
	print("FAILED CHECKS ",failures)
	quit(1 if failures>0 else 0)
