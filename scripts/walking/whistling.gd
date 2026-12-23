class_name Whistling
extends Node3D
## H whistles: a tap is a tune for oneself, holding it a call that carries. The
## call comes back from real slopes, as late as sound needs for the way. In good
## weather, with a way under the feet, he whistles by himself now and then.

@export var enabled: bool = true
## Off: only when the key is pressed.
@export var by_himself: bool = true
## Seconds of cheerful walking before a tune of his own, and between two.
@export var cheerful: float = 45.0
@export var pause := Vector2(110.0, 260.0)
@export var hold_seconds: float = 0.32
@export var tune_db: float = -13.0
@export var call_db: float = -3.0
@export var echo_db: float = -9.0
@export var echoes: int = 3
## Slopes nearer than this answer too soon to be heard, further ones too weakly.
@export var echo_near: float = 90.0
@export var echo_far: float = 1500.0
## Shy animals within this many metres of a call take fright.
@export var fright: float = 45.0

const SOUND_SPEED: float = 340.0

var _held: float = -1.0
var _happy: float = 0.0
var _next: float = 0.0
var _lips: float = 0.0
var _busy: float = 0.0

@onready var _player: Player = get_parent()
@onready var _figure: Figure = _player.get_node("Body")
@onready var _survival: Survival = _player.get_node("Survival")


func _process(delta: float) -> void:
	_busy = maxf(_busy - delta, 0.0)
	_lips = maxf(_lips - delta, 0.0)
	var motion: FigureMotion = _figure.motion
	motion.whistles = move_toward(motion.whistles, 1.0 if _lips > 0.25 else 0.0, delta * 5.0)
	if not enabled or not _player.is_physics_processing():
		return
	if Input.is_action_just_pressed(&"whistle") and _busy <= 0.0:
		_held = 0.0
	if _held >= 0.0:
		_held += delta
		if _held > hold_seconds:
			_held = -1.0
			call_out()
		elif not Input.is_action_pressed(&"whistle"):
			_held = -1.0
			tune()
	if by_himself:
		_feel(delta)


func tune() -> void:
	_busy = 3.2
	_next = randf_range(pause.x, pause.y)
	SkillSounds.play(self, &"whistle_tune", _mouth(), tune_db)


func call_out() -> void:
	_busy = 2.0
	_lips = 1.35 if _player.skill == null and not _player.moves.busy() else 0.0
	# The fingers need a moment to the lips.
	await get_tree().create_timer(0.32).timeout
	if not is_inside_tree():
		return
	SkillSounds.play(self, &"whistle_call", _mouth(), call_db)
	Surroundings.make_noise(_player.global_position, fright)
	for echo: Vector2 in find_echoes(_player.global_position + Vector3.UP * 1.6):
		_answer(echo)


## Echoes as (direction, distance), the nearest first.
func find_echoes(from: Vector3) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var shape: TerrainShape = TerrainShape.shared()
	for k: int in 12:
		var angle: float = TAU * k / 12.0
		var way := Vector3(sin(angle), 0, cos(angle))
		var before: float = from.y
		var far: float = echo_near * 0.6
		while far < echo_far:
			var x: float = from.x + way.x * far
			var z: float = from.z + way.z * far
			var ground: float = shape.height_at(x, z) if maxf(absf(x), absf(z)) < TerrainShape.HALF else shape.compute_height(x, z)
			var long: float = far * 0.16
			# A slope that looks at the traveller and stands clearly higher.
			if far > echo_near and ground > from.y + 12.0 and (ground - before) / long > 0.38:
				found.append(Vector2(angle, far))
				break
			before = ground
			far += long
	found.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	# Two walls at the same distance give one echo.
	var clear: Array[Vector2] = []
	for echo: Vector2 in found:
		if clear.size() < echoes and (clear.is_empty() or echo.y > clear[-1].y * 1.25):
			clear.append(echo)
	return clear


func _answer(echo: Vector2) -> void:
	await get_tree().create_timer(2.0 * echo.y / SOUND_SPEED).timeout
	if not is_inside_tree():
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = Sounds.pick(&"whistle_call")
	voice.volume_db = echo_db - 9.0 * log(echo.y / echo_near) / log(4.0)
	voice.pitch_scale = 0.99
	voice.unit_size = 40.0
	voice.attenuation_filter_cutoff_hz = 2600.0
	voice.bus = Sounds.FAR
	add_child(voice)
	voice.top_level = true
	voice.global_position = _player.global_position + Vector3(sin(echo.x), 0.25, cos(echo.x)) * 40.0
	voice.play()
	voice.finished.connect(voice.queue_free)


func _mouth() -> Vector3:
	return _figure.to_global(Vector3(0, 1.58, -0.15))


func _feel(delta: float) -> void:
	_next -= delta
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var fair: bool = Weather.current.precipitation < 0.05 and Weather.wind.length() < 7.0 and Weather.current.cloud_cover < 0.75 and DayClock.sun_height() > 2.0
	var well: bool = speed > 1.2 and speed < 3.4 and _player.skill == null and not _player.sneaking and _survival.warmth > 0.6
	_happy = _happy + delta if fair and well else maxf(_happy - delta * 2.0, 0.0)
	if _happy > cheerful and _next < 0.0 and _busy <= 0.0:
		_happy = cheerful * 0.5
		tune()
