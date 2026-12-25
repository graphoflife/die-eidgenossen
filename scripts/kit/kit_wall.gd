class_name KitWall
extends RefCounted
## Wall of stone between water and land, or between two levels, with paving behind
## it. A profile led along a KitLine: all pieces share their corners. The land lies
## to the right of the line.

var line: KitLine
var thick: float = 0.75
## Courses of stone, metres.
var course: float = 0.29
var cap: float = 0.16
var cap_over: float = 0.09
## Paving behind; 0 = none.
var paving: float = 2.4
## Foot of the wall and land behind the paving at each cross-section, in metres of height.
var foot := PackedFloat32Array()
var behind := PackedFloat32Array()
## The wall is so much lower here, and without paving: something else comes ashore. One value per piece.
var lowered := PackedFloat32Array()
## Pieces that are not built.
var left_out := PackedByteArray()
var color := TownParts.STONE
var wet_color := Color(0.17, 0.19, 0.12, 1.0)
## Height up to which the stones are green from the water.
var wet_to: float = 0.5
var pillar_gap: float = 13.0

var _front: PackedVector2Array
var _back: PackedVector2Array
var _lip: PackedVector2Array
var _edge: PackedVector2Array


func prepare() -> void:
	_front = line.parallel(0.0)
	_lip = line.parallel(-cap_over)
	_back = line.parallel(thick)
	_edge = line.parallel(thick + paving)


func is_built(i: int) -> bool:
	return i >= 0 and i < line.size() - 1 and left_out[i] == 0


## Pieces `from` to `to` (not included).
func draw(piece: KitPiece, from: int, to: int) -> void:
	for i: int in range(from, to):
		if is_built(i):
			_draw_piece(piece, i)


func _draw_piece(piece: KitPiece, i: int) -> void:
	var k: int = i + 1
	var way: Vector2 = line.points[k] - line.points[i]
	var land := Vector3(-way.y, 0, way.x).normalized()
	var down: float = lowered[i]
	var top_i: float = line.heights[i] - down
	var top_k: float = line.heights[k] - down
	var under_i: float = top_i - cap
	var under_k: float = top_k - cap
	var foot_i: float = foot[i]
	var foot_k: float = foot[k]
	# Face: a plain sheet that is wet below, and stones in front of it nearby.
	var tone: Color = piece.shade(color, 0.08)
	var wet_i: float = clampf(wet_to, foot_i, under_i)
	var wet_k: float = clampf(wet_to, foot_k, under_k)
	piece.face(piece.far, _v(_front[i], wet_i), _v(_front[i], under_i), _v(_front[k], under_k), _v(_front[k], wet_k), -land, tone)
	piece.face(piece.far, _v(_front[i], foot_i), _v(_front[i], wet_i), _v(_front[k], wet_k), _v(_front[k], foot_k), -land, tone.lerp(wet_color, 0.6))
	piece.face(piece.near, _v(_front[i], foot_i), _v(_front[i], under_i), _v(_front[k], under_k), _v(_front[k], foot_k), -land, Color(0.15, 0.14, 0.115, 1.0))
	# The stones run from the left hand to the right as seen from the water.
	var frame := Transform3D(Basis(Vector3(way.x, 0, way.y).normalized(), Vector3.UP, -land), _v(_front[i], 0.0))
	var long: float = way.length()
	if frame.basis.determinant() < 0.0:
		frame = Transform3D(Basis(-frame.basis.x, Vector3.UP, -land), _v(_front[k], 0.0))
		_stones(piece, frame, long, Vector2(foot_k, foot_i), Vector2(under_k, under_i))
	else:
		_stones(piece, frame, long, Vector2(foot_i, foot_k), Vector2(under_i, under_k))
	# Slabs on top. They reach a little over the water.
	var slab: Color = piece.shade(color * 1.25, 0.09)
	piece.face(piece.always, _v(_lip[i], top_i), _v(_back[i], top_i), _v(_back[k], top_k), _v(_lip[k], top_k), Vector3.UP, slab)
	piece.face(piece.always, _v(_lip[i], under_i), _v(_lip[i], top_i), _v(_lip[k], top_k), _v(_lip[k], under_k), -land, slab * Color(0.9, 0.9, 0.9, 1.0))
	piece.face(piece.always, _v(_lip[i], under_i), _v(_front[i], under_i), _v(_front[k], under_k), _v(_lip[k], under_k), Vector3.DOWN, slab * Color(0.6, 0.6, 0.6, 1.0))
	piece.solid_hull([_v(_front[i], foot_i), _v(_front[i], top_i), _v(_back[i], foot_i), _v(_back[i], top_i), _v(_front[k], foot_k), _v(_front[k], top_k), _v(_back[k], foot_k), _v(_back[k], top_k)])
	if paving <= 0.0:
		piece.face(piece.always, _v(_back[i], foot_i), _v(_back[i], top_i), _v(_back[k], top_k), _v(_back[k], foot_k), land, tone)
	else:
		piece.face(piece.always, _v(_back[i], top_i - 0.2), _v(_back[i], top_i), _v(_back[k], top_k), _v(_back[k], top_k - 0.2), land, tone)
		_pave(piece, i, k, land, down)
	for end: int in [i, k]:
		var other: int = i - 1 if end == i else k
		if not is_built(other):
			_end(piece, end, foot[end], line.heights[end] - down, tone, way.normalized() * (-1.0 if end == i else 1.0))
		elif lowered[other] > down + 0.001:
			_end(piece, end, line.heights[end] - lowered[other] - cap, line.heights[end] - down, tone, way.normalized() * (-1.0 if end == i else 1.0))
	if pillar_gap > 0.0 and down <= 0.0 and floorf(line.walked[i] / pillar_gap) != floorf(line.walked[k] / pillar_gap):
		_pillar(piece, i, land, way.normalized())


