class_name WayFinder
extends RefCounted
## How one travels from any point of the country to any other: to the nearest ways of the
## finished net (WayNet) and along it. A few milliseconds at most, on any core; the net itself
## was laid out by tools/make_ways.tscn.

const FOLDER: String = "res://data/land/ways/"
## Each net and the last year it holds for: before the carriage roads over the passes, with them, today.
const TIMES: Dictionary[StringName, int] = {&"before": 1819, &"roads": 1959, &"today": 99999}

const ARRIVALS: String = FOLDER + "arrivals.json"

const COST_PER_SLOPE: float = 26.0
const COST_OF_LAKE: float = 40.0
## Beside the ways one walks more slowly.
const OFF_THE_WAY: float = 1.35
## Straight on, if the goal is no further than this, metres.
const NEIGHBOURS: float = 7000.0
## So many different ways are looked at from each end.
const TRIED: int = 5
const CELL: float = 2000.0
const FARTHEST_RING: int = 60
## The line of a long journey is seen from far away: no more points than this.
const MOST_POINTS: int = 500

static var _nets: Dictionary[StringName, WayFinder] = {}
static var _lock := Mutex.new()
static var _warming: int = -1
static var _arrivals: Dictionary = {}

var _net: WayNet
var _graph := Graph.new()
## Square of CELL metres -> points of ways in it: [way, point, way, point, ...].
var _near: Dictionary[Vector2i, PackedInt32Array] = {}


## Where an end of the journey joins the net.
class Joint:
	var way: int
	var point: int
	var cost: float
	## Share of the way that lies before this point.
	var share: float


## The net for the search of the engine. That one only knows costs of points, and asking a script
## for each way made it ten times slower. So every way is a point too, half-way between its ends, and
## carries the cost.
class Graph extends AStar2D:
	## No way costs less than this for each metre; so the search never guesses too high.
	const CHEAPEST: float = 0.4

	func join(from: int, to: int, by: int, cost: float) -> void:
		var half: float = maxf(get_point_position(from).distance_to(get_point_position(to)) * 0.5, 0.5)
		add_point(by, (get_point_position(from) + get_point_position(to)) * 0.5, maxf(cost / CHEAPEST / half - 1.0, 0.0))
		connect_points(from, by)
		connect_points(by, to)

	## Of a way from the search: ends and the ways between them take turns.
	func cost_of(stops: PackedInt64Array) -> float:
		var whole: float = 0.0
		for i: int in range(1, stops.size(), 2):
			whole += (get_point_weight_scale(stops[i]) + 1.0) * maxf(get_point_position(stops[i - 1]).distance_to(get_point_position(stops[i + 1])) * 0.5, 0.5)
		return whole * CHEAPEST


## Where the road of a place arrives, metres east and north of its middle, for whoever comes from that other place.
## Read from the scenes by tools/make_ways.tscn: the scene file itself comes too late for the journey.
static func arrival_of(id: StringName, from: StringName) -> Vector2:
	if _arrivals.is_empty():
		_arrivals = (load(ARRIVALS) as JSON).data
	var known: Dictionary = _arrivals.get(String(id), {})
	var at: Array = known.get(String(from), known.get("", [0, 0]))
	return Vector2(at[0], at[1])


static func time_of(year: int) -> StringName:
	for id: StringName in TIMES:
		if year <= TIMES[id]:
			return id
	return &"today"


## Reads the net of this year on another core, so that nobody waits for it at the start of a journey.
static func warm_up() -> void:
	if _warming >= 0 and not WorkerThreadPool.is_task_completed(_warming):
		return
	rest()
	arrival_of(&"", &"")
	if not _nets.has(time_of(WorldTime.year)):
		_warming = WorkerThreadPool.add_task(for_year.bind(WorldTime.year), false, "net of ways")


## Nothing is being read any more.
static func rest() -> void:
	if _warming >= 0:
		WorkerThreadPool.wait_for_task_completion(_warming)
		_warming = -1


## Read once.
static func for_year(year: int) -> WayFinder:
	var id: StringName = time_of(year)
	_lock.lock()
	if not _nets.has(id):
		_nets[id] = WayFinder.new(load(FOLDER + id + ".res"))
	var found: WayFinder = _nets[id]
	_lock.unlock()
	return found


