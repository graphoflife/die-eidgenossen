extends Node
## Which parts of a place cost how much while it opens? Adds the children of the
## scene one after the other, in their order, and prints for each the time that
## passed and the time the main thread itself worked (fair on a busy laptop).

@export var region: StringName = &"lucerne_1478"
## true = as the very first time, without the land kept on disk.
@export var first_time: bool = false
## Print only parts above this, milliseconds.
@export var from_ms: float = 15.0

var _rows: Array[Array] = []


func _ready() -> void:
	LandStore.enabled = not first_time
	await get_tree().process_frame
	var t := _now()
	var packed: PackedScene = load(Journey.scene_of(region))
	_note("load scene file", t)
	t = _now()
	var place: Node = packed.instantiate()
	_note("instantiate", t)
	t = _now()
	TerrainShape.shared()
	_note("TerrainShape.shared()", t)
	# Everything out, then in again one by one.
	var parts: Array[Array] = []
	_take_out(place, place, parts)
	t = _now()
	for part: Array in parts:
		if (part[1] as Node).name in [&"Player"]:
			(part[0] as Node).add_child(part[1])
			part[2] = true
	add_child(place)
	_note("root + Player", t)
	for part: Array in parts:
		if part[2]:
			continue
		t = _now()
		(part[0] as Node).add_child(part[1])
		_note(String((part[1] as Node).name), t)
	for i: int in 12:
		t = _now()
		await get_tree().process_frame
		_note("frame %d after" % i, t)
	print("LOAD %s, %s" % [region, "first time" if first_time else "from the land store"])
	for row: Array in _rows:
		print("%-26s %8.0f ms %8.0f ms own" % row)
	get_tree().quit()


func _take_out(from: Node, root: Node, parts: Array[Array]) -> void:
	for child: Node in from.get_children():
		if child.name == &"World":
			_take_out(child, root, parts)
		else:
			child.owner = null
			from.remove_child(child)
			parts.append([from, child, false])


func _note(what: String, since: Vector2) -> void:
	var passed: Vector2 = _now() - since
	if passed.x > from_ms:
		_rows.append([what, passed.x, passed.y])


## Milliseconds: the clock, and the work of the main thread.
func _now() -> Vector2:
	return Vector2(Time.get_ticks_usec() / 1000.0, own_ms())


static func own_ms() -> float:
	var file := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
	return file.get_line().get_slice(" ", 0).to_float() / 1.0e6 if file != null else 0.0
