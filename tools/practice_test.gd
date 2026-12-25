extends Node
## Open tools/practice_test.tscn and press F6, works headless. The way of a player:
## from the title to the lab, into a lane, the bow is in hand, and through the door to
## the old practice ground, to a board, its card, and the bow is in hand.
## In a window it takes pictures into .godot/ui_pics/.

const PICTURES: String = "res://.godot/ui_pics/practice_%s.png"

var _failures: int = 0
var _tree: SceneTree


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = true
	_tree = get_tree()
	get_parent().remove_child.call_deferred(self)
	await _tree.process_frame
	_run.call_deferred()


func _run() -> void:
	_tree.root.add_child(self)
	_tree.change_scene_to_file(Journey.TITLE_SCENE)
	await _wait(1.0)
	var page := (_tree.current_scene.menu as Menu).page() as MainPage
	var line: MenuChoice
	for one: Node in page.find_children("*", "Button", true, false):
		if (one as MenuChoice).text == "menu.practice":
			line = one
	_check("the title offers the practice ground", line != null)
	line.grab_focus()
	await _wait(0.4)
	await _picture("title")
	await _press(KEY_ENTER)
	while TerrainShape.place != &"lab" or Journey.is_busy():
		await _tree.process_frame
	await _wait(1.0)
	_check("and leads there, in summer", _tree.current_scene.scene_file_path == Journey.SCENES[&"lab"] and Season.current == &"summer")
	var hall := _tree.get_first_node_in_group(&"lab") as LabHall
	hall.go_to(&"bow")
	await _wait(1.0)
	# The interface shows the card of a lane on the first visit.
	if Pause.menu != null:
		await _picture("card")
		await _press(KEY_ENTER)
		await _wait(0.6)
	_check("a card that was tried in the lab is not new any more", not HowTo.is_new(&"bow"))
	var player := _tree.get_first_node_in_group(&"player") as Player
	_check("in the lane the bow is in hand and the game runs", player.skill is Archery and not _tree.paused and Pause.menu == null)
	hall.go_through(&"dev")
	while TerrainShape.place != &"dev" or Journey.is_busy():
		await _tree.process_frame
	_check("the door leads to the old practice ground", _tree.current_scene.scene_file_path == Journey.SCENES[&"dev"])
	await _wait(1.0)
	var ground := _tree.current_scene.find_children("*", "PracticeGround", true, false)[0] as PracticeGround
	var with_card: Array[StringName] = []
	for id: StringName in ground.stations:
		if (ground.stations[id] as Station).card != &"":
			with_card.append(id)
	_check("boards know their cards", with_card.has(&"bow") and with_card.has(&"straw"), str(with_card))
	# From here on as somebody who has not been in the lab.
	HowTo.forget()
	for round: int in 2:
		ground.player().put_at((ground.stations[&"bow"] as Station).spot.global_position, 0.0)
		await _wait(0.6)
		await _tap(&"interact")
		await _wait(0.5)
		if round == 0:
			_check("the board shows its card first", Pause.menu != null and Pause.menu.page() is HowToPage and _tree.paused)
			await _picture("card")
			await _press(KEY_ESCAPE)
			await _wait(0.6)
			_check("back leaves the card and nothing begins", ground.player().skill == null and Pause.menu == null and not _tree.paused)
			await _tap(&"interact")
			await _wait(0.5)
			await _press(KEY_ENTER)
			await _wait(0.6)
		_check("round %d: the bow is in hand and the game runs" % (round + 1), ground.player().skill is Archery and not _tree.paused and Pause.menu == null)
		ground.player().put_away()
		await _wait(1.2)
	print("practice test: %d failure(s)" % _failures)
	_tree.quit(_failures)


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await _tree.process_frame
		await _tree.process_frame


func _tap(action: StringName) -> void:
	# Pressed for whole pictures: on a busy machine several steps fit into one.
	await _tree.process_frame
	Input.action_press(action)
	await _tree.process_frame
	await _tree.process_frame
	Input.action_release(action)


func _wait(seconds: float) -> void:
	await _tree.create_timer(seconds).timeout


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_tree.root.get_texture().get_image().save_png(PICTURES % title)


func _check(what: String, good: bool, details: String = "") -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
