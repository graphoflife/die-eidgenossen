extends Node
## Open tools/follow_rivers.tscn and press F6 (about four minutes, needs the files in data/land/alti/).
## Lays the rivers of data/land/rivers.json on the measured ground: tools/find_rivers.py only knows a
## point every 25 m and led some of them through hills. Each river stays near its old course and
## there takes the lowest ground, which is today's bed. What lies in places modelled by hand stays
## to the letter. Run it after find_rivers.py and lay_rivers.gd. Prints the points where the
## ground still stands more than TOO_DEEP over the water, before and after.

const FILE: String = "res://data/land/rivers.json"
## false = only look, write nothing.
@export var writes: bool = true
## Rivers laid by hand on purpose, and brooks that lie nearly wholly in the modelled valley: at its border they would jump.
@export var leaves: Array[String] = ["Rigiaa", "Rigiaa, before the slide", "Rotbach", "Seebach", "Sattelbach"]
## Drawn by hand: only a little beside their course.
@export var close_ones: Array[String] = ["Grosse Melchaa"]
@export var close_reach: float = 90.0
## Rivers whose old course left the valley altogether (the Aare ran over the Belpberg): first searched
## anew between these known points, those of find_rivers.py.
@export var anew: Dictionary[String, PackedVector2Array] = {
	"Aare": [Vector2(614238, 178774), Vector2(608491, 190992), Vector2(601018, 199324), Vector2(601703, 199880), Vector2(600485, 200324), Vector2(600865, 202659), Vector2(587565, 210454)],
	"Limmat": [Vector2(683416, 246938), Vector2(683249, 248047), Vector2(665688, 258390)]}
@export var anew_beside: float = 5000.0
## Metres to both sides of the old course to look at.
@export var reach: float = 260.0
## Metres of one search.
@export var piece: float = 1800.0
## Metres between the points that are written.
@export var spacing: float = 20.0
## How much dearer a way is per metre above the lowest ground near by.
@export var climb_cost: float = 3.0

const CELL: float = 8.0
const LEVEL: int = 2           ## of TrueHeights, a point every 8 m
const FINE_CELL: float = 4.0
const FINE_LEVEL: int = 1
const FINE_REACH: float = 70.0
const WIDE_CELL: float = 32.0
const WIDE_LEVEL: int = 4
const NEAR: int = 12           ## cells within which the lowest ground is looked for
const TOO_DEEP: float = 5.0
const MODELLED: float = ModelledSquares.RING + 40.0

var _known: TrueHeights = TrueHeights.shared()
var _squares: Array[Rect2] = []
var _reach: float


func _ready() -> void:
	for region: Dictionary in Regions.all():
		var side: float = Regions.side_of(region) + 2.0 * MODELLED
		_squares.append(Rect2((region.middle as Vector2) - Vector2.ONE * side * 0.5, Vector2.ONE * side))
	var lines: PackedStringArray = FileAccess.get_file_as_string(FILE).strip_edges().trim_prefix("[").trim_suffix("]").strip_edges().split("\n")
	for i: int in lines.size():
		lines[i] = lines[i].strip_edges().trim_suffix(",")
		var data: Dictionary = JSON.parse_string(lines[i])
		var before: String = _judge(Rivers.new(data))
		if leaves.has(data.name):
			print("LEFT %s: %s" % [data.name, before])
			continue
		_reach = close_reach if close_ones.has(data.name) else reach
		if anew.has(data.name):
			data.points = _anew(anew[data.name], data)
		data.points = _follow(data)
		data["on_measured_ground"] = true
		lines[i] = JSON.stringify(data, "", false)
		print("LAID %s: before %s; now %s" % [data.name, before, _judge(Rivers.new(data), true)])
	if writes:
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		file.store_string("[\n" + ",\n".join(lines) + "\n]\n")
		file.close()
	get_tree().quit()


func _is_free(at: Vector2) -> bool:
	if not _known.has(at.x, at.y):
		return false
	for square: Rect2 in _squares:
		if square.has_point(at):
			return false
	return true