## Points at even distances, Swiss coordinates, start and goal included.
static func between(land: SwissLand, from: Vector2, to: Vector2, year: int = WorldTime.year) -> PackedVector2Array:
	return _softened(for_year(year)._find(land, from, to))


func _init(net: WayNet) -> void:
	_net = net
	for i: int in net.nodes.size():
		_graph.add_point(i, net.nodes[i])
	var ways: int = net.costs.size()
	_graph.reserve_space(net.nodes.size() + ways + TRIED * 4 + 2)
	for way: int in ways:
		_graph.join(net.ends[way * 2], net.ends[way * 2 + 1], net.nodes.size() + way, net.costs[way])
		for i: int in range(net.firsts[way], net.firsts[way + 1]):
			var cell := Vector2i((net.points[i] / CELL).floor())
			if not _near.has(cell):
				_near[cell] = PackedInt32Array()
			_near[cell].append(way)
			_near[cell].append(i)


func _find(land: SwissLand, from: Vector2, to: Vector2) -> PackedVector2Array:
	var direct := PackedVector2Array([from, to])
	var starts: Array[Joint] = _joints(land, from)
	var goals: Array[Joint] = _joints(land, to)
	var least: float = _straight_cost(land, from, to) * OFF_THE_WAY if from.distance_to(to) < NEIGHBOURS else INF
	var best: PackedVector2Array = direct
	# Both beside the same way.
	for a: Joint in starts:
		for b: Joint in goals:
			var cost: float = a.cost + b.cost + absf(a.share - b.share) * _net.costs[a.way]
			if a.way == b.way and cost < least:
				least = cost
				best = PackedVector2Array([from]) + _part(a.point, b.point) + PackedVector2Array([to])
	if starts.is_empty() or goals.is_empty():
		return best
	# The graph belongs to all: one journey at a time.
	_lock.lock()
	var first_way: int = _net.nodes.size()
	var start: int = first_way + _net.costs.size()
	var goal: int = start + 1
	_graph.add_point(start, from)
	_graph.add_point(goal, to)
	var by: Dictionary[int, Joint] = {}
	_join(start, starts, by)
	_join(goal, goals, by)
	var stops: PackedInt64Array = _graph.get_id_path(start, goal)
	var whole: float = _graph.cost_of(stops)
	_graph.remove_point(start)
	_graph.remove_point(goal)
	for id: int in by:
		_graph.remove_point(id)
	_lock.unlock()
	if stops.size() < 5 or whole >= least:
		return best
	var line := PackedVector2Array([from])
	line.append_array(_to_end(by[stops[1]], stops[2]))
	for i: int in range(3, stops.size() - 2, 2):
		_go_on(line, _along(stops[i] - first_way, stops[i - 1]))
	var last: PackedVector2Array = _to_end(by[stops[stops.size() - 2]], stops[stops.size() - 3])
	last.reverse()
	_go_on(line, last)
	line.append(to)
	return line


## The best few places near a point where the net can be reached.
func _joints(land: SwissLand, at: Vector2) -> Array[Joint]:
	var middle := Vector2i((at / CELL).floor())
	var nearest: Dictionary[int, Vector2] = {}
	var stop_at: int = FARTHEST_RING
	var ring: int = 0
	while ring <= stop_at:
		for y: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring or not _near.has(middle + Vector2i(x, y)):
					continue
				var found: PackedInt32Array = _near[middle + Vector2i(x, y)]
				for i: int in range(0, found.size(), 2):
					var away: float = at.distance_squared_to(_net.points[found[i + 1]])
					if not nearest.has(found[i]) or away < nearest[found[i]].x:
						nearest[found[i]] = Vector2(away, found[i + 1])
		if nearest.size() >= TRIED and stop_at == FARTHEST_RING:
			# One more, for in the corner of a square the next one may be nearer.
			stop_at = ring + 1
		ring += 1
	var order: Array[int] = nearest.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return nearest[a].x < nearest[b].x)
	var joints: Array[Joint] = []
	for way: int in order.slice(0, TRIED):
		var one := Joint.new()
		one.way = way
		one.point = int(nearest[way].y)
		one.cost = _straight_cost(land, at, _net.points[one.point]) * OFF_THE_WAY
		one.share = float(one.point - _net.firsts[way]) / maxi(_net.firsts[way + 1] - 1 - _net.firsts[way], 1)
		joints.append(one)
	return joints


