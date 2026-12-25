class_name FogCow
extends Node3D
## A cow in the fog. She grazes and wanders, and her bell is always somewhere
## else. She likes whistling: whoever calls has her behind them before long.

@export var walk: float = 0.75
@export var comes: float = 1.5
## How far she wanders from her middle, and how near she comes to a person, metres.
@export var roams: float = 16.0
@export var polite: float = 2.6
@export var dry_ahead: float = 1.6

var middle := Vector3.ZERO
## Follows this one after a whistle.
var friend: Node3D
var bell := SoundSpot.new()
var voice := SoundSpot.new()

var _cow := OneAnimal.new(&"cow_red", 1.0)
var _goal := Vector3.ZERO
var _left: float = 0.0


func _ready() -> void:
	add_child(_cow)
	# A solid cow, so that nobody walks through her.
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.9
	shape.shape = capsule
	shape.rotation.x = PI * 0.5
	shape.position.y = 0.95
	body.add_child(shape)
	add_child(body)
	bell.sounds = [&"cowbell"]
	bell.pause = Vector2(1.4, 5.0)
	bell.loud_db = -1.0
	bell.position = Vector3(0, 0.9, -0.8)
	voice.sounds = [&"life_cow"]
	voice.pause = Vector2(24.0, 50.0)
	voice.loud_db = 2.0
	voice.position = Vector3(0, 1.1, -1.1)
	for spot: SoundSpot in [bell, voice]:
		add_child(spot)


func begin(at: Vector3) -> void:
	middle = at
	global_position = at
	friend = null
	_goal = at
	_left = 3.0


func come_to(who: Node3D) -> void:
	friend = who


func _physics_process(delta: float) -> void:
	var animal: Animal = _cow.animal
	_left -= delta
	var pace: float = walk
	if friend != null:
		pace = comes
		var way: Vector3 = (friend.global_position - global_position) * Vector3(1, 0, 1)
		_goal = global_position if way.length() < polite else friend.global_position
	elif _left <= 0.0:
		_left = randf_range(6.0, 16.0)
		_goal = middle + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf() * roams
	var to: Vector3 = (_goal - global_position) * Vector3(1, 0, 1)
	var goes: bool = to.length() > 0.4
	if goes:
		rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), 1.1 * delta)
		var step: float = pace * delta * clampf((-global_basis.z).dot(to.normalized()), 0.0, 1.0)
		var next: Vector3 = global_position - global_basis.z * step
		# Her muzzle, too, stays over dry land.
		var ahead: Vector3 = next - global_basis.z * dry_ahead
		var shape: TerrainShape = TerrainShape.shared()
		if shape.water_depth_at(next.x, next.z) < 0.02 and shape.water_depth_at(ahead.x, ahead.z) < 0.02:
			global_position = next
			animal.stride(step, _cow.measure(&"stride_walk", 1.4))
		else:
			_goal = global_position
			friend = null
	animal.going = move_toward(animal.going, 1.0 if goes else 0.0, delta * 2.0)
	animal.nod = lerpf(animal.nod, 0.0 if goes or friend != null else 0.9, 1.0 - exp(-1.5 * delta))
	global_position.y = TerrainShape.shared().height_at(global_position.x, global_position.z)
	bell.pause = Vector2(0.7, 1.6) if goes else Vector2(1.8, 6.0)
