extends Node
## Open tools/ways_test.tscn and press F6, works with --headless. The finished net of ways: quick from anywhere to
## anywhere in every time, never through a lake, over the passes one expects, and not older than what it was made from.

## Work of this core for one way, milliseconds; the best of three, for others use the computer too.
@export var most_ms: float = 5.0
@export var trips: int = 250

const EXPECTED: Array[Array] = [[1478, "Basel", "Chiasso", "Gotthard"], [1478, "Bern", "Domodossola", "Gemmi"], [1900, "Chur", "St. Moritz", "Julier"],
	[1478, "Luzern", "Meiringen", "Brünig"], [2025, "Bern", "Lugano", "Gotthard"], [1478, "Martigny", "Bern", ""]]
const YEARS: Array[int] = [1478, 1900, 2025]

var _failures: int = 0
var _towns: Dictionary[String, Vector2] = {}


func _ready() -> void:
	for place: Dictionary in (load("res://data/settlements.json") as JSON).data:
		if not _towns.has(place.name):
			_towns[place.name] = Vector2(place.middle[0], place.middle[1])
	_check_age()
	for year: int in YEARS:
		WorldTime.use(year)
		var land := SwissLand.new()
		_check_speed(land, year)
		for one: Array in EXPECTED:
			if one[0] == year and one[3] != "":
				_check_pass(land, one)
	print("ways test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _check_age() -> void:
	var known: Dictionary = (load(WayFinder.ARRIVALS) as JSON).data
	var now: Dictionary = JSON.parse_string(JSON.stringify(preload("res://tools/make_ways.gd").arrivals()))
	_check(known == now, "the arrivals are those of the scenes; else run tools/make_ways.tscn")
	for year: int in YEARS:
		var net: WayNet = WayFinder.for_year(year)._net
		var far: Array[String] = []
		for id: String in _towns:
			if not Array(net.nodes).any(func(at: Vector2) -> bool: return at.distance_to(_towns[id]) < 100.0):
				far.append(id)
		_check(far.is_empty(), "%d: every settlement is a waypoint %s" % [year, far])


func _check_speed(land: SwissLand, year: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spots: Array[Vector2] = []
	for region: Dictionary in Regions.all():
		spots.append(region.middle)
	var worst: float = 0.0
	var all := PackedFloat32Array()
	var slowest: String = ""
	var through_lakes: int = 0
	var broken: int = 0
	var straight: int = 0
	for i: int in trips:
		var from: Vector2 = spots[rng.randi() % spots.size()] if i % 3 == 0 else Vector2(rng.randf_range(495000, 830000), rng.randf_range(78000, 290000))
		var to: Vector2 = spots[rng.randi() % spots.size()] if i % 2 == 0 else _towns.values()[rng.randi() % _towns.size()]
		if from.distance_to(to) < 500.0:
			continue
		var line: PackedVector2Array
		var best: float = INF
		for turn: int in 3:
			var began: float = Ahead.own_ms()
			line = WayFinder.between(land, from, to)
			best = minf(best, Ahead.own_ms() - began)
		all.append(best)
		if best > worst:
			worst = best
			slowest = "%.0f km" % (from.distance_to(to) / 1000.0)
		broken += int(line[0] != from or line[-1] != to)
		for k: int in range(1, line.size()):
			broken += int(line[k].distance_to(line[k - 1]) > 1200.0)
		if line.size() > 100 and WayFinder.length_of(line) < from.distance_to(to) * 1.02:
			straight += 1
			print("      straight: %s to %s, %.0f km, %d points" % [from, to, from.distance_to(to) / 1000.0, line.size()])
		# Far abroad there are no ways, one goes straight to the nearest.
		var at_home: bool = _towns.values().any(func(at: Vector2) -> bool: return at.distance_to(from) < 25000.0)
		if at_home and not land.is_lake_roughly(from.x, from.y) and not land.is_lake_roughly(to.x, to.y):
			var wet: float = 0.0
			for k: int in range(1, line.size()):
				wet += line[k].distance_to(line[k - 1]) if _is_out_on_a_lake(land, line[k]) else 0.0
			if wet > 700.0:
				through_lakes += 1
				if through_lakes < 4:
					print("      %.0f m of lake from %s to %s" % [wet, from, to])
	all.sort()
	@warning_ignore("integer_division")
	print("      %d: %d ways, usually %.1f ms, slowest %.1f ms (%s)" % [year, all.size(), all[all.size() / 2], worst, slowest])
	_check(worst < most_ms, "%d: every way is found within %.0f ms" % [year, most_ms])
	_check(broken == 0, "%d: every line goes from the start to the goal without gaps" % year)
	_check(straight == 0, "%d: no long way is a mere straight line" % year)
	_check(through_lakes == 0, "%d: no way goes through a lake (%d)" % [year, through_lakes])


## Further from any shore than a line that follows it and cuts its corners.
static func _is_out_on_a_lake(land: SwissLand, at: Vector2) -> bool:
	for k: int in 8:
		var near: Vector2 = at + Vector2.from_angle(k * TAU / 8.0) * 300.0
		if not land.is_lake_roughly(near.x, near.y):
			return false
	return land.is_lake_roughly(at.x, at.y)


func _check_pass(land: SwissLand, one: Array) -> void:
	var line: PackedVector2Array = WayFinder.between(land, _towns[one[1]], _towns[one[2]])
	var told: Array = preload("res://tools/make_ways.gd").PASSES[one[3]]
	var nearest: float = INF
	for at: Vector2 in line:
		nearest = minf(nearest, at.distance_to(Vector2(told[0], told[1])))
	_check(nearest < 2500.0, "%d: %s - %s goes over: %s (%.1f km off, %.0f km long)" % [one[0], one[1], one[2], one[3], nearest / 1000.0, WayFinder.length_of(line) / 1000.0])


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failures += int(not good)