## Ties a new point to both ends of each way that is near it. by: which joint each new way came from.
func _join(id: int, joints: Array[Joint], by: Dictionary[int, Joint]) -> void:
	for one: Joint in joints:
		for side: int in 2:
			var way: int = _net.nodes.size() + _net.costs.size() + 2 + by.size()
			_graph.join(id, _net.ends[one.way * 2 + side], way, one.cost + _net.costs[one.way] * (one.share if side == 0 else 1.0 - one.share))
			by[way] = one


## Like the ways of the net, roughly: steepness, height, and never through a lake if there is another way.
static func _straight_cost(land: SwissLand, from: Vector2, to: Vector2) -> float:
	var parts: int = clampi(ceili(from.distance_to(to) / 400.0), 1, 16)
	var each: float = from.distance_to(to) / parts
	var before: float = land.height_at(from.x, from.y)
	var cost: float = 0.0
	for i: int in range(1, parts + 1):
		var at: Vector2 = from.lerp(to, float(i) / parts)
		var here: float = land.height_at(at.x, at.y)
		var steep: float = absf(here - before) / maxf(each, 1.0)
		cost += each * (1.0 + COST_PER_SLOPE * steep * steep + steep * 5.0 + (COST_OF_LAKE if land.is_lake_roughly(at.x, at.y) else 0.0))
		before = here
	return cost


func _part(from: int, to: int) -> PackedVector2Array:
	var part: PackedVector2Array = _net.points.slice(mini(from, to), maxi(from, to) + 1)
	if to < from:
		part.reverse()
	return part


func _to_end(joint: Joint, node: int) -> PackedVector2Array:
	var is_first: bool = _net.ends[joint.way * 2] == node
	return _part(joint.point, _net.firsts[joint.way] if is_first else _net.firsts[joint.way + 1] - 1)


func _along(way: int, from: int) -> PackedVector2Array:
	var first: int = _net.firsts[way]
	var last: int = _net.firsts[way + 1] - 1
	return _part(first, last) if _net.ends[way * 2] == from else _part(last, first)


## Hangs the next piece on. Where it first goes back the same way, as out of a side valley, both are cut.
static func _go_on(line: PackedVector2Array, next: PackedVector2Array) -> void:
	var skip: int = 0
	while skip + 1 < next.size() and line.size() > 2 and line[line.size() - 2].distance_squared_to(next[skip + 1]) < 250.0 * 250.0:
		line.remove_at(line.size() - 1)
		skip += 1
	line.append_array(next.slice(skip))


## Ways have no corners: even steps, then twice the middle of three neighbours.
static func _softened(line: PackedVector2Array) -> PackedVector2Array:
	var step: float = maxf(150.0, length_of(line) / MOST_POINTS)
	var even := PackedVector2Array([line[0]])
	var left: float = step
	for i: int in range(1, line.size()):
		var long: float = line[i - 1].distance_to(line[i])
		while left < long:
			even.append(line[i - 1].lerp(line[i], left / long))
			left += step
		left -= long
	even.append(line[-1])
	for turn: int in 2:
		var before: Vector2 = even[0]
		for i: int in range(1, even.size() - 1):
			var here: Vector2 = even[i]
			even[i] = before * 0.25 + here * 0.5 + even[i + 1] * 0.25
			before = here
	return even


static func length_of(line: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, line.size()):
		sum += line[i - 1].distance_to(line[i])
	return sum


## On foot: 4.2 km an hour on the flat, an hour for each 400 metres of climb.
static func hours_on_foot(land: SwissLand, line: PackedVector2Array) -> float:
	var climb: float = 0.0
	var before: float = land.height_at(line[0].x, line[0].y)
	for i: int in range(4, line.size(), 4):
		var here: float = land.height_at(line[i].x, line[i].y)
		climb += maxf(here - before, 0.0)
		before = here
	return length_of(line) / 4200.0 + climb / 400.0
