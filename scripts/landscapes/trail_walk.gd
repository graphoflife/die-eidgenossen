class_name TrailWalk
extends Landscape
## Walks the player along the first way of the place by itself, at an easy
## pace, and stops at the view points. Everything stays possible: looking
## around, standing still, going faster, sitting down, or leaving the path.
##
##   interact        stand still, go on; after walking freely: be led on
##   run             the next pace
##   any step        the player walks by themselves
##
## For the menu: stop(), go_on(), set_pace(number), go_to(share 0-1), go_to_stop(number).
##
## More fields of its card:
##   stops   [{name, at (Swiss coordinates), turn, down, seconds}]
##           where to stand still and which way to look, degrees from north to the east

signal went_on
signal stood_still
signal taken_over
signal arrived_at(stop: Dictionary)

enum Mode {LED, VIEW, STILL, FREE}

## Easy, brisk, strolling; metres per second.
@export var paces: Array[float] = [1.45, 2.1, 0.95]
## The body aims at a point so far ahead, the view further.
@export var aims_ahead: float = 2.6
@export var looks_ahead: float = 16.0
@export var walk_pitch_deg: float = -7.0
## Seconds after the hand turned the view until it is led again.
@export var hand_rests: float = 6.0
## Fastest turning by itself, degrees per second, while walking and at a view.
@export var walk_turn_deg: float = 14.0
@export var view_turn_deg: float = 11.0
@export var view_seconds: float = 16.0
## Who stands still this near to the path is asked whether to be led on.
@export var offer_reach: float = 40.0
@export var offer_wait: float = 1.5

var mode: Mode = Mode.LED
## Metres walked from the start of the way.
var walked: float = 0.0

var _line: PackedVector2Array
var _far := PackedFloat32Array()
var _stops: Array[Dictionary] = []
var _stop: Dictionary = {}
var _direction: float = 1.0
var _pace: int = 0
var _waited: float = 0.0
var _turning := Vector2.ZERO


func _begin() -> void:
	_line = shape.ways[0].line
	var sum: float = 0.0
	for i: int in _line.size():
		sum += _line[i].distance_to(_line[i - 1]) if i > 0 else 0.0
		_far.append(sum)
	for stop: Dictionary in card.get("stops", []):
		var place: Dictionary = stop.duplicate()
		place.far = _far[_nearest((shape as TrueShape).from_swiss(Vector2(stop.at[0], stop.at[1])))]
		_stops.append(place)
	go_to(card.get("start", 0.0))


func _exit_tree() -> void:
	if is_instance_valid(player):
		_let_go()
	super()


# --- For the menu and the tests ---------------------------------------------------

func length() -> float:
	return _far[-1]


func stops() -> Array[Dictionary]:
	return _stops


func go_to(share: float) -> void:
	walked = clampf(share, 0.0, 1.0) * length()
	_direction = 1.0 if share < 0.999 else -1.0
	var at: Vector2 = _point(walked)
	player.global_position = shape.on_ground(at, 0.1)
	player.velocity = Vector3.ZERO
	_pass_stops_here()
	rig.set("yaw", _yaw_ahead())
	rig.set("pitch", deg_to_rad(walk_pitch_deg))
	rig.set("idle", 100.0)
	rig.call("snap")
	go_on()


func go_to_stop(number: int) -> void:
	go_to(float(_stops[number].far) / length())
	_arrive(_stops[number])
	rig.set("yaw", -deg_to_rad(_stops[number].turn))
	rig.set("pitch", -deg_to_rad(_stops[number].get("down", 6.0)))


func go_on() -> void:
	mode = Mode.LED
	_waited = 0.0
	player.speed_limit = paces[_pace]
	went_on.emit()


func stop() -> void:
	mode = Mode.STILL
	_waited = 0.0
	_let_go()
	stood_still.emit()


func set_pace(number: int) -> void:
	_pace = posmod(number, paces.size())
	if mode == Mode.LED:
		player.speed_limit = paces[_pace]


# --- Every step -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if _line.is_empty() or Journey.is_busy():
		return
	_waited += delta
	if player.skill != null:
		# Sitting on a bench, for example.
		if mode != Mode.STILL:
			stop()
		return
	var steps: bool = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length() > 0.25
	if steps:
		if mode != Mode.FREE:
			mode = Mode.FREE
			_let_go()
			taken_over.emit()
		_waited = 0.0
		return
	match mode:
		Mode.LED:
			if Input.is_action_just_pressed(&"run"):
				set_pace(_pace + 1)
			if Input.is_action_just_pressed(&"interact"):
				stop()
			else:
				_walk()
		Mode.VIEW:
			if Input.is_action_just_pressed(&"interact") or _waited > float(_stop.get("seconds", view_seconds)):
				_leave_view()
		_:
			_offer()


