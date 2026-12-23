class_name RockMarks
extends RefCounted
## Paints how far each point of a rock is from its cracks and veins. The
## picture is octahedral: a direction from the middle of the rock is one pixel.
## shaders/include/rock_marks.gdshaderinc makes depth and edges of it.

enum Kind {THROUGH, QUARTZ, SKIN}

const PIXELS: int = 192
## Metres that are full white.
const REACH: float = 0.08

var _far := PackedByteArray()


func _init() -> void:
	_far.resize(PIXELS * PIXELS * 3)
	_far.fill(255)


## line: points on the skin, in the space of the rock. It thins out at both ends.
func add(line: PackedVector3Array, kind: Kind, ends: float = 0.045) -> void:
	for i: int in line.size() - 1:
		var from_end: int = mini(i, line.size() - 2 - i)
		_segment(line[i], line[i + 1], kind, ends * maxf(1.0 - from_end / 3.0, 0.0))


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGB8, _far))


func _segment(a: Vector3, b: Vector3, kind: Kind, thin: float) -> void:
	var pa: Vector2 = _pixel(a)
	var pb: Vector2 = _pixel(b)
	var per_metre: float = pa.distance_to(pb) / maxf(a.distance_to(b), 0.001)
	var margin: float = clampf(REACH * per_metre * 1.2, 6.0, 16.0)
	var low: Vector2i = Vector2i((pa.min(pb) - Vector2.ONE * margin).floor()).clampi(0, PIXELS - 1)
	var high: Vector2i = Vector2i((pa.max(pb) + Vector2.ONE * margin).ceil()).clampi(0, PIXELS - 1)
	var away: float = (a.length() + b.length()) * 0.5
	var along: Vector3 = b - a
	var long: float = along.length_squared()
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var way: Vector3 = _direction(x, y)
			var share: float = clampf((way * away - a).dot(along) / long, 0.0, 1.0)
			# The skin is not equally far from the middle everywhere.
			var p: Vector3 = way * lerpf(a.length(), b.length(), share)
			var far: int = mini(int((p.distance_to(a + along * share) + thin) / REACH * 255.0), 255)
			var i: int = (y * PIXELS + x) * 3 + kind
			if far < _far[i]:
				_far[i] = far


static func _pixel(p: Vector3) -> Vector2:
	p = Vector3(p.x, (p.y - p.z) * 0.70711, (p.y + p.z) * 0.70711)
	p /= absf(p.x) + absf(p.y) + absf(p.z)
	var at := Vector2(p.x, p.y)
	if p.z < 0.0:
		at = Vector2((1.0 - absf(p.y)) * (1.0 if p.x >= 0.0 else -1.0), (1.0 - absf(p.x)) * (1.0 if p.y >= 0.0 else -1.0))
	return (at * 0.5 + Vector2(0.5, 0.5)) * PIXELS - Vector2(0.5, 0.5)


static func _direction(x: int, y: int) -> Vector3:
	var at := Vector2(x + 0.5, y + 0.5) / PIXELS * 2.0 - Vector2.ONE
	var p := Vector3(at.x, at.y, 1.0 - absf(at.x) - absf(at.y))
	if p.z < 0.0:
		p.x = (1.0 - absf(at.y)) * (1.0 if at.x >= 0.0 else -1.0)
		p.y = (1.0 - absf(at.x)) * (1.0 if at.y >= 0.0 else -1.0)
	return Vector3(p.x, (p.z + p.y) * 0.70711, (p.z - p.y) * 0.70711).normalized()
