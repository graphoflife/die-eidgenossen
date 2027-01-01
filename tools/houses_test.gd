extends Node
## Open tools/houses_test.tscn and press F6. The real houses: are known buildings where they are, does nothing stand twice,
## is nothing missing between near and far, how long does a square take? Works with --headless.

## Name, a point inside the building (Swiss coordinates), kinds that are right.
@export var known: Array[Array] = [
	["Bundeshaus", Vector2(600420, 199495), [RealHouses.Kind.HOUSE]],
	["Hofkirche Lucerne", Vector2(666510, 211987), [RealHouses.Kind.CHURCH, RealHouses.Kind.SPIRE]],
	["Grossmuenster Zurich", Vector2(683510, 247140), [RealHouses.Kind.CHURCH, RealHouses.Kind.SPIRE]]]
## Open water and a summit: no house within 32 m.
@export var empty: Array[Vector2] = [Vector2(674000, 208000), Vector2(643900, 158200)]

var _failures: int = 0


func _ready() -> void:
	Options.for_tools = true
	WorldTime.use(1478)
	_check(not RealHouses.stand(), "in 1478 none of them stand")
	WorldTime.use(2026)
	_check(RealHouses.stand(), "today they stand")
	for one: Array in known:
		var at: Vector2 = one[1]
		var near: Array[String] = []
		var right: bool = false
		var key: Vector3i = RealHouses.tile_at(at.x, at.y, 0)
		var tile: RealHouses.Tile = RealHouses.tile(key)
		var corner: Vector2 = RealHouses.corner_of(key)
		for i: int in tile.count:
			var away: float = (corner + Vector2(tile.middles[i].x, -tile.middles[i].z)).distance_to(at)
			if away < 45.0:
				right = right or tile.kinds[i] in one[2] and tile.sizes[i].x * tile.sizes[i].z > 40.0
				near.append("%d: %.0f m, %s" % [tile.kinds[i], away, tile.sizes[i]])
		_check(right, "%s, around: %s" % [one[0], near.slice(0, 4)])
	for at: Vector2 in empty:
		_check(RealHouses.distance_at(at.x, at.y) == RealHouses.FAR, "none at %s" % at)
	var land: SwissLand = SwissLand.big()
	for at: Vector2 in [Vector2(683000, 247500), Vector2(645700, 163850)]:
		var shape: StreamShape = StreamShape.around(at, land, null)
		var began: int = Time.get_ticks_msec()
		var tiles := HouseTiles.new(shape)
		tiles.led = true
		tiles.fill(Vector2.ZERO)
		var took: int = Time.get_ticks_msec() - began
		add_child(tiles)
		var near: Array[Transform3D] = tiles.near(Vector2.ZERO, 400.0)
		var worst: float = 0.0
		var inside: int = 0
		# Two parts of one house may share their middle, but never their size too.
		var places: Dictionary[Vector4i, bool] = {}
		for house: Transform3D in near:
			worst = maxf(worst, absf(house.origin.y - shape.compute_height(house.origin.x, house.origin.z, true)))
			inside += int(shape.building_distance(house.origin.x, house.origin.z) == 0.0)
			var size: Vector3 = house.basis.get_scale()
			places[Vector4i(roundi(house.origin.x * 10.0), roundi(house.origin.z * 10.0), roundi(size.x * 5.0), roundi(size.z * 5.0))] = true
		_check(near.size() > 20 and worst < 14.0, "%s: %d houses within 400 m, at most %.1f m from the ground" % [at, near.size(), worst])
		_check(inside == near.size() and places.size() == near.size(), "each is known as a wall, none twice: %d" % places.size())
		_check(_covered(tiles), "near and far squares cover the land once")
		print("      %d houses and blocks drawn, built in %d ms on one core" % [tiles.houses(), took])
		tiles.free()
	print("houses test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


## Every square of the finest kind is drawn exactly once: by itself or by one of the coarser ones above it.
func _covered(tiles: HouseTiles) -> bool:
	for square: Vector3i in tiles._squares:
		if square.z > 0:
			continue
		@warning_ignore("integer_division")
		var above: Array[Vector3i] = [square, Vector3i(floori(square.x / 2.0), floori(square.y / 2.0), 1), Vector3i(floori(square.x / 8.0), floori(square.y / 8.0), 2)]
		var times: int = 0
		for one: Vector3i in above:
			times += int(tiles._squares.get(one) != null and tiles._squares[one].visible)
		if times != 1:
			return false
	return true


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	_failures += int(not ok)