## How the river lies on the measured ground.
func _judge(river: Rivers, lists: bool = false) -> String:
	var laid: Rivers = river.laid_on(_known, river.box.grow(100.0))
	var bad: int = 0
	var worst: float = 0.0
	var where := Vector2.ZERO
	var count: int = 0
	for i: int in laid.points.size():
		if not _is_free(laid.points[i]):
			continue
		count += 1
		var over: float = _known.height_at(laid.points[i].x, laid.points[i].y) - laid.levels[i]
		bad += int(over > TOO_DEEP)
		if over > worst:
			worst = over
			where = laid.points[i]
	for i: int in laid.points.size():
		if lists and _is_free(laid.points[i]) and _known.height_at(laid.points[i].x, laid.points[i].y) - laid.levels[i] > TOO_DEEP:
			print("    %s %d %s: %.1f m" % [river.name, i, laid.points[i], _known.height_at(laid.points[i].x, laid.points[i].y) - laid.levels[i]])
	return "%d of %d points under more than %.0f m, worst %.1f m at %s" % [bad, count, TOO_DEEP, worst, where.round()]


## The whole river roughly, a point every 32 m, over ground no higher than where it comes from.
func _anew(over: PackedVector2Array, data: Dictionary) -> Array:
	var line := PackedVector2Array([Vector2(data.points[0][0], data.points[0][1])])
	for i: int in range(1, over.size()):
		var goal: Vector2 = _lowest_near(over[i], 150.0) if i < over.size() - 1 else Vector2(data.points[-1][0], data.points[-1][1])
		line.append_array(_search(PackedVector2Array(), line[-1], goal, WIDE_CELL, WIDE_LEVEL, anew_beside))
	var points: Array = []
	for at: Vector2 in line:
		points.append([at.x, at.y, data.points[-1][2]])
	return points


func _follow(data: Dictionary) -> Array:
	var old: Array = data.points
	var found: Array = []
	var i: int = 0
	while i < old.size():
		if not _is_free(Vector2(old[i][0], old[i][1])):
			found.append(old[i])
			i += 1
			continue
		var stretch: Array = []
		while i < old.size() and _is_free(Vector2(old[i][0], old[i][1])):
			stretch.append(old[i])
			i += 1
		if stretch.size() > 3:
			# The very source and mouth were only known roughly; two rivers that meet there move alike.
			for end: int in [0, -1]:
				if (end == 0 and found.is_empty()) or (end == -1 and i == old.size()):
					var bed: Vector2 = _lowest_near(Vector2(stretch[end][0], stretch[end][1]), minf(150.0, _reach * 0.6))
					stretch[end] = [bed.x, bed.y] + (stretch[end] as Array).slice(2)
			stretch = _lay(stretch, data)
		found.append_array(stretch)
	return found


## One stretch between two places, or a whole river. Its two ends stay where they are.
func _lay(old: Array, data: Dictionary) -> Array:
	var chain := PackedVector2Array()
	for point: Array in old:
		chain.append(Vector2(point[0], point[1]))
	# Once roughly; then finely along what was found, with other goals on the way: where the first
	# search had to run into a side hollow for its goal and back again, the second one does not.
	var course: PackedVector2Array = _pieces(chain, piece, CELL, LEVEL, _reach, true)
	course = _pieces(_without_spurs(GradedWay.even_steps(course, spacing)), piece * 0.61, FINE_CELL, FINE_LEVEL, FINE_REACH, false)
	course = GradedWay.even_steps(_without_spurs(GradedWay.even_steps(course, spacing)), spacing)
	var points: Array = []
	var near: int = 0
	for at: Vector2 in course:
		# Width and depth of the old point near by.
		while near < chain.size() - 1 and chain[near + 1].distance_squared_to(at) <= chain[near].distance_squared_to(at):
			near += 1
		var point: Array = [snappedf(at.x, 0.1), snappedf(at.y, 0.1), old[near][2]]
		if old[near].size() > 3:
			point.append_array(old[near].slice(3))
		points.append(point)
	var laid: Rivers = Rivers.new({"name": data.name, "width": data.width, "depth": data.depth, "points": points})
	laid = laid.laid_on(_known, laid.box.grow(100.0))
	for k: int in points.size():
		points[k][2] = snappedf(laid.levels[k], 0.01)
	return points


