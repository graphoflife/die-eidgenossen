class_name LandStore
extends RefCounted
## Keeps the calculated land on disk (user://land), so that the same place opens
## fast the next time. The name of a file is made from everything the land
## depends on: place, year, spot, scripts and data. When one of them changes,
## the land is calculated again; old files go by themselves.

## Off = always calculate.
static var enabled: bool = true
## So many places are kept, the most recently built ones.
const KEEP: int = 60
const FOLDER: String = "user://land"
## These folders of scripts never change the shape of the land.
const NOT_THE_LAND: Array[String] = ["audio", "hands", "lab", "landscapes", "life", "listening", "music", "play", "player", "rest", "skills", "title", "travel", "ui", "weather"]
## Nor do these data files, nor anything with "_lines" in its name.
const NOT_LAND_DATA: Array[String] = ["animals.json", "instruments.json", "tunes.json"]

## What had to be calculated because it was not kept, for tools: [name, milliseconds].
static var times: Array[Array] = []
static var _sources: String = ""
static var _lock := Mutex.new()

## True when everything asked for so far came from the disk.
var was_kept: bool = false
var _path: String = ""
var _about: String = ""
var _parts: Dictionary = {}


static func open(about: Array) -> LandStore:
	var store := LandStore.new()
	store._about = str(about[0])
	if not enabled:
		return store
	_lock.lock()
	if _sources == "":
		_sources = _read_sources()
	_lock.unlock()
	store._path = "%s/%s.land" % [FOLDER, (str(about) + _sources).md5_text()]
	var file := FileAccess.open_compressed(store._path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(store._path) else null
	if file != null:
		var found: Variant = file.get_var()
		if found is Dictionary:
			store._parts = found
			store.was_kept = true
	return store


## The stored value of this name, or the calculated one.
func recall(part: StringName, calculate: Callable) -> Variant:
	if not _parts.has(part):
		var began: int = Time.get_ticks_msec()
		_parts[part] = calculate.call()
		times.append(["%s: %s" % [_about, part], Time.get_ticks_msec() - began])
		was_kept = false
	var value: Variant = _parts[part]
	# The land goes on working on it, the stored one stays as it was.
	return value.duplicate()


## Pictures are kept as [width, height, format, bytes].
func recall_image(part: StringName, calculate: Callable) -> Image:
	var kept: Array = recall(part, func() -> Array:
		var image: Image = calculate.call()
		return [image.get_width(), image.get_height(), image.get_format(), image.get_data()])
	return Image.create_from_data(kept[0], kept[1], false, kept[2], kept[3])


func close() -> void:
	if _path == "" or was_kept:
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# First under another name: a second game may be reading right now.
	var unfinished: String = "%s.%d" % [_path, OS.get_process_id()]
	var file := FileAccess.open_compressed(unfinished, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return
	file.store_var(_parts)
	file.close()
	DirAccess.rename_absolute(unfinished, _path)
	_throw_old_away()


static func _throw_old_away() -> void:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".land"):
			files.append("%s/%s" % [FOLDER, file])
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	for file: String in files.slice(KEEP):
		DirAccess.remove_absolute(file)


## In an exported game the scripts cannot be read, but they only change together
## with the game itself.
static func _read_sources() -> String:
	if not OS.has_feature("editor"):
		var game: String = OS.get_executable_path()
		var pack: String = game.get_basename() + ".pck"
		return "%s %d %d" % [Engine.get_version_info().string, FileAccess.get_modified_time(game), FileAccess.get_modified_time(pack) if FileAccess.file_exists(pack) else 0]
	var lines := PackedStringArray([Engine.get_version_info().string])
	for folder: String in DirAccess.get_directories_at("res://scripts"):
		if not folder in NOT_THE_LAND:
			_read_folder("res://scripts/" + folder, lines)
	# The lab itself is no land, but its platforms are.
	_read_folder("res://scripts/lab/platforms", lines)
	_read_folder("res://data", lines)
	return "\n".join(lines).md5_text()


static func _read_folder(folder: String, lines: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(folder):
		var path: String = "%s/%s" % [folder, file]
		if file.ends_with(".gd") or (file.ends_with(".json") and not file.contains("_lines") and not file in NOT_LAND_DATA):
			lines.append(path + FileAccess.get_md5(path))
		elif file.ends_with(".png") or file.ends_with(".webp") or file.ends_with(".res") or file.ends_with(".land"):
			lines.append("%s %d %d" % [path, FileAccess.get_modified_time(path), FileAccess.get_size(path)])
	for inner: String in DirAccess.get_directories_at(folder):
		# The hints are made from the forests, not the other way round.
		if inner != "dialogue" and folder + "/" + inner + "/" != TreeHints.FOLDER:
			_read_folder("%s/%s" % [folder, inner], lines)
