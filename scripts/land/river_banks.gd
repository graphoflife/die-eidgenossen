class_name RiverBanks
extends RefCounted
## How far a spot of the country is from the nearest river: for the trees along it, which must be the same
## from the air and from any place. ShoreMap knows more, but only around one place. Any core may ask.

const CELL: float = 48.0
## Metres beside the bank that still know of the river.
const REACH: float = 24.0
const FAR: float = 100000.0

static var _now: RiverBanks
static var _lock := Mutex.new()

var _of: Array[Rivers]
## Cell -> pieces: from east, north, to east, north, half width at both ends.
var _pieces: Dictionary[Vector2i, Array] = {}


## The rivers of this land; sorted once, about as long as there are the same ones.
static func on(land: SwissLand) -> RiverBanks:
	_lock.lock()
	if _now == null or not is_same(_now._of, land.rivers):
		_now = RiverBanks.new(land.rivers)
	var found: RiverBanks = _now
	_lock.unlock()
	return found


func _init(rivers: Array[Rivers]) -> void:
	_of = rivers
	for river: Rivers in rivers:
		for i: int in river.points.size() - 1:
			var from: Vector2 = river.points[i]
			var to: Vector2 = river.points[i + 1]
			if from.distance_squared_to(to) < 0.01:
				continue
			var piece := PackedFloat64Array([from.x, from.y, to.x, to.y, river.widths[i] * 0.5, river.widths[i + 1] * 0.5])
			var around: Rect2 = Rect2(from, Vector2.ZERO).expand(to).grow(maxf(piece[4], piece[5]) + REACH)
			var first := Vector2i((around.position / CELL).floor())
			var last := Vector2i((around.end / CELL).floor())
			for row: int in range(first.y, last.y + 1):
				for column: int in range(first.x, last.x + 1):
					var cell := Vector2i(column, row)
					if not _pieces.has(cell):
						_pieces[cell] = []
					_pieces[cell].append(piece)


## x = metres to the bank of the nearest river, negative on the water, y = half its width there.
func at(here: Vector2) -> Vector2:
	var best := Vector2(FAR, 0.0)
	for piece: PackedFloat64Array in _pieces.get(Vector2i((here / CELL).floor()), []):
		var from := Vector2(piece[0], piece[1])
		var along: Vector2 = Vector2(piece[2], piece[3]) - from
		var t: float = clampf((here - from).dot(along) / along.length_squared(), 0.0, 1.0)
		var half: float = lerpf(piece[4], piece[5], t)
		var away: float = here.distance_to(from + along * t) - half
		if away < best.x:
			best = Vector2(away, half)
	return best
