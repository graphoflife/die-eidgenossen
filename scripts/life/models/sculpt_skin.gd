class_name SculptSkin
extends BodySkin
## The skin of a large animal: the rings of BodySkin carry the trunk, and
## muscles and bones lie on it like lumps of clay, joined softly. Where they
## belong to a leg the skin goes along with that leg.
## Rings have one more value here: [z, y, half height, half width, share, wider
## above, tilt]. tilt: which way the body runs there, degrees above level.

## One lump: a rounded stick from a to b, on both sides of the body.
class Lump:
	var a: Vector3
	var b: Vector3
	var thick_a: float
	var thick_b: float
	## How softly it joins the rest, centimetres.
	var soft: float
	var hollow: bool = false
	## 0 = body, else AnimalSketch.FRONT_LEG or HIND_LEG, and how much of the
	## skin at both ends goes along with that leg.
	var leg: int = 0
	var goes_a: float = 0.0
	var goes_b: float = 0.0
	## Breast and dewlap: the head above them does not see them.
	var breast: bool = false


	func distance(p: Vector3) -> float:
		var way: Vector3 = b - a
		var t: float = clampf((p - a).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
		return p.distance_to(a + way * t) - lerpf(thick_a, thick_b, t)


	func scaled(f: float) -> void:
		a *= f
		b *= f
		thick_a *= f
		thick_b *= f
		soft *= f


const REACH: float = 26.0

var lumps: Array[Lump] = []
## Rows between two rings, by ring; the head needs more.
var rows_between: Callable
## (place, ring position) -> how much a corner follows the lower jaw, 0-1.
var jaw: Callable
## Leg part -> its four joints on the right side, centimetres.
var joints: Dictionary = {}
## Animals larger than a goat are sculpted with this reach outwards.
var size: float = 1.0

var _row_lumps: Array[Lump] = []


## Forwards and upwards of the ring there.
func frame(at: float) -> Array[Vector3]:
	var tilt: float = deg_to_rad(_value(at, 6))
	return [Vector3(0, sin(tilt), -cos(tilt)), Vector3(0, cos(tilt), sin(tilt))]


func _base_radius(at: float, angle: float) -> float:
	var s: float = absf(sin(angle))
	var c: float = cos(angle)
	var wide: float = maxf(_value(at, 3), 0.005) * (1.0 + _value(at, 5) * c * 0.5)
	var high: float = maxf(_value(at, 2), 0.005)
	return pow(pow(s / wide, square) + pow(absf(c) / high, square), -1.0 / square)


var _breast_fades: float = 0.0


func _gather(at: float) -> void:
	var forward: Vector3 = frame(at)[0]
	var here: Vector3 = middle(at) / unit
	_row_lumps.clear()
	_breast_fades = smoothstep(0.45, 1.0, _value(at, 4)) * 30.0 * size
	for lump: Lump in lumps:
		var u: float = (lump.a - here).dot(forward)
		var v: float = (lump.b - here).dot(forward)
		var near: float = 0.0 if u * v < 0.0 else minf(absf(u), absf(v))
		if near < maxf(lump.thick_a, lump.thick_b) + lump.soft:
			_row_lumps.append(lump)


## Distance to the skin, less than 0 inside. p on the right side.
func _field(base: float, p: Vector3) -> float:
	var field: float = base
	for lump: Lump in _row_lumps:
		if not lump.hollow:
			var d: float = lump.distance(p) + (_breast_fades if lump.breast else 0.0)
			var h: float = maxf(lump.soft - absf(field - d), 0.0) / lump.soft
			field = minf(field, d) - h * h * lump.soft * 0.25
	for lump: Lump in _row_lumps:
		if lump.hollow:
			var d: float = -lump.distance(p)
			var h: float = maxf(lump.soft - absf(field - d), 0.0) / lump.soft
			field = maxf(field, d) + h * h * lump.soft * 0.25
	return field


func _cast(at: float, angle: float) -> Vector3:
	var up: Vector3 = frame(at)[1]
	var out: Vector3 = Vector3.RIGHT * absf(sin(angle)) + up * cos(angle)
	var here: Vector3 = middle(at) / unit
	var base: float = _base_radius(at, angle)
	var r: float = base + REACH * size
	for i: int in 40:
		var d: float = _field((r - base) * 0.75, here + out * r)
		if d < 0.004:
			break
		r -= d * 0.85
	var p: Vector3 = here + out * maxf(r, 0.0)
	return Vector3(p.x * (-1.0 if sin(angle) < 0.0 else 1.0), p.y, p.z) * unit


func point(at: float, angle: float) -> Vector3:
	_gather(at)
	return _cast(at, angle)


## From a place outside straight along a line until the skin is met, centimetres.
func hit(from: Vector3, way: Vector3) -> Vector3:
	var p: Vector3 = from
	for i: int in 40:
		var at: float = ring_near(p)
		_gather(at)
		var off: Vector3 = p - middle(at) / unit
		var up: Vector3 = frame(at)[1]
		var angle: float = atan2(absf(off.x), off.dot(up))
		var d: float = _field((Vector2(off.x, off.dot(up)).length() - _base_radius(at, angle)) * 0.75, Vector3(absf(p.x), p.y, p.z))
		if absf(d) < 0.01:
			break
		p += way * d * 0.8
	return p


## The ring position whose plane goes through this place.
func ring_near(p: Vector3) -> float:
	var best: float = 0.0
	var least: float = INF
	for i: int in (rings.size() - 1) * 6 + 1:
		var at: float = i / 6.0
		var here: Vector3 = middle(at) / unit
		var off: float = absf((p - here).dot(frame(at)[0])) + 0.05 * p.distance_to(here)
		if off < least:
			least = off
			best = at
	for step: float in [0.08, 0.04, 0.02, 0.01]:
		for side: float in [-step, step]:
			var at: float = clampf(best + side, 0.0, rings.size() - 1.0)
			var here: Vector3 = middle(at) / unit
			var off: float = absf((p - here).dot(frame(at)[0])) + 0.05 * p.distance_to(here)
			if off < least:
				least = off
				best = at
	return best


## Which leg a place of the skin follows: [part, position along the leg, 0-1].
func leg_at(p: Vector3) -> Array:
	var part: int = 0
	var most: float = 0.0
	for lump: Lump in _row_lumps:
		if lump.leg == 0:
			continue
		var way: Vector3 = lump.b - lump.a
		var t: float = clampf((p - lump.a).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
		var away: float = p.distance_to(lump.a + way * t) / lerpf(lump.thick_a, lump.thick_b, t)
		var weight: float = smoothstep(2.0, 0.95, away) * lerpf(lump.goes_a, lump.goes_b, t)
		if weight > most:
			most = weight
			part = lump.leg
	if part == 0:
		return [0, 0.0, 0.0]
	return [part, share_along(part, p), most]


func share_along(part: int, p: Vector3) -> float:
	var chain: Array = joints[part]
	var best: float = 0.0
	var least: float = INF
	for i: int in 3:
		var way: Vector3 = chain[i + 1] - chain[i]
		var t: float = clampf((p - chain[i]).dot(way) / way.length_squared(), 0.0, 1.0)
		var away: float = p.distance_to(chain[i] + way * t)
		if away < least:
			least = away
			best = i + t
	return best


## The rows, as ring positions.
func rows(simple: bool) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i: int in rings.size() - 1:
		var many: int = rows_between.call(i, simple)
		for k: int in many:
			result.append(i + float(k) / many)
	result.append(rings.size() - 1.0)
	return result


## paint: as in BodySkin.draw.
func draw_sculpted(sketch: AnimalSketch, simple: bool, sides: int, paint: Callable) -> void:
	var at_row: PackedFloat32Array = rows(simple)
	var many: int = at_row.size()
	var along := PackedFloat32Array([0.0])
	for i: int in many - 1:
		along.append(along[i] + middle(at_row[i]).distance_to(middle(at_row[i + 1])))
	sketch.sheet(many + 2, sides, true, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var i: int = clampi(row - 1, 0, many - 1)
		var at: float = at_row[i]
		if column == 0:
			_gather(at)
		var angle: float = TAU * column / sides + PI
		if row == 0 or row == many + 1:
			corner.at = middle(at)
		else:
			corner.at = _cast(at, angle)
		var place: Vector3 = corner.at / unit
		place.x = absf(place.x)
		var turn: float = angle_difference(0.0, angle)
		var share: float = clampf(_value(at, 4), 0.0, 2.0)
		if share > 0.0 and share < 1.6 and absf(turn) > 1.6:
			# What hangs far below the neck stays with the breast.
			var out: float = corner.at.distance_to(middle(at)) / (_base_radius(at, angle) * unit)
			share *= lerpf(1.0, 0.25, smoothstep(1.05, 1.7, out) * smoothstep(1.6, 0.9, share))
		var leg: Array = leg_at(place)
		corner.part = leg[0] if leg[2] > 0.0 else AnimalSketch.SPINE
		corner.share = leg[1] if leg[2] > 0.0 else share
		# The shader tells left from right by the side of the middle.
		if leg[2] > 0.0 and absf(corner.at.x) < 0.0005:
			corner.part = AnimalSketch.SPINE
			corner.share = share
		corner.folded = Vector3(leg[2], jaw.call(place, at) if jaw.is_valid() else 0.0, share)
		corner.uv = Vector2(turn * _value(at, 2) * unit, along[many - 1] - along[i])
		corner.size = 0.004
		corner.kind = AnimalSketch.FUR
		corner.amount = 0.0
		corner.gloss = 0.1
		corner.sheen = 0.0
		corner.thin = 0.0
		paint.call(corner, place, at, absf(turn)))
