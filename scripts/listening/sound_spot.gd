class_name SoundSpot
extends Node3D
## Something that makes itself heard from its place, with a habit of its own:
## how often, how regular, how loud. Walls between it and the ear make it dull.

## Every sound it makes, with its loudness at the ear, dB.
signal heard(from: Vector3, loud_db: float)

## Names in assets/audio; one is chosen each time.
@export var sounds: Array[StringName] = []
@export var pause := Vector2(3.0, 6.0)
@export var loud_db: float = 0.0
@export var pitch: float = 1.0
## Distance at which it is as loud as recorded, metres.
@export var size: float = 5.0
@export var active: bool = true
@export_group("Behind walls")
@export var wall_db: float = 7.0
@export var clear_hz: float = 9000.0
@export var dull_hz: float = 750.0

var behind_wall: bool = false

var _next: float = 1.0
var _look: float = 0.0
var _voice := AudioStreamPlayer3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	Sounds.make_buses()
	SkillSounds.prepare(sounds)
	_voice.bus = Sounds.NEAR
	_voice.unit_size = size
	_voice.max_polyphony = 2
	_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_voice.panning_strength = 1.3
	_voice.max_db = 3.0
	add_child(_voice)
	_next = randf_range(0.2, pause.x)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not active:
		return
	var ear: Vector3 = camera.global_position
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		behind_wall = _is_behind_wall(ear)
	_voice.volume_db = own_db(ear)
	_voice.attenuation_filter_cutoff_hz = dull_hz if behind_wall else clear_hz
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(pause.x, pause.y)
		sound_now()


func sound_now() -> void:
	var id: StringName = sounds.pick_random()
	_voice.stream = Sounds.pick(id) if Sounds.variants(id) > 0 else Sounds.load_sound(id)
	_voice.pitch_scale = pitch * randf_range(0.96, 1.04)
	_voice.play()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		heard.emit(global_position, at_ear_db(camera.global_position))


## Loudness before the distance takes its part: habit, walls and the listener's own noise.
func own_db(ear: Vector3) -> float:
	var listening: Listening = Listening.of(self)
	var loss: float = listening.loss_db(ear.distance_to(global_position)) if listening != null else 0.0
	return loud_db - loss - (wall_db if behind_wall else 0.0)


## What arrives at the ear, as AudioStreamPlayer3D calculates it.
func at_ear_db(ear: Vector3) -> float:
	return minf(own_db(ear) - 20.0 * log(maxf(ear.distance_to(global_position), 0.1) / size) / log(10.0), _voice.max_db)


## -1 = all on the left, 1 = all on the right of somebody who looks along `ahead`.
static func side_of(from: Vector3, ear: Vector3, ahead: Vector3) -> float:
	var way: Vector3 = ((from - ear) * Vector3(1, 0, 1)).normalized()
	return way.dot((ahead * Vector3(1, 0, 1)).normalized().cross(Vector3.UP))


func _is_behind_wall(ear: Vector3) -> bool:
	_ray.from = global_position + Vector3.UP * 0.8
	_ray.to = ear
	_ray.exclude = _not_these()
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	return not hit.is_empty() and not hit.collider is CharacterBody3D


## A boat does not muffle its own creaking.
func _not_these() -> Array[RID]:
	var own := get_parent() as CollisionObject3D
	var none: Array[RID] = []
	if own != null:
		none.append(own.get_rid())
	return none
