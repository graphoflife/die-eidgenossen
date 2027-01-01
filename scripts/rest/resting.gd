class_name Resting
extends Skill
## Sitting down, sitting, getting up again. Works on made seats, stones, logs
## and the ground. The camera looks for a beautiful picture, time may run, the
## body changes its attitude now and then. Any step ends it.

signal seated
signal stood_up

enum Phase {GO, DOWN, SIT, UP}

@export var down_seconds: float = 1.15
@export var up_seconds: float = 0.95
## Seconds between two changes of attitude.
@export var change_least: float = 11.0
@export var change_most: float = 24.0
## Seconds until the camera shows another picture.
@export var frame_seconds: float = 32.0
## Game hours that pass in one second while time runs.
@export var hours_per_second: float = 0.22
## Nobody walks longer than this to a seat, seconds.
@export var longest_way: float = 4.0

const SITTING: Array = [[&"use", "sit differently"], [&"aim", "hold: let time pass"], [&"rest", "get up"]]

var place: SeatFinder.Place
var phase: Phase = Phase.GO
var pose := RestPose.new()

var _time: float = 0.0
var _next_change: float = 7.0
var _next_frame: float = 0.0
var _from := Vector3.ZERO
var _haste: float = 0.0
var _order: Array[StringName] = []
var _tools: Whittling
var _survival: Survival
var _asked_up: bool = false


func _init(where: SeatFinder.Place) -> void:
	place = where


func _begin() -> void:
	_survival = player.get_node("Survival")
	pose.seat = place.height
	pose.back = place.back
	pose.sword_up = 1.05 if pose.sits_low() else 0.62
	motion.seated = pose
	_from = player.global_position


func holds_body() -> bool:
	return true


## Getting up takes its time, so the key only asks for it.
func _process(delta: float) -> void:
	if player == null or is_queued_for_deletion():
		return
	_time += delta
	match phase:
		Phase.GO:
			_walk_there()
		Phase.DOWN:
			_go_down(delta)
		Phase.SIT:
			_sit(delta)
		Phase.UP:
			_go_up(delta)


func get_up() -> void:
	if phase == Phase.GO:
		player.put_away()
	elif phase == Phase.SIT:
		_enter(Phase.UP)
		rig.call("end_frame")
		_stop_tools()
	elif phase == Phase.DOWN:
		_asked_up = true


func _enter(next: Phase) -> void:
	phase = next
	_time = 0.0


# --- There and down -------------------------------------------------------------

func _walk_there() -> void:
	var goal: Vector3 = place.around[0] if not place.around.is_empty() else place.foot
	var way: Vector3 = goal - player.global_position
	way.y = 0.0
	if not place.around.is_empty() and way.length() < 0.30:
		place.around.remove_at(0)
		return
	if Input.is_action_just_pressed(&"put_away") or _time > 0.4 and _keys_ask():
		player.put_away()
		return
	var there: bool = place.around.is_empty() and way.length() < 0.16
	if there or _time > longest_way:
		player.led = Vector3.ZERO
		if way.length() > 0.55:
			Prompt.tell("No way to sit down here", 2.0)
			player.put_away()
			return
		player.rooted = true
		player.facing = atan2(-place.view.x, -place.view.z)
		_from = player.global_position
		_enter(Phase.DOWN)
		return
	player.led = way.normalized() * clampf(way.length() * 1.6, 0.22, 0.75)


func _go_down(delta: float) -> void:
	# First the turn, then the way down.
	var off: float = absf(angle_difference(figure.rotation.y, player.facing))
	if pose.down <= 0.0 and off > 0.5 and _time < 1.2:
		return
	pose.down = minf(pose.down + delta / down_seconds, 1.0)
	_take_place(smoothstep(0.0, 0.5, pose.down))
	_hold_pose()
	rig.set("sunk", smoothstep(0.0, 1.0, pose.down) * _how_low())
	if pose.down >= 1.0:
		sound(&"lift_grass" if pose.sits_low() else &"gear", player.global_position, -14.0, 0.8)
		_enter(Phase.SIT)
		seated.emit()
		if _asked_up:
			get_up()
		else:
			Prompt.hints(SITTING, 4.5)


## The last hand's breadth to the right spot; the ground carries.
func _take_place(share: float) -> void:
	var at: Vector3 = _from.lerp(place.foot, share)
	player.global_position = Vector3(at.x, player.global_position.y, at.z)
	player.velocity = Vector3(0, player.velocity.y, 0)


func _how_low() -> float:
	return lerpf(0.86, 0.46, smoothstep(0.0, 0.5, place.height))


func _hold_pose() -> void:
	motion.act = &"rest"
	motion.act_time = pose.down
	player.sneaking = false


