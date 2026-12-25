class_name HamletPlan
extends RefCounted
## Where everything in a hamlet stands. Only data and distances; terrain,
## forest, grass and buildings all read it. x = east, y of Vector2 = south.
## Each place with a hamlet fills in its own (WaldemmePlan, SattelPlan) and
## keeps it in TerrainShape.hamlet.

const CART := GradedWay.Kind.CART
const FOOT := GradedWay.Kind.FOOT
## Land around a level plot falls back to its own height within so many metres.
const PLOT_RIM: float = 9.0
## Up to here walls are measured exactly, from lists of what stands near each
## cell; further away one value per cell is enough. Asked a million times.
const NEAR: float = 40.0
const CELL: float = 32.0
const FAR: float = 1000.0

var center := Vector2.ZERO
## Nothing of the hamlet lies further from the centre.
var reach: float = 0.0
## facing: direction of the front in degrees, 0 = south, 90 = east.
## like: a farm built as another one, see hamlet.gd.
var sites: Dictionary = {}
var trough := Vector2.INF
## Troughs without the sound of a spout.
var more_troughs: Array[Vector2] = []
## Kitchen gardens beside the houses.
var gardens: Array[Dictionary] = []
## Trodden places without a building, like the landing place of a boat: {at, size, facing}.
var bare_places: Array[Dictionary] = []
## Kind and course of each lane. They follow the slope with bends instead of
## climbing straight up. Later ones join the earlier ones at their height.
var lanes: Array[Array] = []
var fences: Array[PackedVector2Array] = []
## Gates that stand open: post with the hinge, other post.
var gates: Array[Vector4] = []
## Bars to tie horses to: from x, z to x, z.
var tying_rails: Array[Vector4] = []
## Pastures, hay meadows and fields, or null.
var mosaic: FieldMosaic
## Fruit trees: middle, direction in degrees, trees along and across.
var orchards: Array[Array] = []
## Single trees: kind, place, size, as TerrainShape.planted_trees().
var trees: Array[Array] = []
## Things in the yards: x, z, direction in degrees.
var carts: Array[Vector3] = []
var hay: Array[Vector2] = []
## Washing lines: from x, z to x, z.
var washing: Array[Vector4] = []
## Where one hears cattle in summer, and somebody at work.
var meadows: Array[Vector2] = []
var yards: Array[Vector2] = []
## Where two or three people stand and talk.
var meeting_points: Array[Vector2] = []

## Somebody keeps hens, a cat, a dog and cattle here.
var farmed: bool = true
## Seasons in which people and cattle are here; empty = all year.
var lived_in: Array[StringName] = []

## Middle, half the size and direction of everything built.
var _middles := PackedVector2Array()
var _halves := PackedVector2Array()
var _turns := PackedFloat32Array()
## One level plot per building: middle, inner radius, height.
var _plots := PackedVector2Array()
var _plot_sizes := PackedFloat32Array()
var _plot_heights := PackedFloat32Array()
## For each cell: numbers of the buildings near it, and metres from its middle
## to the nearest one.
var _near: Dictionary[Vector2i, PackedInt32Array] = {}
var _away: Dictionary[Vector2i, float] = {}


## The hamlet of the current place, or null.
static func current() -> HamletPlan:
	return TerrainShape.shared().hamlet


func is_lived_in() -> bool:
	return lived_in.is_empty() or Season.current in lived_in


## Rows of fruit trees that were never quite straight. Call before add_up().
func add_orchards(gap: float = 6.4) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1514
	for orchard: Array in orchards:
		for i: int in int(orchard[2]):
			for k: int in int(orchard[3]):
				if rng.randf() < 0.1:
					continue
				var off := Vector2(i - (orchard[2] - 1) * 0.5, k - (orchard[3] - 1) * 0.5) * gap + Vector2(rng.randfn(0.0, 0.55), rng.randfn(0.0, 0.55))
				trees.append([(["apple", "apple", "cherry", "pear"] as Array[String])[rng.randi() % 4], (orchard[0] as Vector2) + off.rotated(-deg_to_rad(orchard[1])), rng.randf_range(0.75, 1.1)])


## Call when sites and gardens are filled in.
func add_up() -> void:
	for thing: Dictionary in sites.values() + gardens + bare_places:
		_middles.append(thing.at)
		_halves.append((thing.size as Vector2) * 0.5)
		_turns.append(deg_to_rad(thing.facing))
	var last := Vector2i(((center + Vector2.ONE * reach) / CELL).floor())
	var first := Vector2i(((center - Vector2.ONE * reach) / CELL).floor())
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			var key := Vector2i(column, row)
			var middle: Vector2 = (Vector2(key) + Vector2.ONE * 0.5) * CELL
			var near := PackedInt32Array()
			var away: float = FAR
			for i: int in _middles.size():
				var off: float = _off_wall(i, middle)
				away = minf(away, off)
				if off < NEAR + CELL * 0.71:
					near.append(i)
			_near[key] = near
			_away[key] = away


## Every house gets a level plot at the height the land has there.
func level_plots(natural: Callable) -> void:
	_plots.clear()
	_plot_sizes.clear()
	_plot_heights.clear()
	for site: Dictionary in sites.values():
		var at: Vector2 = site.at
		_plots.append(at)
		_plot_sizes.append((site.size as Vector2).length() * 0.5 + 1.2)
		_plot_heights.append(natural.call(at.x, at.y))


## The land with its plots.
func levelled(here: Vector2, height: float) -> float:
	if here.distance_squared_to(center) > reach * reach:
		return height
	for i: int in _near[Vector2i((here / CELL).floor())]:
		if i >= _plots.size():
			break
		var off: float = here.distance_to(_plots[i])
		var flat: float = _plot_sizes[i]
		if off < flat + PLOT_RIM:
			height = lerpf(_plot_heights[i], height, smoothstep(flat, flat + PLOT_RIM, off))
	return height


func area() -> Rect2:
	return Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)


## Metres to the nearest wall, 0 inside a building or a garden.
func building_distance(x: float, z: float) -> float:
	var here := Vector2(x, z)
	if here.distance_squared_to(center) > reach * reach:
		return FAR
	var key := Vector2i((here / CELL).floor())
	var nearest: float = FAR
	for i: int in _near[key]:
		nearest = minf(nearest, _off_wall(i, here))
	return nearest if nearest < NEAR else maxf(_away[key], NEAR)


func _off_wall(i: int, here: Vector2) -> float:
	return ((here - _middles[i]).rotated(_turns[i]).abs() - _halves[i]).max(Vector2.ZERO).length()


func lane_distance(x: float, z: float) -> float:
	var nearest: float = 1000.0
	var here := Vector2(x, z)
	if here.distance_squared_to(center) > reach * reach:
		return nearest
	for lane: Array in lanes:
		for i: int in (lane[1] as Array).size() - 1:
			nearest = minf(nearest, here.distance_to(Geometry2D.get_closest_point_to_segment(here, lane[1][i], lane[1][i + 1])))
	return nearest
