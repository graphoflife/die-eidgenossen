class_name BellsAndThunder
extends Node3D
## The bell for the three daily prayers, thrown back by the hills, and thunder
## that needs its time to arrive.

## Three times three strokes, seconds.
const STROKES: Array[float] = [0.0, 2.1, 4.2, 9.5, 11.6, 13.7, 19.0, 21.1, 23.2]
const SOUND_SPEED: float = 340.0

var bell_volume: float = 1.0
var thunder_volume: float = 1.0
var prayer_hours: Array[int] = [6, 12, 19]

var _bell_id: StringName
var _bell: AudioStreamPlayer3D
var _echo: AudioStreamPlayer3D
var _thunder: AudioStreamPlayer


func _ready() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	_bell_id = &"town_bell" if shape is LucerneShape else &"chapel_bell"
	if shape.bell_position() != Vector3.INF:
		_bell = _add_bell(shape.bell_position(), -7.0, 34.0)
		_echo = _add_bell(shape.bell_position() + Vector3(260.0, 60.0, -180.0), -17.0, 70.0)
	_thunder = Sounds.player(self, &"thunder_1", Sounds.OUTSIDE)
	_thunder.max_polyphony = 3
	Weather.lightning_struck.connect(_on_lightning_struck)
	DayClock.hour_changed.connect(_on_hour_changed)


func ring() -> void:
	if _bell == null:
		return
	for pause: float in STROKES:
		get_tree().create_timer(pause + randf_range(-0.05, 0.05)).timeout.connect(_strike)


func _add_bell(at: Vector3, volume_db: float, unit_size: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = Sounds.player_3d(self, "%s_1" % _bell_id, volume_db + linear_to_db(bell_volume), unit_size, Sounds.FAR)
	player.max_polyphony = 5
	player.position = at
	return player


func _strike() -> void:
	_bell.stream = Sounds.pick(_bell_id)
	_bell.play()
	await get_tree().create_timer(1.3).timeout
	_echo.stream = _bell.stream
	_echo.play()


func _on_hour_changed(hour: int) -> void:
	if prayer_hours.has(hour) and DayClock.running:
		ring()


## Sound needs about three seconds per kilometre.
func _on_lightning_struck(metres: float) -> void:
	await get_tree().create_timer(metres / SOUND_SPEED).timeout
	_thunder.stream = Sounds.pick(&"thunder_near" if metres < 1300.0 else &"thunder")
	_thunder.volume_linear = thunder_volume * clampf(1.05 - metres / 4600.0, 0.12, 1.0)
	_thunder.pitch_scale = randf_range(0.88, 1.08)
	_thunder.play()
