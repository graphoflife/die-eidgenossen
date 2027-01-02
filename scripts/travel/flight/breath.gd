class_name Breath
extends RefCounted
## Work on another core stops while the main thread runs scripts, and goes on while it draws and waits for the screen.
## In the build one plays with, the engine looks up every object a script touches in one list with one lock: scripts
## on two cores hold each other up, and pictures of 12 ms became 50 to 70 ms. Drawing does not need that list.
##
## Loops of work that can wait call Breath.take() every millisecond or less. RULE: never while holding a lock that the
## main thread may want. Should it wait for that work all the same, it loses MOST_MS once and no more.

## Off until it has been measured in a window in turns against a state without it: it may also starve the other cores.
const IS_USED: bool = false
## So long a core waits at most in one picture, milliseconds.
const MOST_MS: int = 24
const LOOKS_USEC: int = 150

## On a journey the picture is a film: there the place comes first.
static var is_on: bool = false
## The main thread runs scripts just now.
static var _busy: bool = false
static var _picture: int = 0
## In this picture somebody has waited too long already.
static var _tired_in: int = -1
static var _main: int = -1


## Once, from the main thread.
static func begin(tree: SceneTree) -> void:
	if not IS_USED or _main >= 0 or not Ahead.side_by_side:
		return
	_main = OS.get_thread_caller_id()
	tree.physics_frame.connect(_scripts_begin)
	tree.process_frame.connect(_scripts_begin)
	RenderingServer.frame_pre_draw.connect(_scripts_end)


static func take() -> void:
	if not _busy or not is_on or _tired_in == _picture or OS.get_thread_caller_id() == _main:
		return
	var picture: int = _picture
	var until: int = Time.get_ticks_msec() + MOST_MS
	while _busy and _picture == picture:
		OS.delay_usec(LOOKS_USEC)
		if Time.get_ticks_msec() > until:
			_tired_in = picture
			return


static func _scripts_begin() -> void:
	is_on = not Journey.is_busy()
	_busy = true


static func _scripts_end() -> void:
	_busy = false
	_picture += 1
