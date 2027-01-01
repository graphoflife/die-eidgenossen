class_name OwnCar
extends Node
## The car one drove last: the whistle brings it, as it brings the horse, from
## where nobody looks, in every place and time. Whichever of the two was used last
## comes; whistled twice, the other one. If it cannot find a way it turns up nearer.

@export var needs_open_air: float = 0.5
@export var comes_from: Array[float] = [48.0, 36.0, 26.0, 18.0]
## Nearer than this it drives from where it stands.
@export var hears_from: float = 90.0
@export var longest_wait: float = 7.0
@export var stands_near: float = 6.0

const NO_WAY: String = "The car finds no way to here."

var car: Car
## Was the car used last, and not the horse?
var is_next: bool = false
## A quest may forbid cars with "vehicles": false.
var allowed: bool = true

var _player: Player
var _guide: CarGuide
var _places: OutOfSight
var _waited: float = 0.0


static func of(player: Player) -> OwnCar:
	return player.get_node_or_null("OwnCar")


func _init() -> void:
	name = "OwnCar"


func _ready() -> void:
	_player = get_parent()
	_places = OutOfSight.new(_player)
	_places.flattest = 0.87
	_places.wades = 0.15
	_places.half = 0.9
	_places.room = 2.2


func adopt(other: Car) -> void:
	OwnCraft.choose(_player, self)
	if other == car:
		return
	stop()
	car = other
	_places.leave_out([car.get_rid()])


func is_coming() -> bool:
	return is_instance_valid(_guide) and _guide.is_inside_tree()


## False = no car can come here.
func call_it() -> bool:
	if not allowed or not _player.is_physics_processing() or is_instance_valid(car) and car.driver != null and not is_coming():
		return false
	if (_player.get_node("Survival") as Survival).inside > needs_open_air:
		Prompt.tell("Not in here. Whistle outside.", 2.5)
		return false
	if not is_instance_valid(car):
		car = Car.new()
		_player.get_parent().add_child(car)
		_places.leave_out([car.get_rid()])
		if not _put(comes_from):
			car.queue_free()
			car = null
			Prompt.tell(NO_WAY, 2.5)
			return false
	var far: float = car.global_position.distance_to(_player.global_position)
	if far < stands_near:
		return false
	_waited = 0.0
	if is_coming():
		return true
	if far > hears_from or absf(car.global_position.y - _player.global_position.y) > 12.0 or car.in_water():
		if not _put(comes_from):
			Prompt.tell(NO_WAY, 2.5)
			return false
	_guide = CarGuide.new(car, _player)
	_guide.stuck.connect(_come_nearer)
	car.add_child(_guide)
	SkillSounds.play(car, car.sound_start, car.global_position, 2.0)
	SkillSounds.play(car, &"car_horn", car.global_position, 4.0)
	return true


func _physics_process(delta: float) -> void:
	if not is_coming():
		return
	if _player.other_way is Driving or _guide.arrived:
		stop()
		return
	_waited += delta
	if _waited > longest_wait:
		_come_nearer()


func _come_nearer() -> void:
	_waited = 0.0
	if not is_coming():
		return
	var far: float = car.global_position.distance_to(_player.global_position)
	if not _put(comes_from.filter(func(from: float) -> bool: return from < far * 0.8) + [12.0, 9.0, 7.0]):
		stop()


func _put(distances: Array) -> bool:
	var places: Array[Transform3D] = _places.find(distances)
	if places.is_empty():
		# A narrow street: a little less room must do.
		var usual: float = _places.room
		_places.room = 1.0
		places = _places.find(distances)
		_places.room = usual
	if places.is_empty():
		return false
	car.put_at(places[0].origin, places[0].basis.get_euler().y)
	return true


func stop() -> void:
	if is_instance_valid(_guide):
		_guide.let_go()
		_guide.queue_free()
	_guide = null
