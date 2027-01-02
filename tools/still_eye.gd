class_name StillEye
extends Camera3D
## Finds what changes in the background without anybody moving: an eye that stands still for a few seconds
## while the player goes on. What changes in its pictures then comes from loading, never from the motion.
## Hang it below a test that drives (walk_on_test); needs a window. At the end it tells the largest changes
## between two neighbouring pictures and within a second, by distance, and what the land was told just then.

@export var into: String = "res://.godot/still_eye"
## Metres above the player.
@export var above: float = 25.0
@export var hold_seconds: float = 4.0
## Where it looks, degrees from the way of the player, one after the other.
@export var turns: Array[float] = [0.0, 90.0, 180.0, -90.0]
## So many of the largest changes are told for each distance.
@export var told: int = 6
## Between two neighbouring pictures no loading may change a block farther away than 1 km by more, 0-255.
@export var most: float = 1.0
## From this stand on no height tile comes any more, to prove what the tiles do; -1 = never.
@export var holds_tiles_from: int = -1
## Pictures after each step aside that do not count.
@export var settles: int = 4

const WIDE: int = 160
const HIGH: int = 90
const BLOCK: int = 5
const COLUMNS: int = 32
const ROWS: int = 18
const FAR_END: float = 40000.0
const BANDS: Array[String] = ["0-1 km", "1-3 km", "3-8 km", "over 8 km", "sky"]
const BAND_ENDS: Array[float] = [1000.0, 3000.0, 8000.0, FAR_END]
const NEVER := Vector2(INF, INF)
## Told in every picture on a journey; they are positions, not looks.
const QUIET: Array[StringName] = [&"fine_net", &"net_middle"]

class Hold:
	var name: String
	var bands := PackedByteArray()
	var pictures: Array[PackedByteArray] = []
	var seconds := PackedFloat32Array()
	var events: Array[String] = []

var _holds: Array[Hold] = []
var _now: Hold
var _age: float = 0.0
var _skip: int = 0
## Where the eye stands in the country, and how high in the world.
var _spot := NEVER
var _height: float = 0.0
var _yaw: float = 0.0
var _before: Dictionary[StringName, Variant] = {}
var _names: Array[StringName] = []
var _land: FarLand
var _doing: String = ""
var _last_at := Vector2.ZERO
var _last_us: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	process_priority = 100
	fov = 60.0
	far = 60000.0
	near = 0.3
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(into))
	RenderingServer.frame_post_draw.connect(_picture)


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var who := get_tree().get_first_node_in_group(&"player") as Player
	var shape: TrueShape = Journey.stream.land_now() if Journey.stream != null else null
	if who == null or shape == null or Journey.is_busy() or who.velocity.length() < 3.0:
		_now = null
		return
	DayClock.running = false
	_age += delta
	var at: Vector2 = shape.to_swiss(who.global_position.x, who.global_position.z)
	if _now == null or _age > hold_seconds:
		_step_on(who, at, shape)
	_last_at = at
	var here: Vector2 = shape.from_swiss(_spot)
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(here.x, _height, here.y))
	if not is_current():
		make_current()


func _step_on(who: Player, at: Vector2, shape: TrueShape) -> void:
	if _now != null:
		_save("last")
	_age = 0.0
	_skip = settles
	_spot = at
	var ground: float = shape.height_at(who.global_position.x, who.global_position.z)
	_height = maxf(who.global_position.y, ground) + above
	_yaw = atan2(-who.velocity.x, -who.velocity.z) - deg_to_rad(turns[_holds.size() % turns.size()])
	_hide_what_moves()
	if holds_tiles_from >= 0 and _holds.size() >= holds_tiles_from and _land != null and _land.true_layers() != null:
		_land.true_layers().tasks_at_once = 0
	_now = Hold.new()
	_now.name = "%02d" % _holds.size()
	_now.bands = _bands(shape, Vector3(who.global_position.x, _height, who.global_position.z))
	_holds.append(_now)