func _stones(piece: KitPiece, frame: Transform3D, long: float, low: Vector2, high: Vector2) -> void:
	# Below the water nobody counts stones.
	var bottom := Vector2(maxf(low.x, wet_to - 1.0), maxf(low.y, wet_to - 1.0))
	var split := Vector2(minf(wet_to, high.x), minf(wet_to, high.y))
	StoneWork.courses(piece.near, frame.translated(-piece.origin), long, split, high, piece.rng, color, course, 0.035, 0.24)
	StoneWork.courses(piece.near, frame.translated(-piece.origin), long, bottom, split, piece.rng, color.lerp(wet_color, 0.6), course, 0.035, 0.24)


## Joins the wall with the land behind, wherever that lies.
func _pave(piece: KitPiece, i: int, k: int, land: Vector3, down: float) -> void:
	const PARTS: int = 2
	for part: int in PARTS:
		var a: float = float(part) / PARTS
		var b: float = float(part + 1) / PARTS
		var corners: PackedVector3Array = [_floor(i, a, down), _floor(i, b, down), _floor(k, b, down), _floor(k, a, down)]
		piece.face(piece.always, corners[0], corners[1], corners[2], corners[3], Vector3.UP, piece.shade(color * 0.98, 0.09))
		var hull: PackedVector3Array = corners.duplicate()
		for corner: Vector3 in corners:
			hull.append(corner - Vector3.UP * 0.4)
		piece.solid_hull(hull)
	piece.face(piece.always, _floor(i, 1.0, down), _floor(k, 1.0, down), _floor(k, 1.0, down) - Vector3.UP * 0.5, _floor(i, 1.0, down) - Vector3.UP * 0.5, land, color * Color(0.8, 0.8, 0.8, 1.0))


func _floor(i: int, share: float, down: float) -> Vector3:
	return _v(_back[i].lerp(_edge[i], share), lerpf(line.heights[i] - down, behind[i], share))