# --- Sitting --------------------------------------------------------------------

func _sit(delta: float) -> void:
	_hold_pose()
	if place.fire != null and is_instance_valid(place.fire):
		var to: Vector3 = figure.to_local(place.fire.global_position) - Vector3(0, 0, pose.back)
		pose.toward_fire = clampf(atan2(-to.x, -to.z), -1.0, 1.0)
	_look()
	_let_time_pass(delta)
	_next_change -= delta
	if pressed() and _time > 0.4:
		_next_attitude()
	elif _next_change < 0.0:
		_next_attitude()
	_next_frame -= delta
	if _next_frame < 0.0:
		_next_frame = frame_seconds
		rig.set("frame", ViewFrame.find(player, player.global_position + Vector3.UP * (1.62 - _how_low()), place.view, burning_fire(), rig.get("frame")))
	if _tools != null:
		_tools.work(delta, self)
	if _time > 0.5 and (_keys_ask() or Input.is_action_just_pressed(&"put_away")):
		get_up()


func _keys_ask() -> bool:
	return Input.is_action_just_pressed(&"rest") or Input.is_action_just_pressed(&"jump") and not Reading.takes(&"jump") or Input.is_action_just_pressed(&"roll") \
			or Input.is_action_just_pressed(&"move_forward") or Input.is_action_just_pressed(&"move_back") \
			or Input.is_action_just_pressed(&"move_left") or Input.is_action_just_pressed(&"move_right")


func burning_fire() -> Node3D:
	if place.fire == null or not is_instance_valid(place.fire):
		return null
	return place.fire if not place.fire is CampFire or (place.fire as CampFire).burns() else null


## Free for a moment, the eyes wander over the land or into the fire.
func _look() -> void:
	var t: float = _time
	var wide := Vector2(0.55 * sin(t * 0.19) * sin(t * 0.07 + 1.0), 0.06 * sin(t * 0.23))
	if burning_fire() != null:
		wide = wide.lerp(Vector2(pose.toward_fire, -0.32), 0.65 + 0.3 * sin(t * 0.13))
	motion.look_at = wide
	motion.look_weight = 1.0


func _let_time_pass(delta: float) -> void:
	_haste = move_toward(_haste, 1.0 if Input.is_action_pressed(&"aim") else 0.0, delta * 0.7)
	var fast: float = _haste * _haste * hours_per_second
	if DayClock.running and fast > 0.0:
		DayClock.set_hours(DayClock.hours + fast * delta)
	# One second is one minute of the day's clock as usual.
	_survival.pace = 1.0 + fast * 60.0
	if place.fire is CampFire:
		(place.fire as CampFire).pace = _survival.pace


## Fits place, weather and hour; every attitude once before one comes again.
func _next_attitude() -> void:
	_next_change = randf_range(change_least, change_most)
	if _order.is_empty():
		_order = fitting()
		_order.shuffle()
		if _order[0] == pose.attitude():
			_order.push_back(_order.pop_front())
	take(_order.pop_front())


func fitting() -> Array[StringName]:
	var list: Array[StringName] = [&"calm", &"elbows", &"legs_out", &"stretch", &"whittle"]
	var warm: bool = _survival.felt_temperature > 9.0
	if burning_fire() != null:
		list.append_array([&"warm", &"rub"])
		list.erase(&"legs_out")
	elif warm and Weather.rainfall_at(player.global_position.y) < 0.05:
		list.append(&"sky")
	if not warm and burning_fire() == null:
		list.append(&"rub")
		list.erase(&"legs_out")
	if warm and DayClock.hours > 12.0:
		list.append(&"doze")
	return list


func take(what: StringName) -> void:
	_stop_tools()
	pose.change(what)
	if what == &"stretch":
		_next_change = 5.4
	elif what == &"whittle":
		_tools = Whittling.new()
		add_child(_tools)


func _stop_tools() -> void:
	if _tools != null:
		_tools.queue_free()
		_tools = null
		motion.grips = []
		motion.grip_weight = Vector2.ZERO


# --- Up again -------------------------------------------------------------------

func _go_up(delta: float) -> void:
	if pose.attitude() != &"calm" and pose.down >= 1.0:
		pose.change(&"calm")
	_survival.pace = 1.0
	pose.down = maxf(pose.down - delta / up_seconds, 0.0)
	_hold_pose()
	rig.set("sunk", smoothstep(0.0, 1.0, pose.down) * _how_low())
	if pose.down <= 0.0:
		stood_up.emit()
		player.put_away()


func _end() -> void:
	rig.set("sunk", 0.0)
	rig.call("end_frame")
	_survival.pace = 1.0
	if place.fire is CampFire:
		(place.fire as CampFire).pace = 1.0
	motion.act = &""
