extends Node
## Open tools/plant_test_mountains.tscn or plant_test_valleys.tscn and press F6. Does every plant keep to its height,
## ground and season? Looks at Pilatus, Rigi, a valley, a lake shore and the old
## places. Prints what grows where. Also works with --headless.

## Swiss coordinates of the open places: meadows near Stans, shore of Lake Sempach.
@export var valley := Vector2(671500, 201000)
@export var shore := Vector2(656700, 221500)
## Two scenes share the work, so they can run at the same time.
@export var places: Array[String] = ["pilatus", "rigi", "valley", "shore", "entlebuch", "lucerne"]
## Every so many cells of each kind are planted.
@export var every_flower_cell: int = 23
@export var every_bush_cell: int = 11
## Plants of one group may stand a little above or below its middle, metres.
@export var group_reach: float = 9.0
## A place that must have a kind, and one that must not.
const EXPECTED: Dictionary = {
	"pilatus": [["edelweiss", "gentian_clusius", "mountain_avens", "alpine_aster", "auricula", "soldanella", "moss_campion", "alpine_rose_hairy", "mountain_pine"],
		["meadow_sage", "water_lily", "cow_parsley", "beech", "oak", "larch", "ramsons"]],
	"rigi": [["globeflower", "crocus", "soldanella", "gentian_koch", "bilberry", "spruce", "maple"], ["edelweiss", "alpine_poppy", "oak", "larch", "water_lily", "meadow_sage"]],
	"valley": [["dandelion", "buttercup", "cuckooflower", "beech", "ash"], ["edelweiss", "crocus", "gentian_koch", "alpine_rose_rusty", "alpine_rose_hairy", "mountain_pine", "larch", "soldanella"]],
	"shore": [["marsh_marigold", "water_lily", "willow", "alder"], ["edelweiss", "crocus", "gentian_koch", "alpine_rose_rusty", "mountain_pine", "larch"]],
	"entlebuch": [["dandelion", "marsh_marigold", "beech", "spruce"], ["edelweiss", "larch"]],
	"lucerne": [["dandelion", "beech"], ["edelweiss", "alpine_poppy", "gentian_koch", "larch", "mountain_pine"]],
}

var _failures: int = 0