## Closes the wall where it ends or steps down on purpose.
func _end(piece: KitPiece, i: int, low: float, high: float, tone: Color, out: Vector2) -> void:
	var way := Vector3(out.x, 0, out.y)
	var down: float = line.heights[i] - high
	piece.face(piece.always, _v(_lip[i], high - cap), _v(_lip[i], high), _v(_back[i], high), _v(_back[i], high - cap), way, tone)
	piece.face(piece.always, _v(_front[i], low), _v(_front[i], high - cap), _v(_back[i], high - cap), _v(_back[i], low), way, tone)
	if paving > 0.0:
		piece.face(piece.always, _floor(i, 0.0, down), _floor(i, 1.0, down), _floor(i, 1.0, down) - Vector3.UP * 1.2, _floor(i, 0.0, down) - Vector3.UP * 1.2, way, tone)


## Pier of large stones that leans against the wall.
func _pillar(piece: KitPiece, i: int, land: Vector3, way: Vector2) -> void:
	var along := Vector3(way.x, 0, way.y)
	var middle: Vector3 = _v((_front[i] + _front[i + 1]) * 0.5, 0.0)
	var high: float = minf(line.heights[i], line.heights[i + 1]) - cap - 0.06
	var low: float = minf(foot[i], foot[i + 1])
	var tone: Color = piece.shade(color * 0.92)
	const WIDE: float = 0.48
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = along * side * WIDE
		piece.face(piece.always, middle + edge + Vector3.UP * low, middle + edge - land * 0.42 + Vector3.UP * low, middle + edge - land * 0.14 + Vector3.UP * high, middle + edge + Vector3.UP * high, along * side, tone)
	var toe: Vector3 = middle - land * 0.42 + Vector3.UP * low
	var brow: Vector3 = middle - land * 0.14 + Vector3.UP * high
	piece.face(piece.always, toe - along * WIDE, brow - along * WIDE, brow + along * WIDE, toe + along * WIDE, -land, tone)
	piece.face(piece.always, brow - along * WIDE, brow + along * WIDE, middle + along * WIDE + Vector3.UP * high, middle - along * WIDE + Vector3.UP * high, Vector3.UP, tone * 1.1)


## Stairs along the face down into the water, for boats, buckets and swimmers.
## `i` = the piece where they begin, from the top; they need about four metres.
func stairs(piece: KitPiece, i: int, bottom: float) -> void:
	const DEEP: float = 1.25
	const TREAD: float = 0.30
	var way: Vector2 = line.way_at(i)
	var along := Vector3(way.x, 0, way.y)
	var out := Vector3(way.y, 0, -way.x)
	var start: Vector3 = _v(_front[i], line.heights[i])
	var count: int = ceili((start.y - bottom) / 0.19)
	var rise: float = (start.y - bottom) / count
	for k: int in count:
		var high: float = start.y - rise * k
		var at: Vector3 = start + along * (k + 0.5) * TREAD + out * DEEP * 0.5
		var low: float = bottom - 0.5
		piece.block(piece.always, Vector3(at.x, (high + low) * 0.5, at.z), Vector3(TREAD + (0.9 if k == 0 else 0.0), high - low, DEEP), piece.shade(color * (1.1 if high > wet_to else 0.75), 0.1), Basis(along, Vector3.UP, along.cross(Vector3.UP)))
	var long: float = count * TREAD
	var hull := PackedVector3Array()
	for away: float in [-0.1, DEEP]:
		hull.append_array([start + out * away - along * 0.45, start + out * away + along * TREAD, start + out * away + along * long - Vector3.UP * (start.y - bottom - rise),
			start + out * away - along * 0.45 - Vector3.UP * (start.y - bottom + 0.5), start + out * away + along * long - Vector3.UP * (start.y - bottom + 0.5)])
	piece.solid_hull(hull)


func _v(at: Vector2, high: float) -> Vector3:
	return Vector3(at.x, high, at.y)
