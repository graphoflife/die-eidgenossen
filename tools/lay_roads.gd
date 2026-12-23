extends Node
## Open tools/lay_roads.tscn and press F6. Lays roads and paths over the big map
## and writes them into data/land/roads.json. Between the given points a path
## looks for the easiest way over the real land: along the slope rather than
## straight up, across a river only where it must, as feet would have found it.

const FILE: String = "res://data/land/roads.json"
## Side of a cell in which a way is looked for, metres.
const CELL: float = 8.0
## Metres between the stored points.
const STEP: float = 10.0
## The search may leave the line between two given points by so much.
const ROOM: float = 420.0
## From this grade on a walker goes round.
const EASY: float = 0.17
const STEEPEST: float = 0.40
## Crossing a river costs as much as so many metres.
const RIVER_COST: float = 140.0
const MOVES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
	Vector2i(2, 1), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(1, -2), Vector2i(2, -1)]

## by_hand: these points as they are; search: from the last point through these.
## trail: the way of the story, with crosses, benches and poles.
const ROADS: Array[Dictionary] = [
	{name = "Road up the Waldemme", kind = "cart", width = 1.7, to = 1700,
		note = "a road up the valley is plausible; its course is invented",
		legs = [{search = [Vector2(644330, 192900), Vector2(644150, 192200)]}, {search = [Vector2(644058, 191742)]},
			{by_hand = [Vector2(644066, 191650), Vector2(644082, 191570), Vector2(644106, 191490), Vector2(644138, 191430), Vector2(644160, 191385), Vector2(644168, 191330), Vector2(644160, 191280), Vector2(644172, 191215), Vector2(644184, 191160),
				Vector2(644186, 191110), Vector2(644176, 191055), Vector2(644176, 191000), Vector2(644170, 190930), Vector2(644184, 190850), Vector2(644192, 190718)]},
			{search = [Vector2(644190, 190100), Vector2(644150, 189500)]}]},
	{name = "Path over the Sattel", kind = "foot", width = 1.3, trail = true, to = 1900,
		note = "Sattelpass between Entlebuch and Obwalden; use in 1478 plausible, course worked out from the slope",
		legs = [{by_hand = [Vector2(644185, 191134), Vector2(644240, 191122), Vector2(644300, 191137), Vector2(644356, 191162), Vector2(644420, 191172), Vector2(644490, 191160), Vector2(644548, 191128), Vector2(644606, 191112), Vector2(644670, 191098),
				Vector2(644740, 191086), Vector2(644806, 191090), Vector2(644860, 191070)]},
			{search = [Vector2(645350, 191180), Vector2(646290, 190930), Vector2(646900, 190870), Vector2(647488, 190790)]},
			{search = [Vector2(647640, 190850), Vector2(647900, 190830), Vector2(648110, 190740), Vector2(648325, 190785), Vector2(648420, 190740), Vector2(648512, 190730)]},
			{search = [Vector2(648900, 190700)]}]},
]

var _land: SwissLand
var _rivers: Array[Rivers]
var _heights: Dictionary[Vector2i, float] = {}
var _wet: Dictionary[Vector2i, bool] = {}
var _taste := FastNoiseLite.new()


func _ready() -> void:
	_land = SwissLand.shared()
	_rivers = _land.rivers
	_taste.seed = 1478
	_taste.frequency = 0.012
	for river: Rivers in _rivers:
		for i: int in river.points.size() - 1:
			for k: int in ceili(river.points[i].distance_to(river.points[i + 1]) / 3.0):
				var at: Vector2 = river.points[i].move_toward(river.points[i + 1], k * 3.0)
				var reach: int = ceili(river.widths[i] * 0.5 / CELL)
				for z: int in range(-reach, reach + 1):
					for x: int in range(-reach, reach + 1):
						_wet[_cell(at) + Vector2i(x, z)] = true
	var lines := PackedStringArray()
	for plan: Dictionary in ROADS:
		var road: Dictionary = plan.duplicate()
		road.erase("legs")
		var points: Array = []
		var line: PackedVector2Array = _lay(plan.legs)
		for at: Vector2 in line:
			points.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1)])
		road.points = points
		lines.append(JSON.stringify(road, "", false))
		_describe(plan.name, line)
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[\n" + ",\n".join(lines) + "\n]\n")
	file.close()
	get_tree().quit()


