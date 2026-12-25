extends Node
## Open tools/land_store_test.tscn and press F6, or run it with --headless.
## Land from the disk must be exactly the calculated land, in every place.

@export var places: Array[StringName] = [&"entlebuch_1478", &"goldau_1478", &"goldau_1807", &"rigi", &"lucerne_1478"]

var _failures: int = 0


func _ready() -> void:
	for id: StringName in places:
		LandStore.enabled = false
		var fresh: Array = _build(id)
		LandStore.enabled = true
		_build(id)
		var kept: Array = _build(id)
		_check("%s is the same from the disk" % id, fresh.slice(0, 5) == kept.slice(0, 5), "%d ms calculated, %d ms from the disk" % [fresh[5], kept[5]])
	WorldTime.use(1478)
	var one: LandStore = LandStore.open([&"rigi", 1478])
	var other: LandStore = LandStore.open([&"rigi", 1807])
	_check("another year is another file", one._path != other._path, "")
	print("land store test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _build(id: StringName) -> Array:
	var started: int = Time.get_ticks_msec()
	TerrainShape.use(id)
	TerrainShape.forget()
	var shape: TerrainShape = TerrainShape.shared()
	return [shape.heights.duplicate(), shape.forest_texture.get_image().get_data(), shape.water_texture.get_image().get_data(), shape.trodden_image.get_data(), shape.banks.duplicate(),
		Time.get_ticks_msec() - started]


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
