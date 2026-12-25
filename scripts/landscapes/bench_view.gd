class_name BenchView
extends Landscape
## Sits the player down on the bench of the card and lets them look. The usual
## keys work: the mouse looks around, the right button lets time run, any step
## gets up, and then one can walk on through the land.
##
## More fields of its card: `middle` is the bench, Swiss coordinates.
##   look = {turn, down, back, aside}: the first picture. Degrees from north
##   to the east, degrees down, metres behind the head and to its side.

var _rest: BenchRest
var _seat: RestSeat

signal sat_down
signal got_up

## A seat this near to `middle` is the one, metres.
@export var search: float = 15.0


func _begin() -> void:
	player.set_physics_process(false)
	# The seats of the place are added in the first frame.
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.set_physics_process(true)
	sit()


## On the bench at once, also later from anywhere.
func sit() -> void:
	var seat: RestSeat = _find_seat()
	if seat == null:
		push_warning("no bench at the place of the landscape %s" % card.get("id", "?"))
		return
	player.global_position = seat.to_global(Vector3(-seat.width * 0.17, 0.05, seat.hips_ahead + SeatFinder.BACK))
	player.velocity = Vector3.ZERO
	var place: SeatFinder.Place = SeatFinder.new(player).made_seat()
	if place == null:
		return
	_seat = seat
	_rest = BenchRest.new(place, _first_look(card.get("look", {})))
	_rest.stood_up.connect(_on_stood_up)
	player.take_up(_rest)
	sat_down.emit()


func _on_stood_up() -> void:
	_rest = null
	got_up.emit()


func _look_at(look: Dictionary) -> void:
	if _rest != null:
		_rest.look_first(_first_look(look))


func _find_seat() -> RestSeat:
	var middle: Vector2 = card.middle
	if shape is TrueShape:
		middle = (shape as TrueShape).from_swiss(middle)
	var best: RestSeat = null
	var nearest: float = search
	for seat: RestSeat in get_tree().get_nodes_in_group(RestSeat.GROUP):
		var away: float = Vector2(seat.global_position.x, seat.global_position.z).distance_to(middle)
		if away < nearest:
			nearest = away
			best = seat
	return best


func _first_look(look: Dictionary) -> ViewFrame:
	var frame := ViewFrame.new()
	frame.yaw = -deg_to_rad(look.turn) if look.has("turn") else _seat.global_rotation.y + PI
	frame.yaw = wrapf(frame.yaw, -PI, PI)
	frame.pitch = -deg_to_rad(look.get("down", 5.0))
	frame.distance = look.get("back", 3.4)
	frame.aside = look.get("aside", 0.7)
	return frame
