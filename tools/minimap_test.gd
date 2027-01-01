extends Node
## Open tools/minimap_test.tscn and press F6, works headless. The small map: when it
## is there and when not, what it shows, the marker, and the button of the map.

## In a window: a picture of the words over the map is kept here; "" = none.
@export var picture: String = "res://.godot/speed_and_map.jpg"

var _failures: int = 0
var _tree: SceneTree


func _ready() -> void:
	_tree = get_tree()
	get_parent().remove_child.call_deferred(self)
	await _tree.process_frame
	_run.call_deferred()


func _run() -> void:
	_tree.root.add_child(self)
	Minimap.in_tools = true
	await _in_the_valley()
	await _in_the_town()
	print("minimap test: %d failure(s)" % _failures)
	_tree.quit(_failures)


func _in_the_valley() -> void:
	_tree.change_scene_to_file(Journey.scene_of(&"entlebuch_1478"))
	await _wait(2.5)
	var map: Minimap = Prompt.find_children("*", "Minimap", true, false)[0]
	var sheet: Control = map.get(&"_sheet")
	var shape: TerrainShape = TerrainShape.shared()
	var player := _tree.get_first_node_in_group(&"player") as Player
	player.put_at(shape.on_ground(Vector2(-222, -8), 0.1), 0.0)
	await _wait(1.0)
	_check("it is there while walking", sheet.visible and sheet.modulate.a > 0.9)
	_check("small and in the corner", Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(sheet.get_rect()) and sheet.size.x < 260.0, str(sheet.get_rect()))
	var east: Vector2 = map.to_disc(Vector2(player.global_position.x + 20.0, player.global_position.z))
	_check("north lies up, east to the right", east.x > 0.05 and absf(east.y) < 0.01, str(east))
	Options.minimap_turns = true
	player.get_node("CameraRig").set("yaw", -PI * 0.5)
	await _wait(1.0)
	east = map.to_disc(Vector2(player.global_position.x + 20.0, player.global_position.z))
	_check("turned with the view, what lies ahead lies up", east.y < -0.05 and absf(east.x) < 0.06, str(east))
	Options.minimap_turns = false
	Options.minimap = Minimap.OFF
	await _wait(0.8)
	_check("off is off", not sheet.visible)
	Options.minimap = Minimap.MOVING
	await _wait(0.8)
	var standing: bool = sheet.visible
	Input.action_press(&"move_forward")
	await _wait(1.2)
	_check("only when moving", sheet.visible and not standing, "standing %s" % standing)
	Input.action_release(&"move_forward")
	# Counted in the time of the game: on slow frames that runs behind the clock.
	var played: float = 0.0
	while sheet.visible and played < Minimap.LINGERS + 1.5:
		await _tree.process_frame
		played += get_process_delta_time()
	_check("and it goes again", not sheet.visible, "after %.1f s, speed %.2f" % [played, player.velocity.length()])
	Options.minimap = Minimap.ON
	await _wait(0.6)
	await _speed_beside(sheet)
	var other := Camera3D.new()
	_tree.current_scene.add_child(other)
	other.make_current()
	await _wait(0.8)
	_check("not in a scene with a camera of its own", not sheet.visible)
	other.queue_free()
	(player.get_node("CameraRig/Arm/Camera") as Camera3D).make_current()
	await _wait(0.8)
	var room := (_tree.get_nodes_in_group(RoomZone.GROUP).front()) as RoomZone
	if room != null:
		var before: float = room.inside
		room.set_process(false)
		room.inside = 1.0
		await _wait(0.8)
		_check("not inside a house", not sheet.visible)
		room.inside = before
		room.set_process(true)
		await _wait(0.8)
	await _the_button(player, sheet)


## Speed and height of a jet, the longest words there are, stand over the map and never on it.
func _speed_beside(sheet: Control) -> void:
	var hud := SpeedHud.new()
	hud.of = func() -> float: return 300.0
	hud.more = func() -> String: return "12000 m"
	_tree.root.add_child(hud)
	await _wait(1.2)
	var words := Rect2((hud.get_child(0) as Control).get_global_rect().position + hud.offset, (hud.get_child(0) as Control).size)
	var map := Rect2(sheet.global_position, sheet.size)
	_check("speed and height do not lie on the map", sheet.visible and not words.intersects(map) and words.position.y > 0.0, "%s, map %s" % [words, map])
	if not picture.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(picture, 0.92)
	Options.minimap = Minimap.OFF
	await _wait(0.8)
	_check("without the map they stand below again", is_zero_approx(hud.offset.y))
	Options.minimap = Minimap.ON
	hud.queue_free()
	await _wait(0.6)


