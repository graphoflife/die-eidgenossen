class_name WetBlocks
extends RefCounted
## Where on the big map there can be standing water at all, in blocks around a place. Most of the country is dry:
## whoever looks for water in tens of thousands of cells asks here first and skips the rest. Never says no where
## SwissLand.is_water() says yes.

## Side of a block, metres.
const SIDE: float = 200.0
## Water in the picture reaches at most so far beyond the box of its lake, metres: a little more than one of its values.
const BESIDE_BOX: float = 50.0

var _corner: Vector2
var _across: int
var _wet := PackedByteArray()


## middle: Swiss coordinates. margin: whoever asks for a point looks for water so far around it, metres.
func _init(land: SwissLand, middle: Vector2, reach: float, margin: float) -> void:
	_across = ceili(reach * 2.0 / SIDE) + 1
	_corner = middle + Vector2(-reach, reach)
	_wet.resize(_across * _across)
	var all := Rect2(middle, Vector2.ZERO).grow(reach + margin)
	for lake: Dictionary in StandingWater.lakes():
		var box := Rect2(lake.box[0], lake.box[1], lake.box[2] - lake.box[0], lake.box[3] - lake.box[1]).grow(BESIDE_BOX)
		if all.intersects(box):
			_mark(box.grow(margin))
	for box: Rect2 in land.lake_rows(all, SIDE):
		_mark(box.grow(margin))


## Can there be water within the margin of this point?
func has(at: Vector2) -> bool:
	return _wet[clampi(int((_corner.y - at.y) / SIDE), 0, _across - 1) * _across + clampi(int((at.x - _corner.x) / SIDE), 0, _across - 1)] == 1


func _mark(box: Rect2) -> void:
	# North counts upwards, rows downwards.
	var from := Vector2i(floori((box.position.x - _corner.x) / SIDE), floori((_corner.y - box.end.y) / SIDE)).clampi(0, _across - 1)
	var to := Vector2i(floori((box.end.x - _corner.x) / SIDE), floori((_corner.y - box.position.y) / SIDE)).clampi(0, _across - 1)
	for row: int in range(from.y, to.y + 1):
		for column: int in range(from.x, to.x + 1):
			_wet[row * _across + column] = 1
