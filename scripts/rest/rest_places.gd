class_name RestPlaces
extends Node
## Offers the seats and fires close to the player and starts what they are for.
## Part of the player, so it works in every place. X sits down anywhere.

@export var enabled: bool = true
## From so far away wood is put on a fire or a fire is lit, metres.
@export var fire_reach: float = 1.75
## A fire with fewer pieces of wood than this asks for more.
@export var fire_low: float = 1.0

var _finder: SeatFinder
@onready var _player: Player = get_parent()


func _ready() -> void:
	_finder = SeatFinder.new(_player)
	_mark_benches()


func place_changed() -> void:
	_mark_benches()


## The benches that WayWorks builds at good views.
func _mark_benches() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	for rest: Array in shape.rests:
		var view: Vector2 = rest[1]
		get_parent().get_parent().add_child.call_deferred(RestSeat.new(shape.on_ground(rest[0]), Vector3(view.x, 0, view.y), 1.9, 0.485))


func _process(_delta: float) -> void:
	if not enabled or not _player.is_physics_processing() or _player.moves.busy():
		return
	var resting := _player.skill as Resting
	if resting != null:
		if not Talking.has_button():
			_feed_from_seat(resting)
		return
	# In an aircraft the same button of the controller shows the names, and nobody gets up to sit down.
	if not _player.is_walking() or Talking.has_button():
		return
	if Input.is_action_just_pressed(&"rest"):
		sit_down()
		return
	var fire: CampFire = _near_fire()
	var seat: SeatFinder.Place = _finder.made_seat()
	if fire != null and (seat == null or not fire.burns()):
		_offer_fire(fire)
	elif seat != null:
		Prompt.offer("Sit down", &"interact", seat.foot)
		if Input.is_action_just_pressed(&"interact"):
			_player.take_up(Resting.new(seat))


## On the made seat close by, on a stone or on the ground.
func sit_down() -> bool:
	var seat: SeatFinder.Place = _finder.made_seat()
	if seat == null:
		seat = _finder.any_place(-(_player.get_node("Body") as Node3D).global_basis.z)
	if seat == null:
		Prompt.tell("Not here", 1.4)
		return false
	if seat.fire == null:
		seat.fire = _fire_within(3.2)
		if seat.fire != null and seat.kind == &"ground":
			var to: Vector3 = seat.fire.global_position - seat.foot
			seat.view = Vector3(to.x, 0, to.z).normalized()
	_player.take_up(Resting.new(seat))
	return true


func _near_fire() -> CampFire:
	return _fire_within(fire_reach)


func _fire_within(reach: float) -> CampFire:
	for fire: CampFire in get_tree().get_nodes_in_group(CampFire.GROUP):
		if fire.global_position.distance_to(_player.global_position) < reach:
			return fire
	return null


func _offer_fire(fire: CampFire) -> void:
	if not fire.burns():
		Prompt.offer("Light the fire", &"interact", fire.global_position)
		if Input.is_action_just_pressed(&"interact"):
			_player.take_up(FireLighting.new(fire))
	elif fire.wood > 0 and fire.fuel < fire.most_logs - 0.6:
		Prompt.offer("Put wood on the fire", &"interact", fire.global_position)
		if Input.is_action_just_pressed(&"interact"):
			fire.feed()


func _feed_from_seat(resting: Resting) -> void:
	var fire := resting.place.fire as CampFire
	if resting.phase != Resting.Phase.SIT or fire == null or not fire.burns() or fire.wood <= 0 or fire.fuel > fire.most_logs - 0.6:
		return
	# Only said when the fire needs it: words spoil the picture. The key always works.
	if fire.fuel < fire_low:
		Prompt.offer("Put wood on the fire")
	if Input.is_action_just_pressed(&"interact") and fire.feed():
		resting.take(&"warm")
