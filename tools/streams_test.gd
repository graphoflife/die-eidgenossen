extends Node
## Open tools/streams_test.tscn and press F6, works headless. All rivers and streams of the country: known by name,
## in their channels, never uphill, canals only since they were dug, painted from the air, real water on the ground.

## Name, Swiss coordinates near which it must run today.
@export var known: Array[Array] = [["Aare", Vector2(601000, 199800)], ["Rhein", Vector2(611500, 268000)], ["Le Rhône", Vector2(593000, 119500)],
	["Ticino", Vector2(720000, 118000)], ["Sihl", Vector2(682500, 246500)], ["Verzasca", Vector2(708500, 122500)], ["Lonza", Vector2(627000, 138000)]]
## A square with a mountain stream in it.
@export var spot := Vector2(627200, 138300)
## Milliseconds for one picture of 25.6 km, on another core.
@export var paint_most: float = 1500.0

var _failures: int = 0


func _ready() -> void:
	WorldTime.use(2026)
	var started: int = Time.get_ticks_msec()
	StreamNet.pieces_in(Rect2(660000, 200000, 10, 10))
	_check("read quickly", Time.get_ticks_msec() - started < 600, "%d ms, %d names" % [Time.get_ticks_msec() - started, StreamNet.names.size() - 1])
	for one: Array in known:
		var there: Array = StreamNet.pieces_in(Rect2(one[1], Vector2.ZERO).grow(1500.0), 0).map(func(piece: StreamNet.Piece) -> String: return StreamNet.names[piece.name])
		_check(one[0], there.has(one[0]), str(there.slice(0, 8)))
	var everything := Rect2(620000, 220000, 40000, 30000)
	var today: int = StreamNet.pieces_in(everything).size()
	WorldTime.use(1478)
	_check("no canals in 1478", StreamNet.pieces_in(everything).size() < today and StreamNet.pieces_in(everything).size() > today * 0.7, "%d, today %d" % [StreamNet.pieces_in(everything).size(), today])
	WorldTime.use(2026)
	_channels()
	_paint()
	_ground()
	print("streams test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Lower in the middle than on both banks, nearly everywhere in the mountains.
func _channels() -> void:
	var heights: TrueHeights = TrueHeights.shared()
	if heights == null:
		return
	var deep: int = 0
	var all: int = 0
	for piece: StreamNet.Piece in StreamNet.pieces_in(Rect2(spot, Vector2.ZERO).grow(3000.0)):
		for i: int in range(1, piece.points.size() - 1, 2):
			var side: Vector2 = (piece.points[i + 1] - piece.points[i - 1]).orthogonal().normalized() * maxf(16.0, piece.width)
			var at: Vector2 = piece.points[i]
			all += 1
			deep += int(heights.height_at(at.x, at.y) < (heights.height_at(at.x + side.x, at.y + side.y) + heights.height_at(at.x - side.x, at.y - side.y)) * 0.5)
	_check("streams run in their channels", deep > all * 0.85, "%d of %d points" % [deep, all])


func _paint() -> void:
	var tile: Vector2i = CoverMap.tile_at(spot.x, spot.y)
	var started: int = Time.get_ticks_msec()
	var image: Image = StreamNet.picture(tile)
	var took: int = Time.get_ticks_msec() - started
	_check("a picture is painted in time", took < paint_most, "%d ms" % took)
	var corner := Vector2(TrueHeights.CORNER.x + tile.x * 25600.0, TrueHeights.CORNER.y - tile.y * 25600.0)
	var off: float = 0.0
	var seen: int = 0
	var all: int = 0
	for piece: StreamNet.Piece in StreamNet.pieces_in(Rect2(spot, Vector2.ZERO).grow(2000.0)):
		for i: int in piece.points.size() - 1:
			var at: Vector2 = piece.points[i].lerp(piece.points[i + 1], 0.5)
			var cell := Vector2(at.x - corner.x, corner.y - at.y) / 25.0
			var value: Color = image.get_pixelv(Vector2i(cell)) if Rect2(1, 1, 1022, 1022).has_point(cell) else Color(-1, 0, 0)
			# Of the next picture.
			if value.r < 0.0:
				continue
			all += 1
			if value.a > 0.5:
				seen += 1
				# From the middle of the value the picture leads back to the line.
				var way: Vector2 = Vector2.from_angle(value.g * 255.0 / 256.0 * TAU)
				off += absf(value.r * 63.75 - ((cell - cell.floor() - Vector2.ONE * 0.5) * 25.0).dot(way))
	_check("the picture knows them", seen > all * 0.97, "%d of %d" % [seen, all])
	_check("and where they run", off / maxf(seen, 1.0) < 2.5, "%.2f m off on average" % (off / maxf(seen, 1.0)))


func _ground() -> void:
	OpenShape.choose(spot)
	TerrainShape.use(&"open")
	var started: int = Time.get_ticks_msec()
	var shape := TerrainShape.shared() as TrueShape
	var took: int = Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	ShoreMap.new(shape.land, shape.zero, shape.known, PackedVector3Array(), false)
	var without: int = Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	ShoreMap.new(shape.land, shape.zero, shape.known, PackedVector3Array(), true)
	var with: int = Time.get_ticks_msec() - started
	_check("laid out quickly", with - without < 250, "%d ms, %d without them" % [with, without])
	_check("real streams on the ground", not shape.shores.rivers.is_empty(), "%s, place in %d ms" % [str(shape.shores.rivers.map(func(one: Rivers) -> String: return one.name)), took])
	var uphill: int = 0
	var dry: int = 0
	var all: int = 0
	for river: Rivers in shape.shores.rivers:
		for i: int in river.points.size() - 1:
			uphill += int(river.levels[i + 1] > river.levels[i] + 0.001)
			var at: Vector2 = shape.from_swiss(river.points[i])
			if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - 30.0:
				all += 1
				dry += int(shape.water_depth_at(at.x, at.y) <= 0.02)
	_check("never uphill", uphill == 0, str(uphill))
	_check("water in the bed", all > 0 and dry < all * 0.05, "%d dry of %d" % [dry, all])


func _check(what: String, is_right: bool, says: String) -> void:
	_failures += int(not is_right)
	print("%s  %s   %s" % ["ok  " if is_right else "FAIL", what, says])
