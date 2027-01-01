class_name GaitTable
extends RefCounted
## Walking and running of the Universal Animation Library, as joint turns over one stride.
## tools/convert_movements.py writes the table; where it comes from: docs/ASSETS.md.
## share: 0-1 of the stride, 0 = the left heel lands. The right side is half a stride later.

const FILE: String = "res://data/movements.json"
## Places in a row of the body: hip joints aside and over the ground, turns of hips and chest.
enum {SIDE, HIGH, HIP_YAW, HIP_ROLL, HIP_PITCH, CHEST_YAW, CHEST_ROLL, CHEST_PITCH}

static var _walk: GaitTable
static var _run: GaitTable

## Share of the stride a foot is down in this movement.
var stance: float
var body_rows: Array[PackedFloat32Array] = []
## Hip, knee, ankle; and of the arm: swing, away, inward, elbow.
var leg_rows: Array[Vector3] = []
var arm_rows: Array[Vector4] = []


## standing: share of the stride our foot is down; run: 0 = walking, 1 = running.
static func body(share: float, standing: float, run: float) -> PackedFloat32Array:
	_load()
	# Two equal halves: in each of them one foot lands and leaves.
	var half: float = 0.0 if share < 0.5 else 0.5
	var walking: PackedFloat32Array = _read(_walk.body_rows, share)
	return _mixed(walking, _read(_run.body_rows, half + _place(share - half, standing, _run.stance, 0.5)) if run > 0.0 else walking, run)


## Hip, knee and ankle. Asked many times a picture, so without any lists.
static func leg(share: float, standing: float, run: float) -> Vector3:
	_load()
	var walking: Vector3 = _walk._leg_at(_place(share, standing, _walk.stance, 1.0))
	return walking.lerp(_run._leg_at(_place(share, standing, _run.stance, 1.0)), run) if run > 0.0 else walking


## Swing, away, inward and elbow.
static func arm(share: float, standing: float, run: float) -> Vector4:
	_load()
	var walking: Vector4 = _walk._arm_at(_place(share, standing, _walk.stance, 1.0))
	return walking.lerp(_run._arm_at(_place(share, standing, _run.stance, 1.0)), run) if run > 0.0 else walking


func _leg_at(share: float) -> Vector3:
	var count: int = leg_rows.size()
	var at: float = fposmod(share, 1.0) * count
	var i: int = int(at) % count
	return leg_rows[i].cubic_interpolate(leg_rows[(i + 1) % count], leg_rows[i - 1], leg_rows[(i + 2) % count], at - floorf(at))


func _arm_at(share: float) -> Vector4:
	var count: int = arm_rows.size()
	var at: float = fposmod(share, 1.0) * count
	var i: int = int(at) % count
	return arm_rows[i].cubic_interpolate(arm_rows[(i + 1) % count], arm_rows[i - 1], arm_rows[(i + 2) % count], at - floorf(at))


static func _load() -> void:
	if _walk != null:
		return
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	_walk = GaitTable.new(file["walk"])
	_run = GaitTable.new(file["run"])


func _init(movement: Dictionary) -> void:
	stance = movement["stance"]
	for row: Array in movement["body"]:
		body_rows.append(PackedFloat32Array(row))
	for row: Array in movement["limbs"]:
		leg_rows.append(Vector3(row[0], row[1], row[2]))
		arm_rows.append(Vector4(row[3], row[4], row[5], row[6]))


## Our foot may be down longer or shorter than theirs: the moment it lands and leaves fits.
static func _place(share: float, standing: float, own: float, whole: float) -> float:
	return share / standing * own if share < standing else own + (share - standing) / (whole - standing) * (whole - own)


static func _read(rows: Array[PackedFloat32Array], share: float) -> PackedFloat32Array:
	var count: int = rows.size()
	var at: float = fposmod(share, 1.0) * count
	var i: int = int(at) % count
	var t: float = at - floorf(at)
	var before: PackedFloat32Array = rows[(i + count - 1) % count]
	var from: PackedFloat32Array = rows[i]
	var to: PackedFloat32Array = rows[(i + 1) % count]
	var after: PackedFloat32Array = rows[(i + 2) % count]
	var row := PackedFloat32Array()
	for k: int in from.size():
		row.append(cubic_interpolate(from[k], to[k], before[k], after[k], t))
	return row


static func _mixed(a: PackedFloat32Array, b: PackedFloat32Array, share: float) -> PackedFloat32Array:
	if share <= 0.0:
		return a
	for k: int in a.size():
		a[k] = lerpf(a[k], b[k], share)
	return a
