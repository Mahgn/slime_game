extends Control
## Used by the title scene and mounted only while paused during play.
signal resumed

const Art := preload("res://scripts/return/menu_art.gd")
const Chimes := preload("res://scripts/return/chimes.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const DISPLAY := preload("res://assets/ash-vault/CormorantGaramond.ttf")
const FIRST := "res://scenes/return/hunt.tscn"
const TITLE := "res://scenes/return/title.tscn"
const PAPER := Color("fff5df")
const GOLD := Color("ffd58c")
const FRAME_LIMIT := 75
const BUSES := [&"Master", &"Ambience", &"Effects"]

var in_game := false
var restart_from_play := false
var seed_counts: Array[int] = []
var page := ""
var changing := false
var cavern: AudioStreamPlayer
var settings: Settings
var shade := TextureRect.new()
var content := Control.new()
var items: Array[Control] = []
var sliders: Array[HSlider] = []
var mode: Button
var frequency: Button
var hints: Button
var error: Label
var marker: Art
var typeface := FontVariation.new()
var transition: Tween
var audition := AudioStreamPlayer.new()
var sample_delay := Timer.new()

static func prepare_profile() -> Settings:
	var service := Settings.current()
	# The launcher runs alongside the old project. Its settings.cfg belongs
	# to the dungeon. The export already has its own persistent directory.
	if not service.has_meta(&"garden_profile"):
		if ProjectSettings.get_setting("application/config/custom_user_dir_name") != "slime_return_garden":
			service.load_settings("user://garden_settings.cfg")
		service.set_meta(&"garden_profile", true)
		service.changed.connect(_sync_frequency.bind(service))
		_sync_frequency(service)
	return service

static func _sync_frequency(service: Settings) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Keep launch overrides intact when the player switches back to the screen.
	const PREVIOUS := &"garden_previous_display"
	if service.limit_frames and not service.has_meta(PREVIOUS):
		service.set_meta(PREVIOUS, Vector2i(Engine.max_fps, DisplayServer.window_get_vsync_mode()))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = FRAME_LIMIT
	elif not service.limit_frames and service.has_meta(PREVIOUS):
		var previous: Vector2i = service.get_meta(PREVIOUS)
		Engine.max_fps = previous.x
		DisplayServer.window_set_vsync_mode(previous.y as DisplayServer.VSyncMode)
		service.remove_meta(PREVIOUS)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	typeface.base_font = DISPLAY
	typeface.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 580}
	settings = prepare_profile()
	get_tree().root.close_requested.connect(_silence_preview)
	add_child(audition)
	audition.stream = Chimes.preview_note()
	sample_delay.one_shot = true
	sample_delay.wait_time = 0.13
	add_child(sample_delay)
	sample_delay.timeout.connect(audition.play)
	if not in_game:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		cavern = settings.get_node_or_null("CavernAmbience")
		if cavern:
			cavern.stream_paused = true
	add_child(shade)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(content)
	content.size = Vector2(1280, 720)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()
	_show_page("restart" if restart_from_play else "main")

func _layout() -> void:
	var ratio := minf(size.x / 1280.0, size.y / 720.0)
	content.scale = Vector2.ONE * ratio
	content.position = ((size - content.size * ratio) * 0.5).round()

func _silence_preview() -> void:
	sample_delay.stop()
	audition.stop()
	audition.stream = null

func _exit_tree() -> void:
	_silence_preview()
	if is_instance_valid(cavern):
		cavern.stream_paused = false
	if page == "settings":
		_restore_audio()

func _input(event: InputEvent) -> void:
	if changing or not event.is_pressed():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
		return
	if in_game and page == "main" and event.is_action_pressed("garden_reset"):
		get_viewport().set_input_as_handled()
		_show_page("restart")
		return
	var current := get_viewport().gui_get_focus_owner()
	if page == "settings" and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		if current == mode or current == hints:
			get_viewport().set_input_as_handled()
			_switch(current, not current.button_pressed)
		elif current and current.name in ["Apply", "Back"]:
			get_viewport().set_input_as_handled()
			items[-1 if current.name == "Apply" else -2].grab_focus()
		return
	var step := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
	if step != 0:
		get_viewport().set_input_as_handled()
		var index := items.find(get_viewport().gui_get_focus_owner())
		items[posmod(index + step, items.size())].grab_focus()

func _back() -> void:
	if restart_from_play:
		resumed.emit()
	elif page != "main":
		var previous := page.capitalize()
		if page == "settings":
			_restore_audio()
		_show_page("main", previous)
	elif in_game:
		resumed.emit()
	else:
		items.back().grab_focus()

