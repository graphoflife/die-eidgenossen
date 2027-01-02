extends Node
## Open tools/ski_houses_test.tscn and press F6. Do houses of today stand on one of the three great descents? Lists all
## within `looks` metres of the groomed snow, with their place on the course. Works with --headless, without the land.

@export var courses: Array[String] = ["lauberhorn", "corviglia", "piste_nationale"]
@export var looks: float = 20.0
## Nearer to the groomed snow than this no wall may stand, metres: there are the nets.
const LEAST: float = 6.0
## It counts from so far before the line of the start, behind the hut, to so far behind the end, behind the last net.
const BACK: float = 9.0
const BEYOND: float = 6.0

var _failures: int = 0
var _zero: Vector2


func _ready() -> void:
	WorldTime.use(2026)
	for id: String in courses:
		_look(id)
	print("ski houses test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _look(id: String) -> void:
	var zero: Vector2 = Regions.find(StringName(id + "_2026")).middle
	_zero = zero
	var course := SkiCourse.new(id, zero)
	var found: Dictionary[String, bool] = {}
	var on_it: int = 0
	for i: int in course.line.size():
		var here: Vector2 = Vector2(zero.x + course.line[i].x, zero.y - course.line[i].y)
		var key: Vector3i = RealHouses.tile_at(here.x, here.y, 0)
		for down: int in [-1, 0, 1]:
			for across: int in [-1, 0, 1]:
				var square: Vector3i = key + Vector3i(across, down, 0)
				var corner: Vector2 = RealHouses.corner_of(square)
				if (here - Vector2(corner.x, corner.y - 2000.0)).clamp(Vector2.ZERO, Vector2.ONE * 2000.0).distance_to(here - Vector2(corner.x, corner.y - 2000.0)) > 70.0:
					continue
				var tile: RealHouses.Tile = RealHouses.tile(square)
				if tile == null:
					continue
				for k: int in tile.around(Vector2(here.x - corner.x, corner.y - here.y), 70.0):
					var name_of: String = "%s %d" % [square, k]
					if found.has(name_of):
						continue
					found[name_of] = true
					on_it += _judge(course, tile, k, Vector2(corner.x - zero.x, zero.y - corner.y))
	_failures += int(on_it > 0)
	print("%s  %s: %d houses on the snow or nearer than its nets" % ["ok  " if on_it == 0 else "FAIL", id, on_it])


## 1 = it stands in the way.
func _judge(course: SkiCourse, tile: RealHouses.Tile, k: int, corner: Vector2) -> int:
	var middle := Vector2(tile.middles[k].x, tile.middles[k].z) + corner
	var size: Vector3 = tile.sizes[k]
	var least: float = INF
	var at := Vector2.ZERO
	for x: int in range(-4, 5):
		for z: int in range(-4, 5):
			var spot: Vector2 = middle + Vector2(x * size.x / 8.0, z * size.z / 8.0).rotated(-tile.turns[k])
			var where: Vector2 = course.nearest(spot.x, spot.y)
			if where == Vector2.INF or where.x < course.marks[&"start"] - BACK or where.x > course.long + BEYOND:
				continue
			var away: float = absf(where.y) - course.half_at(where.x)
			if away < least:
				least = away
				at = where
	if least > looks:
		return 0
	print("      %s at %.0f m, %.0f m %s of the middle, %.1f m beside the snow: kind %s, %.0f x %.0f m, %.0f high, ground %.0f, LV03 %.0f %.0f" % [course.id, at.x, absf(at.y), "right" if at.y > 0.0 else "left", least,
			RealHouses.Kind.find_key(tile.kinds[k]), size.x, size.z, size.y, tile.middles[k].y, _zero.x + middle.x, _zero.y - middle.y])
	return int(least < LEAST)
