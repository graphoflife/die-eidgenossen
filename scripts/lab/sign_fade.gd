class_name SignFade
extends RefCounted
## A sign becomes a mere breath while it stands between the camera and the player.

const GONE: float = 0.88
const QUICK: float = 12.0

var middle: Vector3
var radius: float
var _parts: Array[GeometryInstance3D]
var _now: float = 0.0


## at: middle of the sign, in the space of its parent.
func _init(at: Vector3, wide: float, parts: Array[GeometryInstance3D]) -> void:
	middle = at
	radius = wide
	_parts = parts


func is_faded() -> bool:
	return _now > 0.5


## All in the space of the sign's parent.
func look(eye: Vector3, figure: Vector3, delta: float) -> void:
	var way: Vector3 = figure - eye
	var share: float = clampf((middle - eye).dot(way) / maxf(way.length_squared(), 0.01), 0.0, 1.0)
	# What stands behind the figure hides nothing.
	var hides: bool = middle.distance_to(eye + way * share) < radius and share * way.length() < way.length() - 0.25
	var next: float = lerpf(_now, 1.0 if hides else 0.0, 1.0 - exp(-QUICK * delta))
	if next < 0.01:
		next = 0.0
	if next == _now:
		return
	_now = next
	for part: GeometryInstance3D in _parts:
		part.transparency = GONE * _now
