class_name RunLog
extends RefCounted
## What is remembered of one run down a course: the times at the splits and
## where the skier was, ten times a second. The best one is kept as a ghost.

const FOLDER: String = "user://ski_runs/"
## Raise when the numbers below change; older files are then left alone.
const VERSION: int = 2
const APART: float = 0.1
## x, y, z, yaw, lean, tuck.
const NUMBERS: int = 6

var seconds: float = INF
## Gates missed; 0 = a clean run, which always counts more.
var missed: int = 0
var splits := PackedFloat32Array()
var track := PackedFloat32Array()


func clear() -> void:
	seconds = INF
	missed = 0
	splits.clear()
	track.clear()


## Call every frame while the clock runs; writes when it is time.
func write(now: float, at: Vector3, yaw: float, lean: float, tuck: float) -> void:
	while count() * APART <= now:
		track.append_array([at.x, at.y, at.z, yaw, lean, tuck])


func count() -> int:
	@warning_ignore("integer_division")
	return track.size() / NUMBERS


## The six numbers at a time, softly between two notes. Empty after the end.
func read(now: float) -> PackedFloat32Array:
	var i: int = int(now / APART)
	if now < 0.0 or i + 1 >= count():
		return PackedFloat32Array()
	var share: float = now / APART - i
	var found := PackedFloat32Array()
	for k: int in NUMBERS:
		var a: float = track[i * NUMBERS + k]
		var b: float = track[(i + 1) * NUMBERS + k]
		found.append(lerp_angle(a, b, share) if k == 3 else lerpf(a, b, share))
	return found


func keep(id: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(FOLDER + id + ".run", FileAccess.WRITE)
	if file != null:
		file.store_var([VERSION, seconds, splits, track, missed])


## Null when there is none, or one that cannot be read.
static func kept(id: String) -> RunLog:
	if not FileAccess.file_exists(FOLDER + id + ".run"):
		return null
	var file := FileAccess.open(FOLDER + id + ".run", FileAccess.READ)
	var data: Variant = file.get_var() if file != null else null
	# The first version kept clean runs only, without saying so.
	if data is Array and data.size() == 4 and data[0] is int and data[0] == 1:
		data = [VERSION, data[1], data[2], data[3], 0]
	if not data is Array or data.size() != 5 or not data[0] is int or data[0] != VERSION or not data[4] is int:
		return null
	if not data[1] is float or not data[2] is PackedFloat32Array or not data[3] is PackedFloat32Array:
		return null
	var found := RunLog.new()
	found.seconds = data[1]
	found.splits = data[2]
	found.track = data[3]
	found.missed = data[4]
	return found
