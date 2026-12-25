extends Node
## Does the main thread ever wait for ever? Open tools/wait_test.tscn and press F6,
## also with --headless. Another thread makes the shared materials, which reads
## pictures back from the renderer, and the main thread wants the same ones at
## different moments, or waits for a task that does it. See Ahead.take().

## So long after the other thread the main thread asks, milliseconds.
@export var moments: Array[int] = [0, 5, 30, 120, 300]
## Standing still for so long counts as hanging, seconds.
## Places built and left again while others still read.
@export var rounds: int = 12
@export var patience: float = 20.0

var _moved: int = 0
var _doing: String = ""
var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	_moved = Time.get_ticks_msec()
	var guard := Thread.new()
	guard.start(_watch)
	var works: Dictionary[String, Callable] = {
		"patterns": func() -> void: Patterns.stack(),
		"material of buildings": func() -> void: BuildingParts.material(),
		"trees": func() -> void:
			TreeKinds.material()
			TreeKinds.near_arrays("spruce"),
	}
	for title: String in works:
		for late: int in moments:
			_begin("%s, both want them, %d ms apart" % [title, late])
			var other := Thread.new()
			other.start(works[title])
			OS.delay_msec(late)
			works[title].call()
			while other.is_alive():
				await get_tree().process_frame
			other.wait_to_finish()
			print("ok    ", _doing)
		_begin("%s, waiting for the task" % title)
		Ahead.wait_for(WorkerThreadPool.add_task(works[title]))
		print("ok    ", _doing)
	await _many_places()
	_doing = ""
	guard.wait_to_finish()
	var found: Array[String] = _errors.take()
	for one: String in found.slice(0, 5):
		print("      ", one)
	print("%s no errors" % ("ok   " if found.is_empty() else "FAIL "))
	print("wait test: %d failure(s)" % (_failures + int(not found.is_empty())))
	get_tree().quit()


## Places come and go: the patterns are forgotten while others read them, and
## more threads fill the renderer. All pictures must be there every time.
func _many_places() -> void:
	const SIDE: int = 1024
	var grey: Array[int] = [0]
	for round: int in rounds:
		_begin("many places, round %d" % (round + 1))
		var threads: Array[Thread] = []
		for i: int in 4:
			threads.append(Thread.new())
			threads[i].start(func() -> void:
				for k: int in 30:
					ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8))
				var made: Texture2DArray = Patterns.stack()
				if made == null or made.get_layers() != Patterns.NAMES.size() or made.get_width() != SIDE:
					grey[0] += 1
				if i == 0:
					Patterns.forget())
		while threads.any(func(one: Thread) -> bool: return one.is_alive()):
			await get_tree().process_frame
		for one: Thread in threads:
			one.wait_to_finish()
	print("%s many places in a row: %d times something was missing" % ["ok   " if grey[0] == 0 else "FAIL ", grey[0]])
	_failures += int(grey[0] > 0)


func _begin(what: String) -> void:
	BuildingParts.forget()
	TreeKinds.forget()
	Patterns.forget()
	_doing = what
	_moved = Time.get_ticks_msec()


## Whoever hangs cannot say so: this thread does, and ends the game.
func _watch() -> void:
	while _doing != "" or _moved == 0 or Time.get_ticks_msec() - _moved < 100:
		if Time.get_ticks_msec() - _moved > patience * 1000.0:
			print("FAIL  hangs for ever: ", _doing)
			print("wait test: 1 failure(s)")
			OS.kill(OS.get_process_id())
		OS.delay_msec(50)
