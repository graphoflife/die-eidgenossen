class_name SquareLand
extends StreamShape
## The land of a StreamShape for one core that asks a few thousand times about one small square: it keeps
## the tile of measured heights in its hand instead of taking it out of the common shelf, through a lock, each
## time. Says exactly the same. Never used by two cores at once.

var _tile := Vector3i(0, 0, -1)
var _points := PackedFloat32Array()
## No modelled place near by: then nothing has to be blended.
var _is_open: bool = false


static func like(other: StreamShape) -> SquareLand:
	var one := SquareLand.new()
	one.zero = other.zero
	one.known = other.known
	one.land = other.land
	one.shores = other.shores
	one.tree_line = other.tree_line
	return one


## part in metres from zero: all questions will lie in there.
func go_to(part: Rect2) -> void:
	_is_open = true
	for square: Vector3 in _modelled:
		var reach: float = square.z + ModelledSquares.RING
		if part.grow(1.0).intersects(Rect2(square.x - reach, square.y - reach, reach * 2.0, reach * 2.0)):
			_is_open = false


## Always the finest heights, from the disk if need be.
func compute_height(x: float, z: float, _waits: bool = true) -> float:
	var east: float = zero.x + x
	var north: float = zero.y - z
	var share: float = 0.0 if known == null else 1.0 if _is_open else ModelledSquares.free_share(_modelled, x, z)
	if share > 0.0:
		var tile: Vector3i = TrueHeights.tile_at(east, north, 0)
		if tile != _tile:
			_tile = tile
			_points = known.raster(tile)
		if not _points.is_empty():
			var found: float = TrueHeights.read(_points, tile, east, north)
			return (found if share >= 1.0 else lerpf(_coarse_at(east, north), found, share)) - SEA_LEVEL_OF_ZERO
	return _coarse_at(east, north) - SEA_LEVEL_OF_ZERO


## The tile goes back on the shelf.
func let_go() -> void:
	_tile = Vector3i(0, 0, -1)
	_points = PackedFloat32Array()