## Birds, animals and the signs on the screen would count as changes.
func _hide_what_moves() -> void:
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for one: Node in get_tree().root.find_children("*", "Node3D", true, false):
		var script := one.get_script() as Script
		if script != null and (script.resource_path.contains("/life/") or script.resource_path.ends_with("_life.gd")):
			(one as Node3D).visible = false


## How far away the land is in each block of the picture: the rays of one column all run over the same line.
func _bands(shape: TrueShape, eye: Vector3) -> PackedByteArray:
	var found := PackedByteArray()
	found.resize(COLUMNS * ROWS)
	found.fill(BANDS.size() - 1)
	var up: float = tan(deg_to_rad(fov) * 0.5)
	for column: int in COLUMNS:
		var x: float = ((column + 0.5) / COLUMNS * 2.0 - 1.0) * up * WIDE / HIGH
		var way: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(x, 0.0, -1.0)
		var row: int = ROWS - 1
		var away: float = 30.0
		while away < FAR_END and row >= 0:
			var spot: Vector3 = eye + way.normalized() * away
			var rises: float = (shape.height_at(spot.x, spot.z) - away * away * TrueShape.DROP - eye.y) / away * way.length()
			while row >= 0 and (1.0 - (row + 0.5) / ROWS * 2.0) * up <= rises:
				found[row * COLUMNS + column] = BAND_ENDS.find_custom(func(end: float) -> bool: return away <= end)
				row -= 1
			away *= 1.07
	return found


func _picture() -> void:
	var said: String = _changes()
	if _now == null:
		return
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		return
	_skip -= 1
	if _skip == 0:
		_save("first")
	if _skip > 0:
		return
	image.resize(WIDE, HIGH, Image.INTERPOLATE_TRILINEAR)
	image.convert(Image.FORMAT_L8)
	_now.pictures.append(image.get_data())
	_now.seconds.append(_age)
	_now.events.append(said)


func _save(what: String) -> void:
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [into, _now.name, what], 0.9)


## What the material of the far land was told since the last picture, and what the stream does.
func _changes() -> String:
	var said: Array[String] = []
	var stream: WorldStream = Journey.stream
	if stream == null:
		return ""
	var land: FarLand = stream.land.far_land if stream.state != WorldStream.State.HOME and is_instance_valid(stream.land.far_land) else null
	if land == null and get_tree().current_scene != null:
		if is_instance_valid(_land) and _land.is_inside_tree():
			land = _land
		else:
			for one: Node in get_tree().current_scene.find_children("*", "FarLand", true, false):
				land = one as FarLand
	if land != _land:
		_land = land
		_before.clear()
		said.append("OTHER FAR LAND")
	var doing: String = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing]
	if doing != _doing:
		_doing = doing
		said.append(doing)
	if land == null:
		return ", ".join(said)
	var material: ShaderMaterial = land.material()
	if _names.is_empty() and material.shader != null:
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			_names.append(uniform.name)
	for id: StringName in _names:
		var value: Variant = material.get_shader_parameter(id)
		if typeof(value) == TYPE_OBJECT:
			value = (value as Object).get_instance_id() if is_instance_valid(value) else 0
		var old: Variant = _before.get(id)
		if _before.has(id) and typeof(old) == typeof(value) and old == value:
			continue
		if _before.has(id) and id not in QUIET:
			said.append(_tiles(old, value) if id == &"true_tiles" and old != null else "%s %s" % [id, value if value is float or value is Vector2 else ""])
		_before[id] = value
	return ", ".join(said)


static func _tiles(old: PackedVector4Array, new: PackedVector4Array) -> String:
	var said: Array[String] = []
	for i: int in new.size():
		var level: int = i / 9
		if old[i].x != new[i].x or old[i].y != new[i].y:
			said.append("tile of level %d %s" % [level, "REPLACES another" if old[i].z > 0.0 else "comes"])
		elif old[i].z != new[i].z:
			said.append("level %d fades %.2f" % [level, new[i].z])
	return "heights: " + "; ".join(said)


func _exit_tree() -> void:
	if not _holds.is_empty():
		_tell()


