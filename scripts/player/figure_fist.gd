class_name FigureFist
extends RefCounted
## How a hand closes around a shaft of a certain thickness: the shaft lies in the palm, each
## finger bends until it touches it, and the thumb comes over it from the other side.
## All in the plane across the shaft, seen from the wrist of the right hand: x negative is
## where the palm looks, y negative where the fingers go.

## The knuckle, half a finger's thickness, and how long its three parts are, metres.
const KNUCKLE := Vector2(0.0025, -0.086)
const FINGER: float = 0.0105
const PARTS: Array[float] = [0.042, 0.032, 0.030]
## Where the skin of the palm is.
const PALM: float = -0.0135
## The first joint bends so far, degrees; around something thin a little further.
const FIRST: float = 82.0
const FIRST_THIN: float = 90.0
## Round something thicker than a shaft, a pot, the hand lies open: half thickness, degrees.
const OPEN: Array[Vector2] = [Vector2(0.034, 82.0), Vector2(0.060, 58.0), Vector2(0.100, 38.0), Vector2(0.130, 28.0)]
const MOST: float = 105.0
const THUMB := Vector2(-0.010, -0.030)
const THUMB_THICK: float = 0.0115
const THUMB_PART: float = 0.049
## A thumb at rest points inwards already, degrees.
const THUMB_RESTS: float = 8.0
const USUAL: float = 0.0145

## Middle of the shaft.
var middle := Vector2.ZERO
## Bends of the three joints of the fingers, and turns of both of the thumb, radians.
var bends: Array[float] = [0.0, 0.0, 0.0]
var thumb: Array[float] = [0.0, 0.0]

static var _known: Dictionary[int, FigureFist] = {}


static func around(thick: float) -> FigureFist:
	var key: int = roundi(clampf(thick, 0.004, 0.130) * 2000.0)
	if key not in _known:
		_known[key] = FigureFist.new(key / 2000.0)
	return _known[key]


func _init(thick: float) -> void:
	var angle: float = deg_to_rad(FIRST_THIN if thick < 0.011 else FIRST)
	for i: int in OPEN.size() - 1:
		if thick > OPEN[i].x:
			angle = deg_to_rad(remap(thick, OPEN[i].x, OPEN[i + 1].x, OPEN[i].y, OPEN[i + 1].y))
	middle.x = PALM - thick
	middle.y = KNUCKLE.y + (FINGER + thick + (middle.x - KNUCKLE.x) * cos(angle)) / sin(angle)
	bends[0] = angle
	var joint: Vector2 = KNUCKLE
	for i: int in 2:
		joint += _way(angle) * PARTS[i]
		var to: Vector2 = middle - joint
		var touches: float = PI - asin(minf((FINGER * 0.93 + thick) / to.length(), 1.0)) - atan2(-to.x, to.y)
		bends[i + 1] = clampf(wrapf(touches - angle, -0.5, TAU - 0.5), 0.0, deg_to_rad(MOST))
		angle += bends[i + 1]
	var from: Vector2 = middle - THUMB
	var over: float = minf(atan2(-from.x, -from.y) + asin(minf((THUMB_THICK + thick) / from.length(), 1.0)), deg_to_rad(MOST))
	var left: Vector2 = middle - THUMB - _way(over) * THUMB_PART
	var down: float = atan2(-left.x, -left.y) + asin(minf((THUMB_THICK + thick) / left.length(), 1.0))
	thumb = [over - deg_to_rad(THUMB_RESTS), clampf(down - over, -deg_to_rad(85.0), 0.0)]


static func _way(angle: float) -> Vector2:
	return Vector2(-sin(angle), -cos(angle))


## Half the thickness of a model where a hand holds it, across its y axis; -1 = nothing there.
static func measure(model: Node3D, at: float) -> float:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := part as MeshInstance3D
		var into: Transform3D = Transform3D.IDENTITY
		var up: Node = piece
		while up != model:
			into = (up as Node3D).transform * into
			up = up.get_parent()
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			for k: int in 3:
				var a: Vector3 = into * faces[i + k]
				var b: Vector3 = into * faces[i + (k + 1) % 3]
				if (a.y > at) != (b.y > at):
					var cut: Vector3 = a.lerp(b, (at - a.y) / (b.y - a.y))
					low = low.min(Vector2(cut.x, cut.z))
					high = high.max(Vector2(cut.x, cut.z))
	return (high.x - low.x + high.y - low.y) * 0.25 if high.x > low.x else -1.0
