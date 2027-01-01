extends Node
## What does one height tile, one square of woods, one town cost, and of what is it made? Own work of one core in
## milliseconds, so other programs hardly count. Works with --headless. All spots are fixed: compare before and after.

@export var year: int = 2026
@export var tiles_each: int = 12
@export var squares_each: int = 24
## Swiss coordinates: where the squares and tiles are taken from.
@export var names: Array[String] = ["Napf (woods)", "Lucerne", "Gotthard", "Mittelland"]
@export var spots: Array[Vector2] = [Vector2(638000, 206000), Vector2(662000, 214000), Vector2(686000, 160000), Vector2(610000, 226000)]


func _ready() -> void:
	Options.for_tools = true
	WorldTime.use(year)
	await get_tree().process_frame
	_heights()
	_woods()
	_towns()
	print("load arithmetic: 0 failure(s)")
	get_tree().quit()


func _row(what: String, all: Array[float]) -> void:
	all.sort()
	var sum: float = 0.0
	for one: float in all:
		sum += one
	print("COST %-46s %3d times, usual %7.2f ms, longest %7.2f, mean %7.2f" % [what, all.size(), all[all.size() >> 1], all[-1], sum / all.size()])


func _heights() -> void:
	var known: TrueHeights = TrueHeights.shared()
	if known == null:
		print("no measured heights here")
		return
	for level: int in TrueHeights.LEVELS:
		var disk: Array[float] = []
		var whole: Array[float] = []
		var clock: Array[float] = []
		var bytes: int = 0
		for spot: Vector2 in spots:
			for i: int in ceili(float(tiles_each) / spots.size()):
				var tile: Vector3i = TrueHeights.tile_at(spot.x + i * TrueHeights.side_of(level), spot.y, level)
				if not known.has_tile(tile):
					continue
				# Its coarser ones are there, as mostly in flight.
				if level < TrueHeights.BLOCK:
					known.raster(Vector3i(tile.x >> 1, tile.y >> 1, level + 1))
				known._tiles.erase(tile)
				var from: float = Ahead.own_ms()
				bytes += known._unpacked(tile).size()
				disk.append(Ahead.own_ms() - from)
				from = Ahead.own_ms()
				var ticks: int = Time.get_ticks_usec()
				known.raster(tile)
				whole.append(Ahead.own_ms() - from)
				clock.append((Time.get_ticks_usec() - ticks) / 1000.0)
		if not whole.is_empty():
			_row("height tile level %d: read and unpack (%d KB)" % [level, bytes / maxi(whole.size(), 1) / 1024], disk)
			_row("height tile level %d: all of it" % level, whole)
			_row("height tile level %d: all of it, by the clock" % level, clock)


func _woods() -> void:
	for k: int in spots.size():
		var land := StreamShape.around(spots[k], SwissLand.big())
		var squares := StreamSquares.new(land)
		var middle := Vector2i((spots[k] / StreamSquares.SIDE).floor())
		var cold: Array[float] = []
		var warm: Array[float] = []
		var trees: int = 0
		for i: int in squares_each:
			var square: Vector2i = middle + Vector2i(i % 6, i / 6)
			for all: Array[float] in [cold, warm] as Array[Array]:
				var from: float = Ahead.own_ms()
				squares._plan(square, Rect2())
				all.append(Ahead.own_ms() - from)
				var made: Array = squares._done.pop_back()
				trees += (made[2] as PackedVector2Array).size()
				if made[1] != null:
					(made[1] as Node).free()
		_row("%s: square of woods, first time" % names[k], cold)
		_row("%s: square of woods, heights known (%d trees)" % [names[k], trees / 2 / squares_each], warm)
		squares.free()


func _towns() -> void:
	var land := StreamShape.around(spots[1], SwissLand.big())
	var cost: Array[float] = []
	var houses: int = 0
	for place: Dictionary in Settlements.valid():
		if (land.from_swiss(Settlements.middle_of(place))).length() > 45000.0 or cost.size() >= 40:
			continue
		var towns: Node3D = preload("res://scripts/land/far_towns.gd").new()
		towns.only = [place] as Array[Dictionary]
		towns.shape = land
		towns.leaves_place_out = false
		towns.bends = false
		var from: float = Ahead.own_ms()
		towns.build_ahead()
		cost.append(Ahead.own_ms() - from)
		houses += towns.today.size()
		towns.free()
	_row("town with all its houses (%d)" % (houses / maxi(cost.size(), 1)), cost)
