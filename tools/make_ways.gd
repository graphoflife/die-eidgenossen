extends Node
## Open tools/make_ways.tscn and press F6 (or start it with --headless; some minutes). Lays the ways of the whole country and
## writes one net for each time into data/land/ways/. Run it again after a change of the heights, of data/settlements.json or of
## the regions; tools/ways_test.tscn says when that is needed.
##
## Waypoints are all settlements, the middles of the regions, the passes below, and valley floors where nothing else
## is near. Neighbours are joined over the real heights (WaySearch). The great roads below cost less than any path.
## Passes, roads and their years: general knowledge, NOT checked against a source. Plausible, not documented.

const FOLDER: String = "res://data/land/ways/"
## A year for each net, see WayFinder.TIMES.
const YEARS: Dictionary[StringName, int] = {&"before": 1478, &"roads": 1900, &"today": 2025}
## Valley floors every so many metres, unless another waypoint is nearer than NEAR.
const SPACING: float = 5000.0
const NEAR: float = 3200.0
## No waypoints further than this from every settlement: abroad.
const ABROAD: float = 14000.0
## A way is left out if the way over others costs no more than this times as much.
const NO_BETTER: float = 1.03
## A bent line is kept to within so many metres.
const TRUE_TO: float = 45.0

## Name: about where (Swiss coordinates), height of the saddle, metres.
const PASSES: Dictionary[String, Array] = {
	"Gotthard": [686300, 157000, 2106], "Furka": [674600, 158300, 2429], "Grimsel": [668600, 157100, 2164], "Susten": [676200, 175600, 2224],
	"Oberalp": [693900, 168300, 2044], "Lukmanier": [704200, 157800, 1915], "Nufenen": [672700, 147500, 2478], "Simplon": [645500, 122300, 2005],
	"Grosser St. Bernhard": [579200, 79800, 2469], "Klausen": [708600, 191800, 1948], "Pragel": [710000, 205200, 1550], "Brünig": [654800, 178600, 1008],
	"Bernina": [798500, 143600, 2328], "Julier": [775700, 149200, 2284], "Maloja": [773700, 141300, 1815], "Albula": [783900, 161500, 2312],
	"Flüela": [791500, 180500, 2383], "Ofen": [819000, 169000, 2149], "Umbrail": [829200, 158200, 2501], "Splügenpass": [745400, 152200, 2113],
	"San Bernardino": [734000, 150700, 2065], "Septimer": [769900, 143400, 2310], "Jaun": [592200, 160100, 1509], "Mosses": [573900, 138700, 1445],
	"Pillon": [583000, 133900, 1546], "Saanenmöser": [590500, 152400, 1279], "Gemmi": [613700, 138700, 2322], "Lötschen": [620700, 140800, 2690],
	"Rawil": [602900, 137900, 2429], "Sanetsch": [587700, 131200, 2252], "Grosse Scheidegg": [651900, 167500, 1962], "Joch": [672000, 181000, 2207],
	"Surenen": [680500, 187100, 2291], "Forclaz": [566400, 100900, 1527], "Oberer Hauenstein": [622900, 243700, 731], "Unterer Hauenstein": [632600, 246900, 691],
	"Passwang": [613900, 246600, 943], "Pierre Pertuis": [581500, 229500, 827], "Vue des Alpes": [557000, 213800, 1283], "Bözberg": [651500, 259800, 569],
	"Ricken": [717500, 235500, 792], "Wildhaus": [744500, 229900, 1090], "Kunkels": [750000, 194300, 1357], "Wolfgang": [784200, 190300, 1631], "Ceneri": [714700, 110400, 554],
}
## Long bridges and dams: straight over the water. The one at Rapperswil is of 1358.
const OVER_WATER: Array[Array] = [["Rapperswil", "Hurden"]]
const MORE_PLACES: Dictionary[String, Vector2] = {"Hurden": Vector2(702700, 229600)}
## On the great roads each metre costs so much, and each metre up or down so much: x, y.
## Great ways of old: over the passes on mule tracks, between the towns on cart roads. They stay in every time.
const OLD := Vector2(1.0, 4.5)
const OLD_WAYS: Array[Array] = [
	["Basel", "Liestal", "Sissach", "Unterer Hauenstein", "Olten", "Zofingen", "Sursee", "Sempach", "Luzern"],
	["Liestal", "Oberer Hauenstein", "Balsthal", "Wiedlisbach", "Solothurn", "Büren an der Aare", "Aarberg", "Murten", "Avenches", "Payerne", "Moudon", "Lausanne"],
	["Zürich", "Baden", "Brugg", "Bözberg", "Laufenburg", "Rheinfelden", "Basel"], ["Brugg", "Lenzburg", "Aarau", "Olten"],
	["Zürich", "Winterthur", "Frauenfeld", "Weinfelden", "Kreuzlingen"], ["Winterthur", "Wil", "St. Gallen", "Rorschach", "Rheineck", "Altstätten", "Werdenberg", "Sargans", "Maienfeld", "Chur"],
	["Zürich", "Bülach", "Eglisau", "Schaffhausen"], ["Zürich", "Wädenswil", "Lachen", "Näfels", "Weesen", "Walenstadt", "Sargans", "Bad Ragaz", "Chur"],
	["Zürich", "Baar", "Zug", "Arth", "Goldau", "Schwyz", "Brunnen"], ["Luzern", "Küssnacht", "Arth"],
	["Altdorf", "Andermatt", "Gotthard", "Airolo", "Faido", "Biasca", "Bellenz", "Ceneri", "Lugano", "Mendrisio", "Chiasso", "Como"], ["Flüelen", "Altdorf"], ["Bellenz", "Locarno"],
	["Bern", "Burgdorf", "Langenthal", "Zofingen", "Aarau"], ["Bern", "Freiburg", "Romont", "Moudon"], ["Bern", "Thun", "Spiez", "Interlaken"], ["Bern", "Murten"],
	["Luzern", "Malters", "Wolhusen", "Entlebuch", "Schüpfheim", "Escholzmatt", "Langnau", "Bern"], ["Wolhusen", "Willisau", "Huttwil", "Langenthal"],
	["Luzern", "Stans", "Sarnen", "Brünig", "Meiringen", "Grimsel"], ["Stans", "Engelberg", "Joch", "Meiringen"], ["Engelberg", "Surenen", "Altdorf"],
	["Genf", "Coppet", "Nyon", "Rolle", "Morges", "Lausanne", "Vevey", "Montreux", "Villeneuve", "Aigle", "Bex", "St-Maurice", "Martigny", "Sitten", "Siders", "Leuk", "Visp", "Brig", "Simplon", "Domodossola"],
	["Martigny", "Grosser St. Bernhard"], ["Lausanne", "Cossonay", "Orbe", "Yverdon", "Grandson", "Neuenburg", "Biel", "Solothurn"], ["Orbe", "Vallorbe"],
	["Brig", "Ernen", "Furka", "Andermatt", "Oberalp", "Disentis", "Ilanz", "Chur"], ["Disentis", "Lukmanier", "Biasca"],
	["Chur", "Thusis", "Splügen", "Splügenpass", "Chiavenna"], ["Splügen", "San Bernardino", "Bellenz"], ["Chur", "Tiefencastel", "Julier", "St. Moritz"],
	["Tiefencastel", "Septimer", "Vicosoprano", "Chiavenna"], ["Maloja", "Vicosoprano"], ["St. Moritz", "Maloja"], ["Tiefencastel", "Albula", "Samedan"],
	["St. Moritz", "Samedan", "Zuoz", "Zernez", "Scuol"], ["Samedan", "Pontresina", "Bernina", "Poschiavo"], ["Zernez", "Ofen", "Müstair"],
	["Maienfeld", "Klosters", "Wolfgang", "Davos", "Flüela", "Zernez"], ["Näfels", "Glarus", "Klausen", "Altdorf"], ["Schwyz", "Muotathal", "Pragel", "Glarus"],
	["Spiez", "Frutigen", "Gemmi", "Leuk"], ["Spiez", "Zweisimmen", "Saanenmöser", "Saanen", "Greyerz", "Bulle", "Freiburg"], ["Bulle", "Vevey"],
	["Basel", "Laufen", "Delsberg", "Moutier", "Pierre Pertuis", "Biel"], ["Delsberg", "Pruntrut"], ["Rapperswil", "Ricken", "Wattwil", "Lichtensteig", "Wil"], ["Wattwil", "Wildhaus", "Werdenberg"],
	["Einsiedeln", "Schwyz"], ["Hurden", "Einsiedeln"], ["Visp", "Zermatt"], ["Thun", "Unterseen"], ["Meiringen", "Brienz", "Interlaken"], ["Interlaken", "Lauterbrunnen"], ["Interlaken", "Grindelwald"],
]
## Carriage roads of the 19th century, with their bends and bridges.
const CARRIAGE := Vector2(0.9, 3.0)
const CARRIAGE_ROADS: Array[Array] = [
	["Schwyz", "Brunnen", "Sisikon", "Flüelen", "Altdorf", "Andermatt", "Gotthard", "Airolo", "Faido", "Biasca", "Bellenz", "Ceneri", "Lugano", "Chiasso"],
	["Brig", "Simplon", "Domodossola"], ["Chur", "Thusis", "Splügen", "Splügenpass", "Chiavenna"], ["Splügen", "San Bernardino", "Bellenz"], ["Disentis", "Lukmanier", "Biasca"],
	["Chur", "Tiefencastel", "Julier", "St. Moritz", "Maloja", "Vicosoprano", "Chiavenna"], ["Tiefencastel", "Albula", "Samedan", "Zuoz", "Zernez", "Scuol"], ["Samedan", "Pontresina", "Bernina", "Poschiavo"],
	["Davos", "Flüela", "Zernez", "Ofen", "Müstair"], ["Brig", "Ernen", "Furka", "Andermatt", "Oberalp", "Disentis", "Ilanz", "Chur"], ["Meiringen", "Grimsel"], ["Glarus", "Klausen", "Altdorf"],
	["Luzern", "Hergiswil", "Alpnach", "Sarnen", "Brünig", "Meiringen"], ["Brünig", "Brienz", "Interlaken"], ["Saanen", "Pillon", "Aigle"], ["Bulle", "Jaun", "Zweisimmen"], ["Neuenburg", "Vue des Alpes", "La Chaux-de-Fonds"],
	["Laufen", "Passwang", "Balsthal"],
]
## Roads that came in our own time.
const LATE_ROADS: Array[Array] = [["Meiringen", "Susten", "Andermatt"], ["Airolo", "Nufenen", "Ernen"], ["Martigny", "Forclaz"], ["Müstair", "Umbrail"], ["Aigle", "Mosses", "Saanen"]]
const MOTORWAY := Vector2(0.55, 1.5)
const MOTORWAYS: Array[Array] = [
	["Genf", "Coppet", "Nyon", "Rolle", "Morges", "Lausanne", "Vevey", "Montreux", "Villeneuve", "Aigle", "Bex", "St-Maurice", "Martigny", "Sitten", "Siders"],
	["Morges", "Cossonay", "Yverdon", "Estavayer", "Payerne", "Avenches", "Murten", "Bern", "Burgdorf", "Langenthal", "Zofingen", "Lenzburg", "Baden", "Zürich", "Winterthur", "Wil", "St. Gallen", "Rorschach"],
	["Basel", "Liestal", "Sissach", "Olten", "Zofingen", "Sursee", "Sempach", "Luzern", "Hergiswil", "Stans", "Buochs", "Beckenried"],
	["Flüelen", "Altdorf", "Andermatt", "Gotthard", "Airolo", "Faido", "Biasca", "Bellenz", "Ceneri", "Lugano", "Mendrisio", "Chiasso", "Como"],
	["Zürich", "Wädenswil", "Lachen", "Weesen", "Walenstadt", "Sargans", "Bad Ragaz", "Chur", "Thusis", "Splügen", "San Bernardino", "Bellenz"],
	["Rheineck", "Altstätten", "Buchs", "Sargans"], ["Bern", "Freiburg", "Bulle", "Vevey"], ["Bern", "Thun", "Spiez", "Interlaken", "Brienz", "Brünig", "Sarnen", "Alpnach", "Stansstad"],
	["Zürich", "Cham", "Küssnacht", "Goldau", "Schwyz", "Brunnen"], ["Luzern", "Cham"], ["Yverdon", "Grandson", "Neuenburg", "Biel", "Solothurn", "Wiedlisbach"],
	["Winterthur", "Frauenfeld", "Kreuzlingen"], ["Winterthur", "Schaffhausen"],
]

