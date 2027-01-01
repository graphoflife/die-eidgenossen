extends Node
## Open tools/quit_open_look.tscn in a real window. Ends the game so many seconds after open land has come, while its
## pictures are being made. Look at the exit code: 0 is good, 134 is the open fault in docs/todo/quitting.md.
@export var after: float = 0.1
func _ready() -> void:
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	OpenShape.choose(Vector2(668000, 212000))
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().scene_changed
	await get_tree().create_timer(after).timeout
	print("QUIT with tasks beside: ", Ahead._running)
	var began: int = Time.get_ticks_msec()
	tree_exiting.connect(func() -> void: print("END after ", Time.get_ticks_msec() - began, " ms, tasks left: ", Ahead._running))
	Journey.farewell.quit(0)
