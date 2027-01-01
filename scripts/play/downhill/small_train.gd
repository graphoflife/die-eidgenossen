class_name SmallTrain
extends Node3D
## The small mountain train that crosses the viaduct over a course from gallery to
## gallery. It sets out when the skier comes, so that one meets it. Its x is the
## track, 0 the middle of the piste. Colours of our own, no company.

## Metres per second.
@export var pace: float = 6.5
## When the skier is this near it sets out, metres; else after so many seconds.
@export var meets_from: float = 330.0
@export var pause: float = 40.0
@export var seen_to: float = 900.0
@export var sound_db: float = 4.0

const CARS: int = 2
const CAR: float = 13.0
const GAP: float = 0.9
const RED := Color(0.55, 0.045, 0.030, 0.0)
const CREAM := Color(0.72, 0.64, 0.46, 0.0)
const GLASS := Color(0.020, 0.030, 0.040, 0.0)
const DARK := Color(0.05, 0.05, 0.05, 0.0)
const SNOW := Color(0.82, 0.86, 0.92, 0.0)

## Metres left and right of the piste where it comes into the open, and where the track ends.
var mouths := Vector2(20, 20)
var ends := Vector2(40, 40)
var is_going: bool = false

var _way: float = 1.0
var _at: float = 0.0
var _rests: float = 5.0
var _heard: bool = false


func _ready() -> void:
	var mesh: ArrayMesh = _draw()
	for i: int in CARS:
		var car := MeshInstance3D.new()
		car.mesh = mesh
		car.material_override = BuildingParts.material()
		car.position.x = (i - (CARS - 1) * 0.5) * (CAR + GAP)
		car.visibility_range_end = seen_to
		add_child(car)
	SkillSounds.prepare([&"far_train"])
	hide()


static func _draw() -> ArrayMesh:
	var s := MeshSketch.new()
	s.box(Vector3(0, 0.95, 0), Vector3(CAR, 0.95, 2.3), RED)
	s.box(Vector3(0, 1.98, 0), Vector3(CAR, 1.12, 2.24), GLASS)
	s.box(Vector3(0, 2.68, 0), Vector3(CAR, 0.30, 2.3), CREAM)
	s.box(Vector3(0, 2.90, 0), Vector3(CAR - 0.3, 0.16, 2.0), SNOW)
	s.box(Vector3(0, 1.45, 0), Vector3(CAR + 0.02, 0.10, 2.34), CREAM)
	s.box(Vector3(0, 0.36, 0), Vector3(CAR - 1.2, 0.34, 1.8), DARK)
	for side: float in [-1.0, 1.0]:
		for i: int in 8:
			s.box(Vector3((i - 3.5) * (CAR - 0.3) / 7.0, 1.98, side * 1.13), Vector3(0.26, 1.12, 0.06), RED)
		s.box(Vector3(side * CAR * 0.5, 1.98, 0), Vector3(0.06, 1.12, 0.22), RED)
		for z: float in [-0.75, 0.75]:
			s.box(Vector3(side * (CAR * 0.5 + 0.02), 0.95, z), Vector3(0.05, 0.16, 0.16), Color(0.95, 0.90, 0.70, 0.0))
	return s.commit()


## Half of the train's length.
func _half() -> float:
	return (CARS * CAR + (CARS - 1) * GAP) * 0.5


func _process(delta: float) -> void:
	var who := get_tree().get_first_node_in_group(&"player") as Node3D
	if who == null:
		return
	var away: float = (get_parent() as Node3D).global_position.distance_to(who.global_position)
	if not is_going:
		_rests -= delta
		if away < seen_to and _rests < 0.0 or away < meets_from and _rests < pause - 12.0:
			_set_out()
		return
	_at += _way * pace * delta
	position.x = _at
	if not _heard and away < 260.0:
		_heard = true
		SkillSounds.play(self, &"far_train", global_position, sound_db)
	if _at * _way > (ends.y if _way > 0.0 else ends.x) + _half():
		is_going = false
		_rests = pause
		_way = -_way
		hide()


## The next time it comes back the other way.
func _set_out() -> void:
	is_going = true
	_heard = false
	_at = -_way * ((mouths.x if _way > 0.0 else mouths.y) + _half() + 1.0)
	position.x = _at
	show()
