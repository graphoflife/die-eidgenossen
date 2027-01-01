extends Node
## Ends the game at the worst moments: while a picture of the slopes is painted and read back from
## the graphics card, and while a place is being put up. Needs a window. Good is only an end
## without "Aborted" or a signal after the last line: look at the exit code.

enum When {PAINTING, PUT_UP}

@export var when: When = When.PAINTING
@export var from := Vector2(647000, 199000)
@export var year: int = 1478
## Pictures after the moment has come.
@export var pictures_later: int = 26
@export var limit: float = 120.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Weather.auto_change = false
	OpenShape.choose(from)
	if when == When.PUT_UP:
		await _put_up()
	else:
		await _fly()
	var began: int = Time.get_ticks_msec()
	Journey.farewell.tree_exiting.connect(func() -> void:
		print("ok    the game ends %.1f s after it was asked, nothing in work any more" % ((Time.get_ticks_msec() - began) / 1000.0) if LandRelief.working == 0 else "FAIL  pictures are still in work")
		print("stream quit test: %d failure(s)" % mini(LandRelief.working, 1)))
	Journey.farewell.quit()


func _fly() -> void:
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	Flying.toggle(get_tree().get_first_node_in_group(&"player"))
	Input.action_press(&"jump")
	await get_tree().create_timer(3.0).timeout
	Input.action_release(&"jump")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	while not Journey.stream.is_away() or LandRelief.working == 0:
		await get_tree().process_frame
	for i: int in pictures_later:
		await RenderingServer.frame_post_draw
	print("      asked to end with %d picture(s) in work" % LandRelief.working)


func _put_up() -> void:
	var loader := PlaceLoader.new()
	add_child(loader)
	loader.fetch(Journey.scene_of(&"open"))
	await loader.build(&"open")
	loader.put_up(func(_part: Node) -> void: pass)
	for i: int in 12:
		await get_tree().process_frame
	print("      asked to end while \"%s\"" % loader.doing)


func _watch() -> void:
	await get_tree().create_timer(limit).timeout
	print("FAIL  in time")
	get_tree().quit(1)
