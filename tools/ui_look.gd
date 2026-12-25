extends Node
## Open tools/ui_look_*.tscn in a real window. Takes pictures of the interface.
## what: "prompts" (icons, offers, spoken lines, in the test world), "pages" (every page of the
## menu without any land behind it, in both languages; opens fast), "title" (first red, later gold, other windows).

@export var what: String = "pages"
@export var output_folder: String = "res://.godot/ui_pics"
@export var sizes: Array[Vector2i] = [Vector2i(1920, 1080)]
## Begins every name.
@export var prefix: String = ""

var _size := Vector2i.ZERO


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_run.call_deferred(Engine.get_main_loop() as SceneTree)


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	for one: Vector2i in sizes:
		_size = one
		get_window().size = one
		await tree.process_frame
		await call(StringName("_" + what))
	tree.quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = "%s/%s%s_%d.png" % [output_folder, prefix, title, _size.y]
	print(path, " ", error_string(get_viewport().get_texture().get_image().save_png(path)))


func _prompts() -> void:
	get_tree().change_scene_to_file("res://scenes/dev_world.tscn")
	await _wait(3.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var station: Station = get_tree().current_scene.find_children("*", "Station", true, false)[0]
	player.global_position = station.to_global(Vector3(0.9, 0.1, 1.6))
	var line: Dictionary = {gsw = "Schnuuf nor, wenn de Chopf dosse n esch.", en = "Only breathe when your head is out.", de = "Atme nur, wenn der Kopf draussen ist."}
	var body: Survival = player.get_node("Survival")
	for kind: Device.Kind in [Device.Kind.KEYS, Device.Kind.PAD]:
		Device.use(kind)
		body.warmth = 0.5
		body.stamina = 0.6
		await _wait(1.0)
		Prompt.say(line, 20.0)
		Prompt.hints([[[&"move_forward", &"move_left", &"move_back", &"move_right"], "walk"], [&"mouse_move", "look around"], [&"use", "hold to swing"], [&"aim", "other bait"], [&"put_away", "put away"]], 20.0)
		body.stamina = 0.6
		await _wait(0.6)
		await _picture("prompts_" + ("keys" if kind == Device.Kind.KEYS else "pad"))
	Prompt.clear()
	var sheet := ColorRect.new()
	sheet.color = Color(0.30, 0.36, 0.24)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.add_child(sheet)
	add_child(layer)
	var column := VBoxContainer.new()
	column.position = Vector2(80, 60)
	column.add_theme_constant_override(&"separation", 26)
	sheet.add_child(column)
	var all: Array[StringName] = InputMap.get_actions().filter(func(id: StringName) -> bool: return not String(id).begins_with("ui_"))
	all.append_array(ButtonSign.GESTURES.keys())
	for kind: Device.Kind in [Device.Kind.KEYS, Device.Kind.PAD]:
		Device.kind = kind
		for i: int in range(0, all.size(), 8):
			var row := HintRow.new(all.slice(i, i + 8).map(func(id: StringName) -> Array: return [id, String(id)]), 46.0)
			row.alignment = BoxContainer.ALIGNMENT_BEGIN
			column.add_child(row)
	await _wait(0.3)
	await _picture("icons")
	layer.queue_free()


## In the open land: what stands on the picture on a meadow at noon, in snow and at night, the line on
## arriving, the pause; as large as `letters` says.
@export var letters: StringName = &"normal"
@export var german: bool = true


func _play() -> void:
	Options.for_tools = true
	Options.text_size = letters
	Words.use(&"de" if german else &"en")
	Journey.walk({name = "", region = "ruetli_1291", year = 1300, season = &"summer", hour = 12.5, weather = &"clear"})
	while Journey.is_busy():
		await get_tree().process_frame
	await _wait(3.0)
	await _picture("play_arrival")
	await _wait(6.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var body: Survival = player.get_node("Survival")
	print("figure: ", (player.get_node("Body") as Node3D).is_visible_in_tree(), " at ", player.global_position, " camera ", get_viewport().get_camera_3d().global_position)
	await _picture("play_nothing")
	var line: Dictionary = {gsw = "Schnuuf nor, wenn de Chopf dosse n esch.", en = "Only breathe when your head is out.", de = ""}
	Prompt.task = {text = "Bring the salt over the pass.", text_de = "Bring das Salz über den Pass."}
	for light: Array in [["noon", &"summer", 12.5, &"clear"], ["snow", &"winter", 12.0, &"clear"], ["night", &"winter", 23.0, &"clear"]]:
		Season.use(light[1])
		DayClock.set_hours(light[2])
		Weather.jump_to(light[3])
		await _wait(1.5)
		body.warmth = 0.5
		body.stamina = 0.6
		if light[0] == "snow":
			Words.use(&"en")
		Prompt.say(line, 6.0)
		Prompt.hints([[[&"move_forward", &"move_left", &"move_back", &"move_right"], "foot.walk"], [&"run", "foot.run"], [&"jump", "foot.jump"]], 6.0)
		Prompt.remind()
		var from: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 1200:
			body.warmth = 0.5
			body.stamina = 0.6
			Prompt.offer("Sit down", &"interact", player.global_position - (player.get_node("CameraRig") as Node3D).global_basis.z * 1.5)
			await get_tree().process_frame
		await _picture("play_" + light[0])
		Words.use(&"de" if german else &"en")
		Prompt.clear()
	Season.use(&"summer")
	DayClock.set_hours(12.5)
	await _wait(0.6)
	Pause.open()
	await _wait(0.8)
	await _picture("play_pause")
	Pause.menu.open(MapPage.new(MapPage.Kind.WALK))
	await _wait(3.0)
	await _picture("play_pause_map")
	Pause.close()
	await _wait(0.3)


## Waits until the picture behind the menu is there.
func _open_title() -> Node:
	Options.for_tools = true
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	await _wait(0.3)
	var title: Node = get_tree().current_scene
	await _picture("title_first_moment")
	var from: int = Time.get_ticks_msec()
	var longest: int = 0
	var last: int = from
	while not (title.get("stage") as TitleStage).is_ready_now():
		await get_tree().process_frame
		longest = maxi(longest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	print("title: picture after %.1f s, longest stand-still %d ms" % [(last - from) / 1000.0, longest])
	return title


## The first red, and what it becomes while one waits.
func _title() -> void:
	var stage: TitleStage = (await _open_title()).get("stage")
	await _wait(5.0)
	await _picture("title_red")
	stage.set("_seconds", stage.hours_seconds)
	await _wait(1.0)
	await _picture("title_gold")
	stage.set("_seconds", 5.0)
	# The name and the men must fit any screen.
	for one: Vector2i in [Vector2i(1280, 720), Vector2i(1728, 1080), Vector2i(2560, 1080)]:
		get_window().size = one
		await _wait(0.6)
		await _picture("title_%dx" % one.x)


## What belongs to the controller, with the icons of all three kinds.
func _pad() -> void:
	LandLoader.begin(&"ruetli_1291", 1291)
	Options.language = &"de"
	Words.use(&"de")
	for face: Device.Face in Device.Face.values():
		Device.use(Device.Kind.PAD)
		Device.face = face
		Device.changed.emit(Device.Kind.PAD)
		var night := ColorRect.new()
		night.color = Color(0.07, 0.08, 0.20)
		var menu := Menu.new(night)
		add_child(menu)
		menu.open(MainPage.new())
		await _page(menu, ButtonsPage.new(), Device.Face.find_key(face))
		if face == Device.Face.LETTERS:
			await _page(menu, ControllerPage.new(), &"de")
			await _page(menu, SettingsPage.new(), &"pad")
			var page := MapPage.new(MapPage.Kind.WALK)
			menu.open(page)
			while page.map == null:
				await get_tree().process_frame
			await _wait(1.0)
			page.set("_roaming", true)
			await _wait(1.5)
			await _picture("page_walk_pad")
		menu.queue_free()
		await _wait(0.1)
	Options.language = &"en"
	Words.use(&"en")


## Every page of the menu over a plain night.
func _pages() -> void:
	if not LandLoader.is_done() or not TerrainShape.place == &"ruetli_1291":
		LandLoader.begin(&"ruetli_1291", 1291)
	for language: StringName in Words.LANGUAGES:
		Options.language = language
		Words.use(language)
		var night := ColorRect.new()
		night.color = Color(0.07, 0.08, 0.20)
		var menu := Menu.new(night)
		add_child(menu)
		menu.open(MainPage.new())
		await _wait(0.5)
		await _picture("page_main_" + language)
		for page: MenuPage in [SettingsPage.new(), PlayPage.new(), PlayPage.new(true), PausePage.new(), HowToListPage.new(), HowToPage.new(&"walking")]:
			await _page(menu, page, language)
		for kind: MapPage.Kind in MapPage.Kind.values():
			var page := MapPage.new(kind)
			menu.open(page)
			while page.map == null:
				await get_tree().process_frame
			await _wait(1.6)
			if not page.places.is_empty():
				page.choose(mini(4, page.places.size() - 1))
				await _wait(1.6)
			await _picture("page_%s_%s" % [(MapPage.Kind.find_key(kind) as String).to_lower(), language])
			menu.back()
			await _wait(0.4)
		menu.queue_free()
	Options.language = &"en"
	Words.use(&"en")


func _page(menu: Menu, page: MenuPage, language: StringName) -> void:
	menu.open(page)
	await _wait(0.5)
	await _picture("page_%s_%s" % [(page.get_script() as Script).get_global_name().to_lower().trim_suffix("page"), language])
	menu.back()
	await _wait(0.4)
