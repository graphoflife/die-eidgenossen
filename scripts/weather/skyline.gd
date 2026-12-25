class_name Skyline
extends RefCounted
## How high a light stands above the mountains, seen from the camera. Looking
## along the land is slow, so every frame looks only a part of the way.

## Pieces of the way looked at in one frame.
const STEPS_PER_FRAME: int = 6
## Beyond this move the old answer is worth nothing, metres.
const JUMP: float = 15.0
## But nobody flies faster than this, metres per second. Without it a slow picture in fast
## flight would count as a jump, and looking all the way would make the next one slow too.
const FASTEST: float = 900.0
## The same when somebody has set the clock.
const TURN: float = 0.05
## Share of the way to a new answer that is taken in one frame.
const SOFTNESS: float = 0.25

var _shape: TerrainShape = TerrainShape.shared()
## Where the camera was in the last frame, and where the look now under way began.
var _last := Vector3.INF
var _from := Vector3.ZERO
var _way := Vector2.ZERO
var _distance: float = 0.0
var _steepest: float = -1.0
var _found: float = -1.0
var _shown: float = -1.0
var _frame: int = -1
## When it was asked last, microseconds.
var _asked: int = 0


## Degrees above the skyline. Ask as often as you like, it works once per frame.
func degrees(from: Vector3, towards: Vector3) -> float:
	var flat: float = maxf(Vector2(towards.x, towards.z).length(), 0.001)
	var way := Vector2(towards.x, towards.z) / flat
	if _frame != Engine.get_process_frames():
		_frame = Engine.get_process_frames()
		var now: int = Time.get_ticks_usec()
		var jump: float = maxf(JUMP, FASTEST * (now - _asked) / 1.0e6)
		_asked = now
		if from.distance_to(_last) > jump or way.distance_to(_way) > TURN:
			_begin(from, way)
			_look(1000)
			_shown = _found
		else:
			if _distance >= TerrainShape.SKYLINE_REACH:
				_begin(from, way)
			_look(STEPS_PER_FRAME)
			_shown = lerpf(_shown, _found, SOFTNESS)
		_last = from
	return rad_to_deg(atan(towards.y / flat) - atan(_shown))


## The zero point has moved.
func move(shape: TerrainShape, by: Vector3) -> void:
	_shape = shape
	_last += by
	_from += by


func _begin(from: Vector3, way: Vector2) -> void:
	_from = from
	_way = way
	_distance = TerrainShape.SKYLINE_FROM
	_steepest = -1.0


func _look(most: int) -> void:
	for i: int in most:
		if _distance >= TerrainShape.SKYLINE_REACH:
			break
		_steepest = maxf(_steepest, _shape.rise_at(_from, _way, _distance))
		_distance *= TerrainShape.SKYLINE_STEP
	if _distance >= TerrainShape.SKYLINE_REACH:
		_found = _steepest