func _show_page(next: String, focus := "") -> void:
	sample_delay.stop()
	audition.stop()
	if transition:
		transition.kill()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	items.clear()
	sliders.clear()
	page = next
	var expanded := page in ["guide", "settings"]
	shade.texture = Art.shade(in_game, expanded)
	marker = Art.new()
	content.add_child(marker)
	match page:
		"main":
			if in_game:
				_heading("Пауза", 204, 84)
				_button("Resume", "Продолжить", 324, _back)
				_button("Settings", "Настройки", 382, _show_page.bind("settings"))
				_button("Guide", "Управление", 440, _show_page.bind("guide"))
				_button("Restart", "Начать заново", 498, _show_page.bind("restart"))
				_button("Home", "Главное меню", 556, _show_page.bind("home"))
				if not seed_counts.is_empty():
					var regions := ["Ясли", "Прилив", "Корона"]
					var counts := PackedStringArray()
					for i in seed_counts.size():
						counts.append("%s  %d/2" % [regions[i], seed_counts[i]])
					_label("Семена рассвета", 310, 624, 520, 17, GOLD)
					_label("    ·    ".join(counts), 310, 652, 520, 18, PAPER).name = "SeedProgress"
			else:
				_button("Play", "Играть", 242, _go.bind(FIRST), 0, 0, 70)
				_button("Settings", "Настройки", 339, _show_page.bind("settings"), 0, 0, 43)
				_button("Guide", "Управление", 404, _show_page.bind("guide"), 0, 0, 43)
				_button("Quit", "Выход", 495, _quit, 0, 0, 39)
		"guide":
			_heading("Управление", 108)
			_guide()
		"settings":
			_heading("Настройки", 108)
			_options()
		"home", "restart":
			var home := page == "home"
			_heading("Выйти в меню?" if home else "Начать заново?", 224, 60)
			var warning := "Весь прогресс будет потерян." if home else "Весь путь и собранные семена будут потеряны."
			_label(warning, 310, 341, 520, 20, PAPER)
			_button("Stay", "Остаться", 438, _back)
			var destination := TITLE if home else get_tree().current_scene.scene_file_path
			_button("Confirm", "Выйти в меню" if home else "Начать заново", 500, _go.bind(destination))
	var selected := items[0]
	for item in items:
		if item.name == focus:
			selected = item
	selected.grab_focus()
	_focus(selected)
	content.modulate.a = 0.45
	transition = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	transition.tween_property(content, "modulate:a", 1.0, 0.14)

func _heading(title: String, y: float, px := 68) -> void:
	_label(title, 350 if page in ["guide", "settings"] else 310, y, 600, px, PAPER, true)

func _label(text: String, x: float, y: float, w: float, px: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if display:
		label.add_theme_font_override("font", typeface)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("06122580"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 3)
	content.add_child(label)
	var height := label.get_combined_minimum_size().y
	label.size = Vector2(w, height)
	label.position = Vector2(x - w * 0.5, y - height * 0.5).round()
	return label

func _button(id: String, text: String, y: float, action: Callable, x := 310.0, w := 440.0, px := 36) -> Button:
	var button := Button.new()
	button.text = text
	button.name = id
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", typeface)
	button.add_theme_font_size_override("font_size", px)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(action)
	if not in_game and page == "main":
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		w = ceilf(typeface.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 22
		x = 148 + w * 0.5
		button.add_theme_constant_override("outline_size", 3)
		button.add_theme_color_override("font_outline_color", Color("07172a55"))
	_place(button, x, y, w)
	return button

func _place(item: Control, x: float, y: float, w: float) -> void:
	content.add_child(item)
	items.append(item)
	item.size = Vector2(w, 52)
	item.position = Vector2(x - w * 0.5, y - item.size.y * 0.5)
	item.focus_mode = FOCUS_ALL
	item.focus_entered.connect(_focus.bind(item))
	item.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and event.relative.length_squared() > 0.0 and not item.has_focus():
			item.grab_focus())

func _focus(item: Control) -> void:
	# A stationary cursor can hover another button after keyboard navigation.
	for entry in items:
		if entry is Button:
			entry.add_theme_color_override("font_hover_color", GOLD if entry == item else PAPER)
	var center := item.position + item.size * 0.5
	var offset := item.size.x * 0.5
	var live := page == "main" and not in_game
	if item is Button and not live:
		offset = typeface.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.get_theme_font_size("font_size")).x * 0.5
	marker.follow(Vector2(center.x - offset - (35 if live else 22), center.y + 3).round(), live)

