class_name KitBridge
extends RefCounted
## Plain bridge of wood over a brook or a ditch. The deck is a KitLine that begins and
## ends flat on firm land, so nobody trips and nothing hangs in the air.

const RISE: float = 0.26               ## the deck lies so much over the banks
const RISE_LONG: float = 1.5           ## and gets there over this length
const RAIL: float = 0.95
const DEEP_ENOUGH: float = 0.8         ## a rail only where one could fall so far
const BAY: float = 2.2

var line: KitLine
var wide: float = 2.8
## Height of the land at a point: func(Vector2) -> float.
var land := Callable()


## `course`: from firm land to firm land; it may bend with the road.
func _init(course: PackedVector2Array, width: float, land_at: Callable) -> void:
	land = land_at
	wide = width
	line = KitLine.new(course, 0.55, false)
	var long: float = line.walked[-1]
	var a: float = land.call(course[0])
	var b: float = land.call(course[-1])
	line.level_over(func(i: int) -> float:
		var walked: float = line.walked[i]
		var up: float = RISE * smoothstep(0.0, RISE_LONG, minf(walked, long - walked))
		var straight: float = lerpf(a, b, walked / long) + up
		var ground: float = maxf(maxf(land.call(_side(i, -1.0)), land.call(_side(i, 1.0))), land.call(line.points[i]))
		return maxf(straight, ground + 0.03 + up * 0.5), 0.6)


func _side(i: int, hand: float) -> Vector2:
	return line.points[i] + line.sides[i] * wide * 0.5 * hand


func draw(piece: KitPiece) -> void:
	const THICK: float = 0.12
	var half: float = wide * 0.5
	var last: int = line.size() - 1
	for i: int in last:
		var a: Vector3 = line.at(i, -half)
		var b: Vector3 = line.at(i, half)
		var c: Vector3 = line.at(i + 1, half)
		var d: Vector3 = line.at(i + 1, -half)
		var tone: Color = piece.shade(BuildingParts.OLD_LOG, 0.2)
		# Two boards to a section nearby, one sheet from afar.
		var gap: Vector3 = (d - a).normalized() * 0.018
		for k: int in 2:
			var plank: Color = piece.shade(BuildingParts.OLD_LOG, 0.25)
			var from: float = k * 0.5
			var to: float = from + 0.5
			piece.face(piece.near, a.lerp(d, from) + gap, b.lerp(c, from) + gap, b.lerp(c, to), a.lerp(d, to), Vector3.UP, plank)
		piece.face(piece.near, a - Vector3.UP * 0.03, b - Vector3.UP * 0.03, c - Vector3.UP * 0.03, d - Vector3.UP * 0.03, Vector3.UP, BuildingParts.DARK)
		piece.face(piece.far, a, b, c, d, Vector3.UP, tone)
		for edge: Array in [[a, d, -1.0], [b, c, 1.0]]:
			var out: Vector3 = (b - a) * float(edge[2])
			piece.face(piece.always, edge[0], edge[1], (edge[1] as Vector3) - Vector3.UP * 0.34, (edge[0] as Vector3) - Vector3.UP * 0.34, out, tone * Color(0.8, 0.8, 0.8, 1.0))
		piece.face(piece.always, a - Vector3.UP * THICK, d - Vector3.UP * THICK, c - Vector3.UP * THICK, b - Vector3.UP * THICK, Vector3.DOWN, tone * Color(0.6, 0.6, 0.6, 1.0))
		var hull := PackedVector3Array()
		for corner: Vector3 in [a, b, c, d]:
			hull.append_array([corner, corner - Vector3.UP * 0.4])
		piece.solid_hull(hull)
	for hand: float in [-1.0, 1.0]:
		_rail(piece, hand)


func _rail(piece: KitPiece, hand: float) -> void:
	var first: int = -1
	var last: int = -1
	for i: int in line.size():
		if line.heights[i] - float(land.call(_side(i, hand * 1.15))) > DEEP_ENOUGH:
			first = i if first < 0 else first
			last = i
	if first < 0 or last - first < 2:
		return
	var away: float = hand * (wide * 0.5 - 0.07)
	var bays: int = maxi(roundi((line.walked[last] - line.walked[first]) / BAY), 1)
	var before: int = -1
	for bay: int in bays + 1:
		var i: int = first + roundi(float(last - first) * bay / bays)
		var foot: Vector3 = line.at(i, away)
		piece.always.stick(foot - Vector3.UP * 0.35 - piece.origin, foot + Vector3.UP * (RAIL + 0.05) - piece.origin, 0.075, 0.06, 5, piece.shade(BuildingParts.OLD_LOG))
		var bed: float = land.call(Vector2(foot.x, foot.z))
		if bed < foot.y - 0.9:
			piece.always.stick(Vector3(foot.x, bed - 0.5, foot.z) - piece.origin, foot - Vector3.UP * 0.3 - piece.origin, 0.17, 0.15, 7, piece.shade(BuildingParts.OLD_LOG * Color(0.75, 0.75, 0.75, 1.0)))
		if before >= 0 and before != i:
			var from: Vector3 = line.at(before, away)
			var turn: Basis = Basis.looking_at(foot - from)
			var middle: Vector3 = (from + foot) * 0.5
			var long: float = from.distance_to(foot)
			for high: float in [RAIL, RAIL * 0.52]:
				piece.block(piece.always, middle + Vector3.UP * high, Vector3(0.10, 0.10, long + 0.1), piece.shade(BuildingParts.OLD_LOG), turn)
			piece.solid_box(middle + Vector3.UP * RAIL * 0.5, Vector3(0.12, RAIL + 0.1, long + 0.1), turn)
		before = i
