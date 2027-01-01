extends Node
## Open tools/dry_test.tscn and press F6, also with --headless: goes to every place and looks for
## trees, bushes, houses and hay that stand in water. Reeds, boats, piles and boulders may.

## Only these places; empty = all of `part`.
@export var only: Array[StringName] = []
## Which share of all places: dry_test_2 and _3 do the others, at the same time if you like.
@export var part: int = 0
@export var parts: int = 3
## Plants lower than this may have wet feet, metres.
@export var small: float = 0.9
## Water so deep still counts as dry, metres.
@export var wet_from: float = 0.15
## Beyond the square of a place the shore is known to so many metres.
@export var outside: float = 1.0
@export var show_first: int = 4

## Bridges, mills and towers of the river: they are meant to stand there.
const IN_WATER: Array[String] = ["bridge", "Bridge", "Mill", "WaterTower", "Quay", "Harbour", "Boat"]

var _failures: int = 0
var _shape: TerrainShape
var _counted: int = 0
var _all: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Season.use(&"summer")
	var places: Array[StringName] = only
	if places.is_empty():
		var all: Array[StringName] = _all_places()
		for i: int in range(part, all.size(), parts):
			places.append(all[i])
	for id: StringName in places:
		await _look_at(id)
	_check(_all > 100, "%d plants and houses were asked" % _all)
	print("dry test: %d failure(s)" % _failures)
	get_tree().quit(mini(_failures, 1))


func _all_places() -> Array[StringName]:
	var found: Array[StringName] = [&"valley", &"lab_shore", &"lab_gorge", &"lab_meadow"]
	for region: Dictionary in Regions.all():
		if region.has("scene"):
			found.append(StringName(region.id))
	return found


func _look_at(id: StringName) -> void:
	var region: Dictionary = Regions.find(id)
	var year: int = WorldTime.year
	if not region.is_empty() and not WorldTime.holds(region):
		year = int(region.get("from", region.get("to", year)))
	Journey.flies = false
	Journey.travel(id, year)
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	_shape = TerrainShape.shared()
	_counted = 0
	var wet: Dictionary[String, PackedVector2Array] = {}
	for found: Node in get_tree().current_scene.find_children("*", "MultiMeshInstance3D", true, false):
		_check_plants(found as MultiMeshInstance3D, wet)
	for house: Array in _shape.footprints():
		_counted += 1
		if _depth(house[0]) > wet_from:
			_note(wet, "house", house[0])
	var worst: String = ""
	for kind: String in wet:
		worst += "\n      %d of %s, at %s" % [wet[kind].size(), kind, str(wet[kind].slice(0, show_first))]
	_all += _counted
	# Several years share the land of one place.
	_check(String(TerrainShape.place).get_slice("_", 0) == String(id).get_slice("_", 0) and wet.is_empty(), "%s: none of %d plants and houses stands in water%s" % [id, _counted, worst])


func _check_plants(many: MultiMeshInstance3D, wet: Dictionary[String, PackedVector2Array]) -> void:
	var paint := many.material_override as ShaderMaterial
	if many.multimesh == null or many.multimesh.mesh == null or paint == null or paint.shader != TreeKinds.material().shader:
		return
	var box: AABB = many.multimesh.mesh.get_aabb()
	var numbers: PackedFloat32Array = many.multimesh.buffer
	if numbers.is_empty():
		return
	@warning_ignore("integer_division")
	var step: int = numbers.size() / maxi(many.multimesh.instance_count, 1)
	for i: int in many.multimesh.instance_count:
		var k: int = i * step
		var high: float = Vector3(numbers[k + 1], numbers[k + 5], numbers[k + 9]).length() * box.end.y
		if high < small:
			continue
		_counted += 1
		var foot: Vector3 = many.global_transform * Vector3(numbers[k + 3], numbers[k + 7], numbers[k + 11])
		var at := Vector2(foot.x, foot.z)
		if _depth(at) > wet_from:
			_note(wet, "%s, %.0f m high" % [many.get_parent().get_path().get_concatenated_names().right(48), high], at)


func _note(wet: Dictionary[String, PackedVector2Array], kind: String, at: Vector2) -> void:
	if IN_WATER.any(func(part_of: String) -> bool: return kind.contains(part_of)):
		return
	if not wet.has(kind):
		wet[kind] = PackedVector2Array()
	wet[kind].append(at.round())


## How deep the water is in which this spot lies, metres; beyond the square 1 on every lake.
func _depth(at: Vector2) -> float:
	if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF:
		return _shape.water_level_at(at.x, at.y) - _shape.height_at(at.x, at.y)
	return 1.0 if _shape.is_open_water(at.x, at.y, -outside) else 0.0


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
