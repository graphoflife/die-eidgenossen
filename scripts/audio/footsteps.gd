class_name Footsteps
extends Node3D
## The traveller's feet: each touch-down on what lies under it, the toe that
## leaves the ground, the landing after a jump, and belt and bag that swing along.

## Every step: where, walking direction, left or right foot, kind of ground.
signal stepped(at: Vector3, forward: Vector3, left: bool, ground: String)

@export var walk_volume: float = 0.34
@export var run_volume: float = 0.50
@export var landing_volume: float = 0.75
@export var lift_volume: float = 0.22
@export var gear_volume: float = 0.20
## Metres between two steps when walking and running.
@export var walk_stride: float = 0.82
@export var run_stride: float = 1.25
## Share of the stride after which the other foot leaves the ground.
@export var walk_lift: float = 0.22
@export var run_lift: float = 0.70
## A fall shorter than this makes no landing sound, seconds.
@export var least_fall: float = 0.28
## The ground is mud when it is wetter than this, 0-1.
@export var mud_from: float = 0.55

## Share of the usual loudness, for sneaking.
var quiet: float = 1.0

@onready var _player: CharacterBody3D = get_parent()

var _contact: AudioStreamPlayer
var _lift: AudioStreamPlayer
var _gear: AudioStreamPlayer
var _way: float = 0.0
var _left: bool = false
var _stride: float = 0.82
var _lifted: bool = true
var _fall: float = 0.0


func _ready() -> void:
	Sounds.make_buses()
	_contact = Sounds.player(self, &"step_grass_1", Sounds.STEPS)
	_contact.max_polyphony = 3
	_lift = Sounds.player(self, &"lift_grass_1", Sounds.STEPS)
	_gear = Sounds.player(self, &"gear_1", Sounds.STEPS)


func _physics_process(delta: float) -> void:
	if not _player.is_on_floor():
		_fall += delta
		return
	if _fall > least_fall:
		_play(_contact, "land_" + _surface(ground_kind()), landing_volume, 1.0)
		_play(_gear, "gear", gear_volume * 1.6, 1.0)
	_fall = 0.0
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.4:
		return
	var running: float = smoothstep(3.0, 5.0, speed)
	_way += speed * delta
	_stride = lerpf(walk_stride, run_stride, running)
	if not _lifted and _way > _stride * lerpf(walk_lift, run_lift, running):
		_lifted = true
		_play(_lift, "lift_" + _surface(ground_kind()), lift_volume * lerpf(1.0, 1.5, running), 1.0)
	if _way < _stride:
		return
	_way = 0.0
	_left = not _left
	_lifted = false
	_touch_down(running, speed)


func _touch_down(running: float, speed: float) -> void:
	var ground: String = ground_kind()
	stepped.emit(_player.global_position, Vector3(_player.velocity.x, 0, _player.velocity.z).normalized(), _left, ground)
	# A slow, careful step is softer; no two feet fall alike.
	var loud: float = lerpf(walk_volume, run_volume, running) * lerpf(0.6, 1.0, smoothstep(0.5, 2.4, speed))
	_play(_contact, ("run_" if running > 0.5 else "step_") + _surface(ground), loud, 0.985 if _left else 1.015)
	if randf() < 0.55 + 0.4 * running:
		_play(_gear, "gear", gear_volume * lerpf(0.6, 1.4, running), 1.0)


func _play(player: AudioStreamPlayer, id: String, loud: float, pitch: float) -> void:
	player.stream = Sounds.pick(id)
	player.volume_linear = loud * quiet * randf_range(0.78, 1.06)
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.play()


## Where the legs are: 0 = left foot touches down, PI = right foot does.
func phase() -> float:
	return PI * (clampf(_way / _stride, 0.0, 1.0) + (0.0 if _left else 1.0))


func ground_kind() -> String:
	var at: Vector3 = _player.global_position
	if _in_a_room(at) or at.y > TerrainShape.shared().height_at(at.x, at.z) + 0.3:
		return "wood"  # a floor or a bridge
	if TerrainShape.shared().water_depth_at(at.x, at.z) > 0.06:
		return "water"
	if Weather.snow_cover_at(at.y) > 0.35:
		return "snow"
	if TerrainShape.shared().is_paved(at.x, at.z):
		return "stone"
	return "dirt" if TerrainShape.shared().trodden_distance(at.x, at.z) < 1.1 else "grass"


## The finer kinds that only the ear can tell apart.
func _surface(ground: String) -> String:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	match ground:
		"wood":
			return "wood" if _in_a_room(at) else "bridge"
		"stone":
			return "cobbles" if shape.is_town() else "stone"
		"dirt":
			if Weather.wetness > mud_from:
				return "mud"
			return "gravel" if shape.growing_height(at.y) > (165.0 if shape.is_true_size() else 90.0) or shape.is_town() else "dirt"
		"grass":
			if shape.forest_at(at.x, at.z, at.y) > 0.45:
				return "leaves"
			var high: bool = Season.current == &"summer" and shape.trodden_distance(at.x, at.z) > 3.0
			return "tall_grass" if high else "grass"
	return ground


func _in_a_room(at: Vector3) -> bool:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		var p: Vector3 = room.to_local(at).abs() - room.size * 0.5
		if maxf(p.x, p.z) < 0.0 and p.y < 0.4:
			return true
	return false
