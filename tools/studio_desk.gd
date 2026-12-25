class_name StudioDesk
extends Node
## Keeps one game open for many pictures. Whoever wants some writes
## request.json into the folder: {"shots": [name or shot, ...], "season": "spring"}.
## The desk takes them, deletes the request and writes done. In between nothing
## is drawn, so an open studio costs no graphics time.

## Seconds without a request until the game closes by itself.
const PATIENCE: float = 90.0
## It also closes when less memory than this is free, in gigabytes.
const MEMORY_LEFT: float = 6.0
## After so many seconds of drawing others get a turn between two pictures.
const SHARE_AFTER: float = 25.0
const IDLE_FPS: int = 8

var _folder: String
var _take: Callable


func _init(folder: String, take: Callable) -> void:
	_folder = folder
	_take = take
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	FileAccess.open(_folder + "/ready", FileAccess.WRITE).store_string("ready")
	var idle_since: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - idle_since < PATIENCE * 1000.0 and OS.get_memory_info().available > MEMORY_LEFT * 1.0e9:
		if FileAccess.file_exists(_folder + "/request.json"):
			await _serve()
			idle_since = Time.get_ticks_msec()
		_rest(true)
		await get_tree().create_timer(0.15).timeout
	DirAccess.remove_absolute(_folder + "/ready")
	get_tree().quit()


## Says in the log why the game went away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		print("somebody closed the window")


func _serve() -> void:
	_rest(false)
	var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_folder + "/request.json"))
	DirAccess.remove_absolute(_folder + "/request.json")
	get_parent().set("season", StringName(String(request.get("season", "spring"))))
	await GpuTurn.take(self)
	var since: int = Time.get_ticks_msec()
	for shot: Variant in request.shots:
		if Time.get_ticks_msec() - since > SHARE_AFTER * 1000.0:
			GpuTurn.give_back()
			await get_tree().create_timer(0.3).timeout
			await GpuTurn.take(self)
			since = Time.get_ticks_msec()
		await _take.call(shot)
	GpuTurn.give_back()
	FileAccess.open(_folder + "/done", FileAccess.WRITE).store_string("done")


func _rest(on: bool) -> void:
	RenderingServer.render_loop_enabled = not on
	Engine.max_fps = IDLE_FPS if on else 0
	get_tree().paused = on
