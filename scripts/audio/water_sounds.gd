class_name WaterSounds
extends Node3D
## River, brook, lake shore, the trough in the hamlet and the mills of Lucerne,
## each from the place nearest to the listener.

const PAUSE: float = 0.35
const SHORE_RADII: Array[float] = [2.0, 6.0, 12.0, 22.0, 36.0]
const MILLS := Vector3(-270.0, 5.4, -9.0)

## However close one stands, water gets no louder than this.
const LOUDEST_DB: float = -4.0

var volume: float = 1.0

## Also read by tools/walk_test.gd.
var river: AudioStreamPlayer3D

var _brook: AudioStreamPlayer3D
var _lake: AudioStreamPlayer3D
var _wait: float = 0.0
var _river_share: float = 0.0
var _lake_share: float = 0.0


func _ready() -> void:
	river = _start(&"river", 9.0)
	_lake = _start(&"lake", 8.0)
	var shape: TerrainShape = TerrainShape.shared()
	if not Ways.shared().brook_levels.is_empty():
		_brook = _start(&"brook", 4.0)
	if shape.hamlet != null and shape.hamlet.trough != Vector2.INF:
		var trough: AudioStreamPlayer3D = _start(&"brook", 1.2)
		trough.pitch_scale = 1.35
		trough.volume_linear = 0.7 * volume
		trough.max_distance = 22.0
		trough.position = shape.on_ground(shape.hamlet.trough, 0.7)
	elif shape is LucerneShape:
		var mill: AudioStreamPlayer3D = _start(&"mill", 7.0)
		mill.volume_linear = 0.55 * volume
		mill.max_distance = 130.0
		mill.position = MILLS


func live(delta: float, ear: Ear) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PAUSE
		_find(ear)
	var blend: float = 1.0 - exp(-3.0 * delta)
	river.volume_linear = lerpf(river.volume_linear, _river_share * volume, blend)
	var waves: float = 0.28 + 0.06 * Weather.wind.length()
	_lake.volume_linear = lerpf(_lake.volume_linear, _lake_share * waves * volume, blend)
	if _brook != null:
		_brook.volume_linear = 0.9 * volume


func _start(id: StringName, unit_size: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = Sounds.player_3d(self, id, -80.0, unit_size, Sounds.OUTSIDE, true)
	player.attenuation_filter_cutoff_hz = 6000.0
	player.max_distance = 160.0
	player.max_db = LOUDEST_DB
	player.play(randf() * player.stream.get_length())
	return player


func _find(ear: Ear) -> void:
	var water: Vector4 = ear.shape.running_water_near(ear.at)
	river.position = Vector3(water.x, water.y, water.z)
	_river_share = water.w
	if _brook != null:
		var ways: Ways = Ways.shared()
		var nearest: int = ways.nearest_index(ways.brook, Vector2(ear.at.x, ear.at.z))
		_brook.position = Vector3(ways.brook[nearest].x, ways.brook_levels[nearest], ways.brook[nearest].y)
	var shore: Vector3 = _shore(ear)
	_lake_share = 0.0 if shore == Vector3.INF else 1.0
	if shore != Vector3.INF:
		_lake.position = shore


func _shore(ear: Ear) -> Vector3:
	for radius: float in SHORE_RADII:
		for i: int in 12:
			var p := Vector2(ear.at.x, ear.at.z) + Vector2.from_angle(TAU * i / 12.0) * radius
			if _is_lake(ear.shape, p) and ear.shape.is_wet(p.x, p.y):
				return Vector3(p.x, ear.shape.water_level_at(p.x, p.y), p.y)
	return Vector3.INF


func _is_lake(shape: TerrainShape, p: Vector2) -> bool:
	return p.x > -40.0 if shape is LucerneShape else shape.is_still_water(p.x, p.y)
