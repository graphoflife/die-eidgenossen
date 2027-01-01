class_name Farewell
extends Node
## The end of the game, also in the middle of a journey. The window goes at once; behind it
## whoever still builds something stops, and only then the game takes itself apart. Waiting
## for them in _exit_tree() is not enough: a scene or shader that is read on another core
## sometimes needs whole pictures of the main thread, and both would wait for ever.

## Longer than this nobody is waited for, seconds.
@export var at_most: float = 20.0

var _goes: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func quit(code: int = 0) -> void:
	if _goes:
		return
	_goes = true
	AudioServer.set_bus_mute(0, true)
	# An unseen window would otherwise get only one picture a second.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().mode = Window.MODE_MINIMIZED
	get_tree().call_group(PlaceLoader.GROUP, &"stop")
	var began: int = Time.get_ticks_msec()
	while _is_working() and Time.get_ticks_msec() - began < at_most * 1000.0:
		if LandRelief.working > 0:
			# Behind a hidden window nothing is drawn by itself, and the painter waits for pictures.
			RenderingServer.force_draw(false)
		await get_tree().process_frame
	# The land asks for its next piece in every picture. So first nobody does anything any more, then what has been
	# begun comes to its end: it asks autoloads that would be gone.
	get_tree().root.propagate_call(&"set_process", [false])
	get_tree().root.propagate_call(&"set_physics_process", [false])
	while Ahead.is_busy() and Time.get_ticks_msec() - began < at_most * 1000.0:
		await get_tree().process_frame
	get_tree().quit(code)


func _is_working() -> bool:
	return LandRelief.working > 0 or not LandLoader.is_done() or PlaceLoader.is_reading() or get_tree().get_nodes_in_group(PlaceLoader.GROUP).any(func(one: PlaceLoader) -> bool: return one.is_working())