func _process(delta: float) -> void:
	if _line.is_empty() or player.skill != null:
		return
	if mode == Mode.LED:
		_turn_to(_yaw_ahead(), deg_to_rad(walk_pitch_deg), walk_turn_deg, delta)
	elif mode == Mode.VIEW:
		_turn_to(-deg_to_rad(_stop.turn), -deg_to_rad(_stop.get("down", 6.0)), view_turn_deg, delta)


func _walk() -> void:
	var here := Vector2(player.global_position.x, player.global_position.z)
	walked = _far_near(here)
	for place: Dictionary in _stops:
		if not place.get("seen", false) and absf(float(place.far) - walked) < 1.5:
			_arrive(place)
			return
	if walked > length() - 1.2 and _direction > 0.0 or walked < 1.2 and _direction < 0.0:
		_turn_back()
		return
	var goal: Vector2 = _point(walked + aims_ahead * _direction) - here
	player.led = Vector3(goal.x, 0.0, goal.y).normalized()


func _arrive(place: Dictionary) -> void:
	_stop = place
	place.seen = true
	mode = Mode.VIEW
	_waited = 0.0
	_let_go()
	arrived_at.emit(place)


func _leave_view() -> void:
	if walked > length() - 3.0 and _direction > 0.0:
		_turn_back()
	else:
		go_on()


## At an end one rests; whoever is led on walks back.
func _turn_back() -> void:
	_direction = -_direction
	for place: Dictionary in _stops:
		place.seen = absf(float(place.far) - walked) < 6.0
	stop()


func _offer() -> void:
	if _waited < offer_wait or player.velocity.length() > 0.3:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	if _line[_nearest(here)].distance_to(here) > offer_reach:
		return
	Prompt.offer("walk on by itself")
	if Input.is_action_just_pressed(&"interact"):
		walked = _far[_nearest(here)]
		_pass_stops_here()
		go_on()


func _let_go() -> void:
	player.led = Vector3.ZERO
	player.speed_limit = INF


func _pass_stops_here() -> void:
	for place: Dictionary in _stops:
		place.seen = absf(float(place.far) - walked) < 6.0


# --- The view -----------------------------------------------------------------------

## Turns softly: begins slowly, ends slowly, and never against the hand.
func _turn_to(yaw: float, pitch: float, fastest_deg: float, delta: float) -> void:
	if float(rig.get("idle")) < hand_rests:
		_turning = Vector2.ZERO
		return
	var fastest: float = deg_to_rad(fastest_deg)
	var goal := Vector2(angle_difference(float(rig.get("yaw")), yaw), pitch - float(rig.get("pitch")))
	goal = Vector2(clampf(goal.x * 0.8, -fastest, fastest), clampf(goal.y * 0.8, -fastest * 0.5, fastest * 0.5))
	_turning = _turning.lerp(goal, 1.0 - exp(-1.6 * delta))
	rig.set("yaw", wrapf(float(rig.get("yaw")) + _turning.x * delta, -PI, PI))
	rig.set("pitch", float(rig.get("pitch")) + _turning.y * delta)


func _yaw_ahead() -> float:
	var there: Vector2 = _point(walked + looks_ahead * _direction) - _point(walked)
	return atan2(-there.x, -there.y) if there.length() > 0.5 else float(rig.get("yaw"))


# --- Along the line ------------------------------------------------------------------

func _point(far: float) -> Vector2:
	var i: int = clampi(_far.bsearch(clampf(far, 0.0, length())), 1, _line.size() - 1)
	return _line[i - 1].lerp(_line[i], clampf((far - _far[i - 1]) / maxf(_far[i] - _far[i - 1], 0.001), 0.0, 1.0))


func _nearest(here: Vector2) -> int:
	var best: int = 0
	for i: int in _line.size():
		if _line[i].distance_squared_to(here) < _line[best].distance_squared_to(here):
			best = i
	return best


## How far along the way a spot is, looking only at the way close by.
func _far_near(here: Vector2) -> float:
	var middle: int = clampi(_far.bsearch(walked), 1, _line.size() - 1)
	var best: float = INF
	var far: float = walked
	for i: int in range(maxi(middle - 8, 1), mini(middle + 9, _line.size())):
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(here, _line[i - 1], _line[i])
		var away: float = on.distance_squared_to(here)
		if away < best:
			best = away
			far = _far[i - 1] + on.distance_to(_line[i - 1])
	return far