func _describe(title: String, line: PackedVector2Array) -> void:
	var length: float = 0.0
	var steepest: float = 0.0
	for i: int in range(3, line.size()):
		length += line[i].distance_to(line[i - 1])
		steepest = maxf(steepest, absf(_ground(line[i]) - _ground(line[i - 3])) / (STEP * 3.0))
	print("%s: %d m, from %.0f to %.0f m, steepest %.2f" % [title, length, _ground(line[0]), _ground(line[-1]), steepest])


func _lay(legs: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for leg: Dictionary in legs:
		if leg.has("by_hand"):
			line.append_array(PackedVector2Array(leg.by_hand))
			continue
		for goal: Vector2 in leg.search:
			if line.is_empty():
				line.append(goal)
			else:
				line.append_array(_search(line[-1], goal))
	return GradedWay.even_steps(GradedWay.round_off(line), STEP)


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).round())


func _ground(at: Vector2) -> float:
	return _land.smooth_height_at(at.x, at.y)


func _height(cell: Vector2i) -> float:
	if not _heights.has(cell):
		_heights[cell] = _ground(Vector2(cell) * CELL)
	return _heights[cell]


func _search(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start: Vector2i = _cell(from)
	var goal: Vector2i = _cell(to)
	var room := Rect2(from, Vector2.ZERO).expand(to).grow(ROOM)
	var cost: Dictionary[Vector2i, float] = {start: 0.0}
	var before: Dictionary[Vector2i, Vector2i] = {}
	var done: Dictionary[Vector2i, bool] = {}
	# A heap of [estimate, cell].
	var heap: Array[Array] = [[0.0, start]]
	while not heap.is_empty():
		var here: Vector2i = _pop(heap)
		if done.has(here):
			continue
		done[here] = true
		if here == goal:
			break
		for move: Vector2i in MOVES:
			var next: Vector2i = here + move
			if done.has(next) or not room.has_point(Vector2(next) * CELL):
				continue
			var price: float = cost[here] + _price(here, next)
			if price < cost.get(next, INF):
				cost[next] = price
				before[next] = here
				_push(heap, [price + Vector2(next - goal).length() * CELL, next])
	var cells: Array[Vector2i] = [goal]
	while cells[-1] != start and before.has(cells[-1]):
		cells.append(before[cells[-1]])
	cells.reverse()
	var line := PackedVector2Array()
	for i: int in range(3, cells.size() - 3, 3):
		line.append(Vector2(cells[i]) * CELL)
	line.append(to)
	return line


func _price(from: Vector2i, to: Vector2i) -> float:
	var length: float = Vector2(to - from).length() * CELL
	var grade: float = absf(_height(to) - _height(from)) / length
	var side := Vector2i(-(to - from).y, (to - from).x)
	var tilt: float = absf(_height(to + side) - _height(to - side)) / (length * 2.0)
	var price: float = 1.0 + pow(grade / EASY, 2.0) * 1.1 + pow(tilt / 0.55, 3.0) * 1.2 + maxf(grade - STEEPEST, 0.0) * 60.0
	price *= 1.0 + 0.5 * _taste.get_noise_2d(to.x * CELL - 640000.0, to.y * CELL - 190000.0)
	return length * price + (RIVER_COST * length / CELL if _wet.has(to) else 0.0)


func _push(heap: Array[Array], entry: Array) -> void:
	heap.append(entry)
	var i: int = heap.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if heap[parent][0] <= heap[i][0]:
			return
		var other: Array = heap[parent]
		heap[parent] = heap[i]
		heap[i] = other
		i = parent


func _pop(heap: Array[Array]) -> Vector2i:
	var top: Vector2i = heap[0][1]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i: int = 0
	while true:
		var child: int = i * 2 + 1
		if child >= heap.size():
			break
		if child + 1 < heap.size() and heap[child + 1][0] < heap[child][0]:
			child += 1
		if heap[i][0] <= heap[child][0]:
			break
		var other: Array = heap[child]
		heap[child] = heap[i]
		heap[i] = other
		i = child
	return top