func _guide() -> void:
	var rows := [
		["WASD", "Двигаться"], ["Мышь", "Целиться"],
		["Пробел", "Зажать и отпустить для прыжка"],
		["ЛКМ", "Ударить хлыстом"], ["E", "Удерживать для поглощения"],
		["ПКМ", "Плюнуть кислотой"], ["Q", "Шипы или панцирь"],
		["Tab", "Сменить приём вне боя"], ["Esc", "Пауза"], ["R", "Начать весь путь заново"]
	]
	for i in rows.size():
		var y := 211 + i * 39
		_label(rows[i][0], 144, y, 112, 19, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_label(rows[i][1], 437, y, 410, 19, PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button("Back", "Назад", 627, _back, 350, 220, 32)

func _options() -> void:
	var levels := [settings.master_volume, settings.ambience_volume, settings.effects_volume]
	for i in 3:
		var y := 201 + i * 55
		_label(["Громкость", "Музыка", "Эффекты"][i], 185, y, 168, 20, PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var value := _label(str(roundi(100 * levels[i])) + "%", 577, y, 68, 18, GOLD)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.name = ["Master", "Music", "Effects"][i]
		slider.value = roundi(100 * levels[i])
		slider.scrollable = false
		slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		slider.add_theme_icon_override("grabber", Art.knob(18))
		slider.add_theme_icon_override("grabber_highlight", Art.knob(22))
		for key in ["slider", "grabber_area", "grabber_area_highlight"]:
			var bar := StyleBoxFlat.new()
			bar.content_margin_top = 2
			bar.content_margin_bottom = 2
			bar.bg_color = Color("566576") if key == "slider" else GOLD
			bar.set_corner_radius_all(2)
			slider.add_theme_stylebox_override(key, bar)
		slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		slider.value_changed.connect(_preview.bind(i, value))
		sliders.append(slider)
		_place(slider, 402, y, 232)
	_label("Режим экрана", 193, 366, 184, 20, PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label("Частота кадров", 193, 421, 184, 20, PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label("Клавиши в игре", 193, 476, 184, 20, PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mode = _button("Fullscreen", "", 366, func(): _switch(mode, mode.button_pressed), 486, 250, 30)
	frequency = _button("Frequency", "", 421, func(): _switch(frequency, frequency.button_pressed), 486, 250, 27)
	hints = _button("Hints", "", 476, func(): _switch(hints, hints.button_pressed), 486, 250, 30)
	_switch(mode, settings.fullscreen)
	_switch(frequency, settings.limit_frames)
	_switch(hints, settings.show_hints)
	error = _label("", 350, 521, 550, 16, GOLD)
	_button("Defaults", "По умолчанию", 562, _defaults, 350, 250, 28)
	_button("Apply", "Применить", 624, _apply, 230, 215, 34)
	_button("Back", "Отмена", 624, _back, 475, 215, 34)

func _switch(button: Button, enabled: bool) -> void:
	button.toggle_mode = true
	button.set_pressed_no_signal(enabled)
	var label := "Во весь экран" if enabled else "В окне"
	if button == frequency:
		label = "%d без VSync" % FRAME_LIMIT if enabled else "По экрану"
	elif button == hints:
		label = "Включены" if enabled else "Выключены"
	button.text = "‹   " + label + "   ›"
	if button.has_focus():
		_focus(button)

func _defaults() -> void:
	for i in sliders.size():
		sliders[i].value = [100, 60, 100][i]
	_switch(mode, false)
	_switch(frequency, false)
	_switch(hints, true)

func _preview(percent: float, index: int, value: Label) -> void:
	value.text = str(int(percent)) + "%"
	# Audition the mix without triggering the service's delayed save.
	var bus := AudioServer.get_bus_index(BUSES[index])
	AudioServer.set_bus_mute(bus, percent == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(percent / 100, 0.0001)))
	# The live title score already demonstrates music and master changes.
	sample_delay.stop()
	audition.stop()
	var live_music := not in_game and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience"))
	if percent == 0 or (live_music and BUSES[index] != &"Effects"):
		return
	if audition.stream and DisplayServer.get_name() != "headless":
		audition.bus = BUSES[index]
		sample_delay.start()

func _restore_audio() -> void:
	if is_instance_valid(settings):
		settings._apply_audio()

func _apply() -> void:
	settings.limit_frames = frequency.button_pressed
	settings.show_hints = hints.button_pressed
	settings.set_master_volume(sliders[0].value / 100)
	settings.set_ambience_volume(sliders[1].value / 100)
	settings.set_effects_volume(sliders[2].value / 100)
	settings.set_fullscreen(mode.button_pressed)
	if settings.save_settings() != OK:
		error.text = "Настройки применены только до выхода из игры."
		return
	_back()

func _go(path: String) -> void:
	if changing:
		return
	changing = true
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", path)

func _quit() -> void:
	if not changing:
		changing = true
		_silence_preview()
		get_tree().call_group(&"garden_music", &"silence")
		settings.request_quit()
