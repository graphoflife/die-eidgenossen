class_name BodySkin
extends RefCounted
## The closed skin of an animal from the root of its tail over back and neck to
## the muzzle, given by a few rings in the side view. The rings between them
## follow a smooth curve.

## A ring: z, y, half height, half width, share (see AnimalSketch.SPINE), and
## if wanted how much wider it is above than below (-1 to 1).
var rings: Array = []
## Measures are in centimetres.
var unit: float = 0.01
## Feathers around the body, 0 = fur: pattern coordinates in metres.
var feathers: float = 0.0
## Length of a feather on body and head, centimetres.
var feather_body: float = 0.8
var feather_head: float = 0.3
## How boxy the body is: 2 = ellipse.
var square: float = 2.0

var _slices: Array = []


func _value(at: float, which: int) -> float:
	var i: int = clampi(int(at), 0, rings.size() - 2)
	var read := func(k: int) -> float:
		var ring: Array = rings[clampi(k, 0, rings.size() - 1)]
		return ring[which] if which < ring.size() else 0.0
	return cubic_interpolate(read.call(i), read.call(i + 1), read.call(i - 1), read.call(i + 2), at - i)


## Middle of the body there: (0, y, z).
func middle(at: float) -> Vector3:
	return Vector3(0, _value(at, 1), _value(at, 0)) * unit


## Point of the skin. angle: 0 = top, PI / 2 = right side, PI = below.
func point(at: float, angle: float) -> Vector3:
	var axis: Vector3 = (middle(minf(at + 0.05, rings.size() - 1.0)) - middle(maxf(at - 0.05, 0.0))).normalized()
	var up := Vector3(0, -axis.z, axis.y)
	var s: float = sin(angle)
	var c: float = cos(angle)
	if square != 2.0:
		s = signf(s) * pow(absf(s), 2.0 / square)
		c = signf(c) * pow(absf(c), 2.0 / square)
	var wide: float = maxf(_value(at, 3), 0.005) * (1.0 + _value(at, 5) * c * 0.5)
	return middle(at) + (Vector3.RIGHT * s * wide + up * c * maxf(_value(at, 2), 0.005)) * unit


## paint: (corner, place in centimetres with x >= 0, ring position, angle).
## bulge: the same arguments without the corner -> centimetres outwards.
func draw(sketch: AnimalSketch, steps: int, sides: int, paint: Callable, bulge := Callable()) -> void:
	var pieces: int = (rings.size() - 1) * steps
	var rows: int = pieces + 3
	var along := PackedFloat32Array([0.0])
	for i: int in pieces:
		var size: float = feather_size(float(i) / steps) * unit if feathers > 0.0 else 1.0
		along.append(along[i] + middle(float(i) / steps).distance_to(middle((i + 1.0) / steps)) / size)
	sketch.sheet(rows, sides, true, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var i: int = clampi(row - 1, 0, pieces)
		var at: float = float(i) / steps
		# The seam lies below.
		var angle: float = TAU * column / sides + PI
		corner.at = point(at, angle)
		if row == 0 or row == rows - 1:
			corner.at = middle(at)
		elif bulge.is_valid():
			var out: Vector3 = (corner.at - middle(at)).normalized()
			corner.at += out * bulge.call(corner.at / unit * Vector3(signf(corner.at.x) if corner.at.x != 0.0 else 1.0, 1, 1), at) * unit
		corner.part = AnimalSketch.SPINE
		corner.share = clampf(_value(at, 4), 0.0, 2.0)
		var turn: float = angle_difference(0.0, angle)
		# Feathers and hair point backwards.
		corner.uv = Vector2(turn / TAU * feathers, along[pieces] - along[i]) if feathers > 0.0 else Vector2(turn * _value(at, 2) * unit, along[pieces] - along[i])
		corner.size = feather_size(at) * unit
		corner.kind = AnimalSketch.EDGED if feathers > 0.0 else AnimalSketch.FUR
		corner.amount = 0.0
		corner.gloss = 0.1
		corner.sheen = 0.0
		corner.thin = 0.0
		var place: Vector3 = corner.at / unit
		place.x = absf(place.x)
		paint.call(corner, place, at, absf(turn)))


func feather_size(at: float) -> float:
	return lerpf(feather_body, feather_head, clampf(_value(at, 4), 0.0, 1.0))


## Half width of the body at a height and place along it, metres; 0 outside.
func width_at(y: float, z: float) -> float:
	const SAMPLES: int = 90
	if _slices.is_empty():
		for i: int in SAMPLES + 1:
			var at: float = (rings.size() - 1.0) * i / SAMPLES
			_slices.append([middle(at), point(at, 0.0), point(at, PI), maxf(_value(at, 3), 0.005) * unit])
	var widest: float = 0.0
	for i: int in SAMPLES:
		var here: Array = _slices[i]
		var next: Array = _slices[i + 1]
		var axis: Vector3 = next[0] - here[0]
		var place := Vector3(0, y, z)
		if (place - here[0]).dot(axis) < 0.0 or (place - next[0]).dot(axis) > 0.0:
			continue
		var up: Vector3 = here[1] - here[2]
		var high: float = (place - here[0]).dot(up) / up.length_squared() * 2.0
		if absf(high) < 1.0:
			widest = maxf(widest, here[3] * pow(1.0 - pow(absf(high), square), 1.0 / square))
	return widest