## For a quick look: only this one of YEARS. Empty = all.
@export var only: StringName = &""

var _names: Dictionary[String, int] = {}
var _nodes := PackedVector2Array()
var _land: SwissLand


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(WayFinder.ARRIVALS, FileAccess.WRITE)
	file.store_string(JSON.stringify(arrivals(), "\t") + "\n")
	file.close()
	for time: StringName in YEARS:
		if only == &"" or only == time:
			WorldTime.use(YEARS[time])
			SwissLand.forget()
			_make(time)
	get_tree().quit()


## Where the road of each region arrives, and for those who come from certain places. ways_test.gd compares.
static func arrivals() -> Dictionary:
	var found: Dictionary = {}
	for region: Dictionary in Regions.all():
		var state: SceneState = (load(region.scene) as PackedScene).get_state()
		var ways: Dictionary = {}
		for i: int in state.get_node_property_count(0):
			var value: Variant = state.get_node_property_value(0, i)
			match state.get_node_property_name(0, i):
				&"arrival":
					ways[""] = [value.x, -value.y]
				&"arrivals":
					for from: StringName in value:
						ways[String(from)] = [value[from].x, -value[from].y]
		if not ways.is_empty():
			found[region.id] = ways
	return found


func _make(time: StringName) -> void:
	var began: int = Time.get_ticks_msec()
	_land = SwissLand.new()
	_set_nodes()
	var cheap: Dictionary[Vector2i, Vector2] = {}
	_add_roads(cheap, OLD_WAYS, OLD)
	if time != &"before":
		_add_roads(cheap, CARRIAGE_ROADS, CARRIAGE)
	if time == &"today":
		_add_roads(cheap, LATE_ROADS, CARRIAGE)
		_add_roads(cheap, MOTORWAYS, MOTORWAY)
	var pairs: Dictionary[Vector2i, bool] = {}
	var corners: PackedInt32Array = Geometry2D.triangulate_delaunay(_nodes)
	for i: int in corners.size():
		var a: int = corners[i]
		var b: int = corners[i + 1 if i % 3 < 2 else i - 2]
		pairs[Vector2i(mini(a, b), maxi(a, b))] = true
	pairs.merge(_as_true(cheap))
	var asked: Array[Vector2i] = pairs.keys()
	asked = asked.filter(func(pair: Vector2i) -> bool: return cheap.has(pair) or _nodes[pair.x].distance_to(_nodes[pair.y]) < 30000.0)
	var found: Array[Array] = []
	found.resize(asked.size())
	var task: int = WorkerThreadPool.add_group_task(func(i: int) -> void:
		found[i] = WaySearch.between(_land, _nodes[asked[i].x], _nodes[asked[i].y]), asked.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var ways: Array[Array] = []
	for bridge: Array in OVER_WATER:
		var a: int = _names[bridge[0]]
		var b: int = _names[bridge[1]]
		ways.append([Vector2i(mini(a, b), maxi(a, b)), _nodes[a].distance_to(_nodes[b]), PackedVector2Array([_nodes[mini(a, b)], _nodes[maxi(a, b)]]), true])
	for i: int in asked.size():
		if ways.slice(0, OVER_WATER.size()).any(func(way: Array) -> bool: return way[0] == asked[i]):
			continue
		if found[i].is_empty():
			if cheap.has(asked[i]):
				push_warning("No way for the road %s" % [_names.keys().filter(func(id: String) -> bool: return _names[id] in [asked[i].x, asked[i].y])])
			continue
		var cost: float = _road_cost(found[i][0], cheap[asked[i]]) if cheap.has(asked[i]) else float(found[i][1])
		ways.append([asked[i], cost, found[i][0], cheap.has(asked[i])])
	var kept: Array[Array] = _without_needless(ways)
	var net := WayNet.new()
	net.nodes = _nodes
	for way: Array in kept:
		net.ends.append(way[0].x)
		net.ends.append(way[0].y)
		net.costs.append(way[1])
		net.firsts.append(net.points.size())
		net.points.append_array(_simpler(way[2]))
	net.firsts.append(net.points.size())
	ResourceSaver.save(net, FOLDER + time + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d waypoints, %d ways of %d, %d points, %.0f s" % [time, _nodes.size(), kept.size(), asked.size(), net.points.size(), (Time.get_ticks_msec() - began) / 1000.0])


func _set_nodes() -> void:
	_nodes.clear()
	_names.clear()
	for place: Dictionary in (load("res://data/settlements.json") as JSON).data:
		if not _names.has(place.name):
			_add(place.name, Vector2(place.middle[0], place.middle[1]))
	for id: String in MORE_PLACES:
		_add(id, _dry_near(MORE_PLACES[id]))
	var towns: PackedVector2Array = _nodes.duplicate()
	for id: String in PASSES:
		var told := Vector2(PASSES[id][0], PASSES[id][1])
		var saddle: Vector2 = _saddle(told, PASSES[id][2])
		if saddle == Vector2.INF:
			push_warning("No saddle of %d m near %s, land there %d m" % [PASSES[id][2], id, roundi(_land.height_at(told.x, told.y))])
			saddle = told
		elif saddle.distance_to(told) > 1500.0:
			print("%s: saddle %d m from where it was told" % [id, roundi(saddle.distance_to(told))])
		_add(id, saddle)
	for region: Dictionary in Regions.all():
		if _nearest(region.middle) > 700.0:
			_add(region.id, _dry_near(region.middle))
	var from := Vector2(484000, 75000)
	for row: int in ceili(222000.0 / SPACING):
		for column: int in ceili(350000.0 / SPACING):
			var at: Vector2 = _lowest(from + Vector2(column + 0.5 * (row % 2), row) * SPACING)
			if at != Vector2.INF and _nearest(at) > NEAR and Array(towns).any(func(town: Vector2) -> bool: return town.distance_to(at) < ABROAD):
				_nodes.append(at)


func _add(id: String, at: Vector2) -> void:
	_names[id] = _nodes.size()
	_nodes.append(at)


func _nearest(at: Vector2) -> float:
	var least: float = INF
	for node: Vector2 in _nodes:
		least = minf(least, node.distance_to(at))
	return least


## The place near by where it rises on two sides and falls on the other two, as high as the pass is.
func _saddle(near: Vector2, high: float) -> Vector2:
	var best := Vector2.INF
	var least: float = INF
	for y: int in range(-30, 31):
		for x: int in range(-30, 31):
			var at: Vector2 = near + Vector2(x, y) * 100.0
			var here: float = _land.height_at(at.x, at.y)
			if absf(here - high) > 45.0:
				continue
			var turns: int = 0
			var was: bool = false
			for k: int in 17:
				var out: Vector2 = at + Vector2.from_angle(k * TAU / 16.0) * 500.0
				var above: bool = _land.height_at(out.x, out.y) > here
				turns += int(k > 0 and above != was)
				was = above
			var bad: float = at.distance_to(near) + absf(here - high) * 20.0
			if turns >= 4 and bad < least:
				least = bad
				best = at
	return best


func _dry_near(at: Vector2) -> Vector2:
	for ring: int in 30:
		for k: int in maxi(ring * 6, 1):
			var spot: Vector2 = at + Vector2.from_angle(k * TAU / maxi(ring * 6, 1)) * ring * 100.0
			if not _land.is_lake_roughly(spot.x, spot.y):
				return spot
	return at


func _lowest(near: Vector2) -> Vector2:
	var best := Vector2.INF
	var least: float = INF
	for y: int in range(-10, 11):
		for x: int in range(-10, 11):
			var at: Vector2 = near + Vector2(x, y) * 200.0
			var high: float = _land.height_at(at.x, at.y)
			if high < least and high > 150.0 and not _land.is_lake_roughly(at.x, at.y):
				least = high
				best = at
	return best


## The later kind of road takes the place of the earlier.
func _add_roads(cheap: Dictionary[Vector2i, Vector2], roads: Array[Array], cost: Vector2) -> void:
	for road: Array in roads:
		for i: int in range(1, road.size()):
			if not _names.has(road[i - 1]) or not _names.has(road[i]):
				push_error("Unknown stop: %s or %s" % [road[i - 1], road[i]])
				continue
			var a: int = _names[road[i - 1]]
			var b: int = _names[road[i]]
			var pair := Vector2i(mini(a, b), maxi(a, b))
			cheap[pair] = cost


func _road_cost(line: PackedVector2Array, kind: Vector2) -> float:
	var cost: float = 0.0
	for i: int in range(1, line.size()):
		cost += line[i].distance_to(line[i - 1]) * kind.x + absf(_land.height_at(line[i].x, line[i].y) - _land.height_at(line[i - 1].x, line[i - 1].y)) * kind.y
	return cost


static func _as_true(of: Dictionary[Vector2i, Vector2]) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	for pair: Vector2i in of:
		found[pair] = true
	return found


## Ways that nobody would take, for there is one as good over other waypoints. The dearest go first; roads stay.
func _without_needless(ways: Array[Array]) -> Array[Array]:
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var graph := WayFinder.Graph.new()
	for i: int in _nodes.size():
		graph.add_point(i, _nodes[i])
	for i: int in ways.size():
		graph.join(ways[i][0].x, ways[i][0].y, _nodes.size() + i, ways[i][1])
	var kept: Array[Array] = []
	for i: int in ways.size():
		var way: Array = ways[i]
		if not way[3]:
			graph.set_point_disabled(_nodes.size() + i)
			var stops: PackedInt64Array = graph.get_id_path(way[0].x, way[0].y)
			if stops.size() > 2 and graph.cost_of(stops) <= float(way[1]) * NO_BETTER:
				continue
			graph.set_point_disabled(_nodes.size() + i, false)
		kept.append(way)
	return kept


## Rounds the steps of the squares off, then leaves out every point the line passes near enough anyway.
static func _simpler(line: PackedVector2Array) -> PackedVector2Array:
	for turn: int in 2:
		var next: PackedVector2Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			next[i] = line[i - 1] * 0.25 + line[i] * 0.5 + line[i + 1] * 0.25
		line = next
	var keep := PackedByteArray()
	keep.resize(line.size())
	keep[0] = 1
	keep[-1] = 1
	var open: Array[Vector2i] = [Vector2i(0, line.size() - 1)]
	while not open.is_empty():
		var part: Vector2i = open.pop_back()
		var most: float = TRUE_TO
		var split: int = -1
		for i: int in range(part.x + 1, part.y):
			var off: float = line[i].distance_to(Geometry2D.get_closest_point_to_segment(line[i], line[part.x], line[part.y]))
			if off > most:
				most = off
				split = i
		if split >= 0:
			keep[split] = 1
			open.append(Vector2i(part.x, split))
			open.append(Vector2i(split, part.y))
	var found := PackedVector2Array()
	for i: int in line.size():
		if keep[i] == 1:
			# Whoever looks for the nearest point needs some on long straight pieces too.
			if not found.is_empty():
				var last: Vector2 = found[-1]
				var parts: int = ceili(last.distance_to(line[i]) / 900.0)
				for k: int in range(1, parts):
					found.append(last.lerp(line[i], float(k) / parts).round())
			found.append(line[i].round())
	return found