## Cuts off where the way runs somewhere and straight back again.
func _without_spurs(line: PackedVector2Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	var i: int = 0
	while i < line.size():
		found.append(line[i])
		var next: int = i + 1
		for k: int in range(i + 4, mini(i + 40, line.size())):
			if line[i].distance_to(line[k]) < spacing * 1.3:
				next = k
		i = next
	return found


func _pieces(chain: PackedVector2Array, longest: float, cell: float, level: int, beside: float, seeks: bool) -> PackedVector2Array:
	var course := PackedVector2Array([chain[0]])
	var from: int = 0
	while from < chain.size() - 1:
		var to: int = from + 1
		var length: float = chain[from].distance_to(chain[to])
		while to < chain.size() - 1 and length < longest:
			to += 1
			length += chain[to - 1].distance_to(chain[to])
		var is_free_goal: bool = seeks and to < chain.size() - 1
		var goal: Vector2 = _lowest_near(chain[to], minf(120.0, beside * 0.6)) if is_free_goal else chain[to]
		course.append_array(_search(chain.slice(from, to + 1), course[-1], goal, cell, level, beside))
		from = to
	for turn: int in 3:
		var before: PackedVector2Array = course.duplicate()
		for k: int in range(1, course.size() - 1):
			course[k] = (before[k - 1] + before[k] * 2.0 + before[k + 1]) * 0.25
	return course


func _lowest_near(at: Vector2, within: float) -> Vector2:
	var best := at
	var least: float = INF
	var count: int = int(within / CELL)
	for row: int in range(-count, count + 1):
		for column: int in range(-count, count + 1):
			var spot: Vector2 = at + Vector2(column, row) * CELL
			var height: float = _known.height_at(spot.x, spot.y, LEVEL) + spot.distance_to(at) * 0.01
			if height < least:
				least = height
				best = spot
	return best


## The cheapest way over low ground, without its first point.
func _search(chain: PackedVector2Array, from: Vector2, to: Vector2, cell: float, level: int, beside: float) -> PackedVector2Array:
	var box := Rect2(from, Vector2.ZERO).expand(to)
	for point: Vector2 in chain:
		box = box.expand(point)
	box = box.grow(beside + cell)
	var size := Vector2i((box.size / cell).ceil())
	var heights := PackedFloat32Array()
	heights.resize(size.x * size.y)
	for row: int in size.y:
		for column: int in size.x:
			var at: Vector2 = box.position + Vector2(column, row) * cell
			heights[row * size.x + column] = _known.height_at(at.x, at.y, level)
	var low: PackedFloat32Array = _lowest_around(heights, size)
	# No river climbs over the place it comes from.
	var most: float = _known.height_at(from.x, from.y, level) + 2.0
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.update()
	for row: int in size.y:
		for column: int in size.x:
			var i: int = row * size.x + column
			var at: Vector2 = box.position + Vector2(column, row) * cell
			var away: float = INF if not chain.is_empty() else 0.0
			for k: int in chain.size() - 1:
				away = minf(away, Geometry2D.get_closest_point_to_segment(at, chain[k], chain[k + 1]).distance_squared_to(at))
			if away > beside * beside:
				grid.set_point_solid(Vector2i(column, row))
			else:
				grid.set_point_weight_scale(Vector2i(column, row), 1.0 + climb_cost * minf(heights[i] - low[i], 30.0) + climb_cost * 10.0 * maxf(heights[i] - most, 0.0))
	var first := Vector2i(((from - box.position) / cell).round())
	var last := Vector2i(((to - box.position) / cell).round())
	grid.set_point_solid(first, false)
	grid.set_point_solid(last, false)
	var way := PackedVector2Array()
	for spot: Vector2i in grid.get_id_path(first, last).slice(1, -1):
		way.append(box.position + Vector2(spot) * cell)
	if way.is_empty() and first.distance_squared_to(last) > 2:
		push_error("no way from %s to %s" % [from, to])
	way.append(to)
	return way


## Lowest height within NEAR cells, first along the rows, then along the columns.
func _lowest_around(heights: PackedFloat32Array, size: Vector2i) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	rows.resize(heights.size())
	var found: PackedFloat32Array = rows.duplicate()
	for row: int in size.y:
		for column: int in size.x:
			var least: float = INF
			for k: int in range(maxi(column - NEAR, 0), mini(column + NEAR + 1, size.x)):
				least = minf(least, heights[row * size.x + k])
			rows[row * size.x + column] = least
	for row: int in size.y:
		for column: int in size.x:
			var least: float = INF
			for k: int in range(maxi(row - NEAR, 0), mini(row + NEAR + 1, size.y)):
				least = minf(least, rows[k * size.x + column])
			found[row * size.x + column] = least
	return found
