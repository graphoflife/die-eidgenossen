extends Node
## Open tools/minimap_look.tscn in a real window. Pictures of the small map and of
## the large one in several places, then what the small one costs.

const FOLDER: String = "res://.godot/ui_pics/map_%s.png"
## name, scene, place of the player, yaw in degrees, hour, weather, large map as well.
const SHOTS: Array[Array] = [
	["lucerne_lanes", &"lucerne_1478", "Wine market", 20.0, 11.0, &"clear", true],
	["lucerne_night", &"lucerne_1478", "Corn market", 160.0, 22.5, &"clear", false],
	["meadow", &"entlebuch_1478", Vector2(-222, -8), 190.0, 16.0, &"clear", true],
	["river", &"entlebuch_1478", Vector2(-311, 100), 18.0, 11.0, &"clear", false],
	["slope", &"entlebuch_pass_1478", "Way up", 60.0, 10.0, &"clear", false],
	["snow", &"entlebuch_pass_1478", "Alp", 10.0, 14.0, &"snowfall", false],
	["ruetli", &"ruetli_1291", "Hut", 200.0, 10.0, &"clear", true],
	["shore", &"ruetli_1291", "Landing place", 60.0, 9.0, &"clear", false],
	["ranft", &"ranft_1478", "Cell", 30.0, 10.0, &"clear", false],
	["goldau", &"goldau_1478", "Chapel", 100.0, 10.0, &"clear", false],
	["practice", &"dev", "Start", 0.0, 11.0, &"clear", true],
]
@export var only: PackedStringArray = []
## After this picture the cost is measured; "" = not at all. The practice ground opens fastest.
@export var pictures: bool = true
@export var measure_at: String = "practice"


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_run.call_deferred(Engine.get_main_loop() as SceneTree)


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Minimap.in_tools = true
	Weather.auto_change = false
	var stands: StringName = &""
	for shot: Array in SHOTS:
		if not only.is_empty() and not only.has(shot[0]):
			continue
		if stands != shot[1]:
			stands = shot[1]
			tree.change_scene_to_file(Journey.scene_of(stands))
			await _wait(2.5)
			DayClock.running = false
			(tree.current_scene.get_node("DebugPanel") as CanvasLayer).visible = false
		await _take(tree, shot)
	print("minimap look: done")
	tree.quit()


func _take(tree: SceneTree, shot: Array) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector2 = shape.places()[shot[2]] if shot[2] is String else shot[2]
	DayClock.set_hours(shot[4])
	Weather.jump_to(shot[5])
	var player := tree.get_first_node_in_group(&"player") as Player
	player.put_at(shape.on_ground(at, 0.1), deg_to_rad(shot[3]))
	var rig: Node3D = player.get_node("CameraRig")
	rig.set("yaw", deg_to_rad(shot[3]))
	rig.set("pitch", deg_to_rad(-6.0))
	rig.call("snap")
	await _wait(3.0)
	await _picture(shot[0])
	if shot[6] and pictures:
		Marker.put(at + Vector2(60, -150))
		await _wait(0.3)
		await _picture(shot[0] + "_marker")
		Pause.open("", PlacePage.new())
		await _wait(1.0)
		await _picture(shot[0] + "_large")
		Pause.close()
		await _wait(0.6)
	if shot[0] == measure_at:
		await _measure()


## What the map costs: its work on the processor and the disc alone on the
## graphics card. Whole frames swing more than all of it.
func _measure() -> void:
	var map: Minimap = Prompt.find_children("*", "Minimap", true, false)[0]
	var began: int = Time.get_ticks_usec()
	for i: int in 1000:
		map._process(0.016)
	print("work: %.3f ms per frame" % ((Time.get_ticks_usec() - began) / 1000000.0))
	var alone := SubViewport.new()
	alone.disable_3d = true
	alone.size = Vector2i(196, 196)
	alone.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var disc := ColorRect.new()
	disc.size = Vector2(196, 196)
	disc.material = (map.get(&"_sheet") as Control).material
	alone.add_child(disc)
	add_child(alone)
	RenderingServer.viewport_set_measure_render_time(alone.get_viewport_rid(), true)
	var card: Array[float] = []
	for i: int in 100:
		await get_tree().process_frame
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(alone.get_viewport_rid()))
	alone.queue_free()
	card.sort()
	print("disc on the graphics card: middle %.3f ms, worst twentieth %.3f ms" % [card[50], card[95]])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
	for i: int in 12:
		await get_tree().process_frame


func _picture(title: String) -> void:
	if not pictures:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER % title)
	print("picture ", title)