func _tell() -> void:
	var found: Array[Array] = []
	found.resize(_holds.size())
	var group: int = WorkerThreadPool.add_group_task(func(i: int) -> void: found[i] = _judge(_holds[i]), _holds.size())
	WorkerThreadPool.wait_for_group_task_completion(group)
	var count: int = 0
	for hold: Hold in _holds:
		count += hold.pictures.size()
	var worst: float = 0.0
	for rows: Array in found:
		for row: Array in rows:
			if row[0] == 0 and row[1] in [1, 2, 3] and row[6] != "":
				worst = maxf(worst, row[2])
	print("STILL EYE %s  nothing jumps farther away than 1 km while something loads: largest %.2f, allowed %.2f" % ["ok  " if worst <= most else "FAIL", worst, most])
	print("STILL EYE %d stands, %d pictures; changes are means over one block of the picture, 0-255" % [_holds.size(), count])
	for kind: int in 2:
		for band: int in BANDS.size():
			var all: Array[Array] = []
			for rows: Array in found:
				all.append_array(rows.filter(func(row: Array) -> bool: return row[0] == kind and row[1] == band))
			if all.is_empty():
				continue
			all.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
			print("STILL EYE %s, %s: usual %.2f, 99 of 100 below %.2f, largest %.2f" % [["neighbours", "within a second"][kind], BANDS[band], all[all.size() >> 1][2], all[all.size() / 100][2], all[0][2]])
			var shown: Dictionary[String, int] = {}
			for row: Array in all:
				if shown.size() >= told:
					break
				# One change shows in many pictures: only its largest is told.
				var key: String = "%s %d" % [row[3], int(row[4])]
				if not shown.has(key):
					shown[key] = 1
					print("      %6.2f (whole distance %.2f) stand %s at %.2f s: %s" % [row[2], row[5], row[3], row[4], (row[6] as String).left(420)])


## [0 neighbours, 1 within a second; band; largest change of a block; stand; second; mean change of the band; events]
static func _judge(hold: Hold) -> Array:
	var rows: Array = []
	var second: int = 0
	for i: int in range(1, hold.pictures.size()):
		rows.append_array(_compare(hold, i - 1, i, 0))
		while hold.seconds[i] - hold.seconds[second] > 1.0:
			second += 1
		if hold.seconds[i] > 1.0 and i % 6 == 0:
			rows.append_array(_compare(hold, second, i, 1))
	return rows


static func _compare(hold: Hold, a: int, b: int, kind: int) -> Array:
	var one: PackedByteArray = hold.pictures[a]
	var other: PackedByteArray = hold.pictures[b]
	var most := PackedFloat32Array([0, 0, 0, 0, 0])
	var sums := PackedFloat32Array([0, 0, 0, 0, 0])
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	for row: int in ROWS:
		for column: int in COLUMNS:
			var sum: int = 0
			for y: int in BLOCK:
				var from: int = (row * BLOCK + y) * WIDE + column * BLOCK
				for x: int in BLOCK:
					sum += absi(one[from + x] - other[from + x])
			var band: int = hold.bands[row * COLUMNS + column]
			var change: float = sum / float(BLOCK * BLOCK)
			most[band] = maxf(most[band], change)
			sums[band] += change
			counts[band] += 1
	var rows: Array = []
	var said: String = hold.events[b]
	if kind == 1:
		var all: Dictionary[String, bool] = {}
		for i: int in range(a + 1, b + 1):
			for part: String in hold.events[i].split(", ", false):
				all[part.get_slice(" ", 0) + (" " + part.get_slice(" ", 1) if part == part.to_upper() else "") if not part.begins_with("heights") else _kinds(part)] = true
		said = ", ".join(all.keys())
	for band: int in BANDS.size():
		if counts[band] >= 3:
			rows.append([kind, band, most[band], hold.name, hold.seconds[b], sums[band] / counts[band], said])
	return rows


## "heights: level 3 fades 0.52; ..." without the numbers of the fading.
static func _kinds(part: String) -> String:
	var kinds: Dictionary[String, bool] = {}
	for piece: String in part.trim_prefix("heights: ").split("; ", false):
		kinds[piece.get_slice(" fades", 0) + (" fades" if " fades" in piece else "")] = true
	return "heights: " + "; ".join(kinds.keys())
