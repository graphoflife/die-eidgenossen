class_name LandLoader
extends RefCounted
## Reads the heights of the country and shapes the land of the title in a
## thread of its own, so that the menu never stands still. Nobody else may ask
## for land before is_done().

static var _thread: Thread


static func begin(place: StringName, year: int) -> void:
	finish()
	WorldTime.use(year)
	TerrainShape.use(place)
	if not Ahead.side_by_side:
		Ahead.do_here(TerrainShape.shared)
		return
	_thread = Thread.new()
	_thread.start(func() -> void:
		ShaderShelf.make_first()
		TerrainShape.shared())


static func is_done() -> bool:
	if _thread != null and not _thread.is_alive():
		finish()
	return _thread == null


## Waits for the thread if it still runs. It asks the renderer for things, which
## only the main thread hands out: whoever just waits, waits for ever.
static func finish() -> void:
	if _thread != null:
		while _thread.is_alive():
			Ahead.serve()
		_thread.wait_to_finish()
		_thread = null