func _ready() -> void:
	_test_table()
	_test_seasons()
	for id: String in places:
		if id == "valley" or id == "shore":
			OpenShape.choose(valley if id == "valley" else shore)
			TerrainShape.use(&"open")
		else:
			TerrainShape.use(StringName(id))
		_test_place(id)
	print("plant test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_table() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PlantBook.FILE))
	var bad: Array[String] = []
	for line: Dictionary in file.species:
		var whole: bool = line.has_all(["id", "de", "latin", "low", "high", "places", "rock", "light", "leaf", "flower", "common", "origin", "source"])
		if not whole or line.low >= line.high or not String(line.source).begins_with("https://") or (line.places as Array).any(func(it: String) -> bool: return not PlantBook.PLACE_NAMES.has(it)):
			bad.append(line.get("id", "?"))
		if line.origin == "later" and int(line.get("since", 0)) < 1492:
			bad.append(line.id)
	_check("the table is whole", bad.is_empty(), ", ".join(bad))
	var later: Array[String] = []
	for tree: PlantBook.Species in PlantBook.trees(1478):
		if tree.since > 1478:
			later.append(tree.id)
	_check("no tree of later times in 1478", later.is_empty(), ", ".join(later))


func _test_seasons() -> void:
	var crocus: PlantBook.Species = PlantBook.of(&"crocus")
	_check("crocus in spring, not in autumn", crocus.year_at(1700).x > 0.7 and crocus.year_at(1700).z == 0.0, str(crocus.year_at(1700)))
	var edelweiss: PlantBook.Species = PlantBook.of(&"edelweiss")
	_check("edelweiss in summer only", edelweiss.year_at(2100).y > 0.5 and edelweiss.year_at(2100).x == 0.0 and edelweiss.year_at(2100).w == 0.0, str(edelweiss.year_at(2100)))
	var gentian: PlantBook.Species = PlantBook.of(&"gentian_clusius")
	_check("flowers open later higher up", gentian.year_at(1000).x > gentian.year_at(2300).x, "%s below, %s above" % [gentian.year_at(1000), gentian.year_at(2300)])
	for species: PlantBook.Species in PlantBook.all():
		if species.flower != Vector2.ZERO and species.year_at((species.low + species.high) * 0.5).w > 0.0:
			_check("%s does not flower in winter" % species.id, false, "")


func _test_place(id: String) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	RockField.shared()
	var seen: Dictionary[StringName, int] = {}
	var wrong: Dictionary[StringName, String] = {}
	var flowers: PlantCells = (load("res://scripts/world/flowers.gd") as GDScript).new()
	add_child(flowers)
	var flower_ids: Array[StringName] = []
	for kind: Dictionary in flowers.KINDS:
		flower_ids.append(kind.species)
	_count(flowers, flower_ids, every_flower_cell, shape, seen, wrong)
	flowers.free()
	var leaves: Image = Image.create_empty(128, 128, false, Image.FORMAT_L8)
	leaves.fill(Color(0.3, 0, 0))
	var undergrowth := Undergrowth.new(leaves)
	add_child(undergrowth)
	_count(undergrowth, Undergrowth.SPECIES, every_bush_cell, shape, seen, wrong)
	undergrowth.free()
	_count_trees(shape, seen, wrong)
	print("--    %s: %s" % [id, " ".join(seen.keys().map(func(it: StringName) -> String: return "%s %d" % [it, seen[it]]))])
	_check("%s: every plant at its height and on its ground" % id, wrong.is_empty(), str(wrong) if not wrong.is_empty() else "%d kinds" % seen.size())
	for kind: String in EXPECTED[id][0]:
		_check("%s has %s" % [id, kind], seen.has(StringName(kind)), "")
	for kind: String in EXPECTED[id][1]:
		_check("%s has no %s" % [id, kind], not seen.has(StringName(kind)), "")


func _count(plants: PlantCells, ids: Array[StringName], every: int, shape: TerrainShape, seen: Dictionary[StringName, int], wrong: Dictionary[StringName, String]) -> void:
	var found: Array[Array] = plants._found
	@warning_ignore("integer_division")
	var count: int = found.size() / every
	var task: int = WorkerThreadPool.add_group_task(func(i: int) -> void: plants._plan(i * every), count)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in count:
		for kind: int in ids.size():
			if ids[kind] == &"":
				continue
			var species: PlantBook.Species = PlantBook.of(ids[kind])
			var places: Array[Transform3D] = found[i * every][kind][0]
			if places.is_empty():
				continue
			seen[species.id] = seen.get(species.id, 0) + places.size()
			for place: Transform3D in places:
				var sea: float = shape.sea_height(place.origin.y)
				var slack: float = group_reach * (shape.sea_height(1.0) - shape.sea_height(0.0))
				if sea < species.low - slack or sea > species.high + slack:
					wrong[species.id] = "%d m" % sea
				var wet: bool = shape.water_depth_at(place.origin.x, place.origin.z) > 0.3
				if wet != bool(species.places & PlantBook.WATER):
					wrong[species.id] = "wet or dry"
			if ids[kind] == &"edelweiss":
				print("      edelweiss at %s, %d m" % [places[0].origin.round(), shape.sea_height(places[0].origin.y)])


func _count_trees(shape: TerrainShape, seen: Dictionary[StringName, int], wrong: Dictionary[StringName, String]) -> void:
	var forest: Node3D = (load("res://scripts/world/forest.gd") as GDScript).new()
	forest.set("_shape", shape)
	forest.set("_trees", PlantBook.trees(1478))
	for z: int in range(-500, 501, 11):
		for x: int in range(-500, 501, 11):
			var y: float = shape.height_at(x, z)
			var density: float = shape.forest_at(x, z, y)
			var by_water: bool = shape.is_wet(x, z, 1.5) and not shape.is_wet(x, z, 0.5)
			if density < 0.3 and not by_water:
				continue
			var kind: String = forest.call("_choose_kind", Vector3(x, y, z), density, by_water, false)
			if kind == "":
				continue
			var species: PlantBook.Species = PlantBook.of(&"spruce" if kind == "forest_spruce" else StringName(kind))
			seen[species.id] = seen.get(species.id, 0) + 1
			if species.at_height(shape.sea_height(y)) <= 0.0:
				wrong[species.id] = "%d m" % shape.sea_height(y)
	forest.free()


func _check(what: String, good: bool, details: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, details])