func _the_button(player: Player, sheet: Control) -> void:
	await _press(JOY_BUTTON_BACK, 0.12)
	await _wait(0.5)
	var page := Pause.menu.page() as PlacePage if Pause.menu != null else null
	_check("a tap on Back opens the large map", page != null)
	if page == null:
		return
	_check("the small one is gone then", not sheet.visible)
	await _press(JOY_BUTTON_A, 0.1)
	var here := Vector2(player.global_position.x, player.global_position.z)
	_check("A marks the spot in the ring", Marker.here().distance_to(here) < 3.0, str(Marker.here()))
	await _press(JOY_BUTTON_A, 0.1)
	_check("A again takes it away", Marker.here() == Vector2.INF)
	page.mark(here + Vector2(0, -60))
	await _press(JOY_BUTTON_X, 0.1)
	await _wait(0.4)
	_check("X leads on to Switzerland", Pause.menu.page() is MapPage)
	await _press(JOY_BUTTON_B, 0.1)
	await _wait(0.4)
	_check("B comes back", Pause.menu.page() is PlacePage)
	await _press(JOY_BUTTON_BACK, 0.12)
	await _wait(0.6)
	_check("Back closes it", Pause.menu == null and not _tree.paused)
	_check("the marker stays", Marker.here() != Vector2.INF)
	player.put_at(TerrainShape.shared().on_ground(here + Vector2(0, -57), 0.1), 0.0)
	await _wait(0.4)
	_check("until one gets there", Marker.here() == Vector2.INF)
	await _press(JOY_BUTTON_BACK, 2.0)
	await _wait(0.2)
	_check("holding Back opens the panel of the maker, no map", DebugPanel.is_open and Pause.menu == null)
	await _press(JOY_BUTTON_BACK, 2.0)
	_check("and closes it", not DebugPanel.is_open)


func _in_the_town() -> void:
	# Back to the middle first: a scene must not change under the feet of WorldStream while it prepares the next place.
	var walker := _tree.get_first_node_in_group(&"player") as Player
	walker.put_at(TerrainShape.shared().on_ground(Vector2(-60, -8), 0.1), 0.0)
	for i: int in 100:
		if TerrainShape.between == null and not TerrainShape.is_loading:
			break
		await _wait(0.1)
	Marker.put(Vector2(5, 5))
	_tree.change_scene_to_file(Journey.scene_of(&"lucerne_1478"))
	await _wait(3.0)
	_check("a marker belongs to its place", Marker.here() == Vector2.INF)
	var plan: GroundPlan = PlacePaint._plan
	plan.finish()
	var player := _tree.get_first_node_in_group(&"player") as Player
	var shape: TerrainShape = PlacePaint.land_at(player.global_position)
	var picture: Image = plan.texture.get_image() if DisplayServer.get_name() != "headless" else null
	_check("every place names what it has built", shape.footprints().size() > 300 and shape.crossings().size() == 4, "%d roofs, %d bridges" % [shape.footprints().size(), shape.crossings().size()])
	if picture != null:
		var missing: int = 0
		for house: Dictionary in shape.houses():
			var at := Vector2i((house.at as Vector2) + Vector2.ONE * TerrainShape.HALF)
			missing += int(picture.get_pixelv(at).r < 0.9)
		_check("each house stands on the map where it stands in the town", missing == 0, "%d missing" % missing)


func _press(button: JoyButton, seconds: float) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		Input.parse_input_event(event)
		await _wait(seconds)


## Real seconds, and some whole frames: also while the game stands still.
func _wait(seconds: float) -> void:
	await _tree.create_timer(seconds, true, false, true).timeout
	for i: int in 3:
		await _tree.process_frame


func _check(what: String, good: bool, details: String = "") -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
