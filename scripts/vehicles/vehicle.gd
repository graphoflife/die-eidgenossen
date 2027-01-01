class_name Vehicle
extends CharacterBody3D
## What all have that one steers: orders, a door, springs, and what they run
## into. Whoever drives sets gas, brake, steer, slide and full; see Driving.
## Car and MotorBoat move themselves in _physics_process().

signal happened(what: StringName)

@export_group("Speed, m/s")
@export var usual: float = 22.0
@export var fastest: float = 36.0
@export_group("Springs")
@export var stiff: float = 85.0
@export var damp: float = 6.0

## Orders, -1 to 1 or 0 to 1.
var gas: float = 0.0
var brake: float = 0.0
var steer: float = 0.0
var slide: bool = false
var full: bool = false
var driver: Node3D

var speed: float = 0.0
## Sideways, to the right, m/s.
var drifts: float = 0.0
var flying: bool = false
var sliding: float = 0.0
var air_time: float = 0.0

## In the space of the seats: hips and feet of the driver, metres.
var seat := Vector3(-0.34, 0.60, 0.34)
var feet := Vector3(-0.34, 0.36, -0.52)
## Dark glass: the driver is not seen while they drive.
var closed: bool = false
## Where one gets out, the best first.
var ways_out: Array[Vector3] = []
## May one jump out into the water?
var floats: bool = false
var door_text: String = "Drive"
var door_radius: float = 2.7
var sound_in: StringName = &"car_door"
var sound_start: StringName = &"car_start"
var sound_bump: StringName = &"car_bump"
## For Hit: which kind of blow it is.
var tool: StringName = &"car"
## So far before its middle it meets people and animals: before its solid nose does, metres.
var meets_from: float = 1.2
## Camera: metres further away than on foot, and lower.
var camera_far: float = 0.6
var camera_low: float = 0.38

@warning_ignore("unused_private_class_variable")
var _steer: float = 0.0
var _yaw: float = 0.0
var _met: Dictionary = {}
var _clock: float = 0.0
var _last_bump: float = -1.0
## Nod, heave, lean: place and speed of the springs.
@warning_ignore("unused_private_class_variable")
var _at := Vector3.ZERO
var _going := Vector3.ZERO
@warning_ignore("unused_private_class_variable")
var _pushes: Vector3
var _door: Interactable


func _init() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Before its driver, or they would sit one step behind.
	process_physics_priority = -1


func _ready() -> void:
	# All of it is moved in _physics_process(), also what nods and turns on it, see Smooth.
	Smooth.on(self)
	_yaw = global_rotation.y
	_door = Interactable.new()
	_door.text = door_text
	_door.radius = door_radius
	_door.position.y = 0.6
	_door.used.connect(_let_in)
	add_child(_door)


func _process(_delta: float) -> void:
	var free: bool = _is_open_for(get_tree().get_first_node_in_group(&"player") as Player)
	if free and not _door.enabled:
		_door.start_cooling()
	_door.enabled = free


func _let_in() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if _is_open_for(player):
		player.go_by(taken_by())


## Not for somebody who falls past it, just out of it.
func _is_open_for(player: Player) -> bool:
	return player != null and driver == null and (player.other_way == null or player.other_way is Swimmer)


## How somebody sits in it and steers.
func taken_by() -> Driving:
	return Driving.new(self)


## Another place at once.
func put_at(at: Vector3, yaw: float) -> void:
	_yaw = yaw
	global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	Smooth.jump(self)
	velocity = Vector3.ZERO
	speed = 0.0
	drifts = 0.0
	sliding = 0.0
	flying = false


## Zero has moved, or the next place lies a little higher: it goes on as if nothing had happened.
func shift(by: Vector3) -> void:
	global_position += by
	Smooth.jump(self)


func heading() -> float:
	return _yaw


func ahead() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


# --- What each vehicle fills in ---------------------------------------------------------

## Where driver and passengers sit, in the world.
func seat_space() -> Transform3D:
	return global_transform


## A hand on the steering wheel, in the space of the seats.
func on_wheel(side: float) -> Vector3:
	return seat + Vector3(side * 0.18, 0.3, -0.46)


## Too deep to go on?
func in_water() -> bool:
	return false


# --- What it meets -------------------------------------------------------------------

func _meet_walls(wanted: Vector3) -> void:
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		var out: Vector3 = hit.get_normal()
		if absf(out.y) > 0.6:
			continue
		out = Vector3(out.x, 0, out.z).normalized()
		var hard: float = -wanted.dot(out)
		if hard < 2.0:
			continue
		# Springs back a little, never sticks.
		velocity += out * hard * 0.32
		_going.x -= clampf(hard * 0.10, 0.0, 1.6)
		if _clock - _last_bump > 0.25:
			_last_bump = _clock
			SkillSounds.play(self, sound_bump, hit.get_position(), clampf(-8.0 + hard * 0.7, -8.0, 6.0))
			Rumble.hit(clampf(hard / 20.0, 0.2, 1.0))
			happened.emit(&"bumped")
		return


## People, animals and posts, by the shared rule for hits. Slow: pushed. Fast: thrown.
func _meet_people() -> void:
	var pace: float = velocity.length()
	if pace < 1.5 or driver == null:
		return
	var way: Vector3 = Vector3(velocity.x, 0, velocity.z).normalized()
	var without: Array[RID] = [get_rid()]
	if driver is CollisionObject3D:
		without.append((driver as CollisionObject3D).get_rid())
	var front: Vector3 = global_position + Vector3.UP * 0.7 + way * meets_from
	for found: Hit in HitFinder.in_front(self, front, way, 1.35 + pace * 0.02, 0.9, without):
		var thing: Object = HitFinder.thing(found)
		var who: Variant = found.key if found.key != null else Hit.answers(thing)
		if who == null or who == driver or _clock < float(_met.get(who, 0.0)):
			continue
		_met[who] = _clock + 1.0
		var aside: float = signf((found.at - global_position).dot(way.cross(Vector3.UP)))
		var throws: bool = pace > 6.0 and not driver is CarGuide
		# Nobody quarrels with an empty car.
		var hit: Hit = Hit.make(tool, clampf(pace / 4.0, 1.0, 6.0) if throws else 0.1, way + way.cross(Vector3.UP) * aside * 0.35, found.at, null if driver is CarGuide else driver)
		hit.key = found.key
		hit.fells = throws
		hit.push = clampf(pace / 7.0, 1.0, 4.0)
		if hit.on(thing) != Hit.MISSED:
			_going.x -= 0.25
			happened.emit(&"ran_into")
