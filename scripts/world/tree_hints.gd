class_name TreeHints
extends RefCounted
## Where the trees of a modelled place stand, for whoever has never been there: made by tools/make_tree_hints.tscn and
## part of the game, so that the trees one sees from outside are right the first time too. Only a hint: as soon as the
## place has been built once on a computer, its own plan counts, see PlaceTrees. Nothing breaks when a file is old.

const FOLDER: String = "res://data/land/trees/"
## Places are kept to so many metres, sizes to a hundredth, turns to a 256th of a circle.
const STEP: float = 0.05
const BYTES: int = 7


static func path_of(place: StringName) -> String:
	return FOLDER + place + ".land"


## plan: cell of the forest -> kind -> places, as forest.gd makes it.
static func save(place: StringName, plan: Dictionary) -> void:
	var kinds: Dictionary[String, StreamPeerBuffer] = {}
	for cell: Vector2i in plan:
		for kind: String in plan[cell]:
			var into: StreamPeerBuffer = kinds.get_or_add(kind, StreamPeerBuffer.new())
			for one: Transform3D in plan[cell][kind]:
				var size: Vector3 = one.basis.get_scale()
				into.put_16(roundi(one.origin.x / STEP))
				into.put_16(roundi(one.origin.z / STEP))
				into.put_u8(posmod(roundi(one.basis.get_euler().y / TAU * 256.0), 256))
				into.put_u8(clampi(roundi(size.x * 100.0), 1, 255))
				into.put_u8(clampi(roundi(size.y * 100.0), 1, 255))
	var bytes: Dictionary[String, PackedByteArray] = {}
	for kind: String in kinds:
		bytes[kind] = kinds[kind].data_array
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open_compressed(path_of(place), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(bytes)


## A plan as forest.gd makes it, in one cell and at height 0; empty = nothing is known.
static func read(place: StringName) -> Dictionary:
	var file := FileAccess.open_compressed(path_of(place), FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(path_of(place)) else null
	if file == null:
		return {}
	var kinds: Dictionary = {}
	var found: Dictionary = file.get_var()
	for kind: String in found:
		var bytes: PackedByteArray = found[kind]
		var places: Array[Transform3D] = []
		for at: int in range(0, bytes.size(), BYTES):
			var turn := Basis(Vector3.UP, bytes[at + 4] / 256.0 * TAU)
			var size := Vector3(bytes[at + 5], bytes[at + 6], bytes[at + 5]) * 0.01
			places.append(Transform3D(turn * Basis.from_scale(size), Vector3(bytes.decode_s16(at) * STEP, 0.0, bytes.decode_s16(at + 2) * STEP)))
		kinds[kind] = places
	return {Vector2i.ZERO: kinds}
