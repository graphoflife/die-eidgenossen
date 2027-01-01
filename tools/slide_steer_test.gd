extends Node
## Open tools/slide_steer_test.tscn and press F6, also with --headless --fixed-fps 60. Does everything that slides
## answer at once and softly? On the lab hill a key is pressed at several speeds, held, turned to the other side and
## let go; measured is how quickly the way follows. Numbers for tuning, with limits so that it stays that way.

const DOWN: float = 92.0
const HOLD: float = 1.1
## Longest time until a turn is half there, seconds; and how long it may still turn after letting go.
@export var half_there: float = 0.30
@export var still_turns: float = 0.45
@export var speeds: Dictionary[StringName, Array] = {&"alpine": [3.0, 8.0, 15.0, 24.0], &"old": [3.0, 7.0, 13.0], &"sledge": [3.0, 6.0, 11.0]}

var _player: Player
var _lane: LabLane
var _failures: int = 0
var _sledge: HornSledge


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	var main: Node = (load(Journey.SCENES[&"lab"]) as PackedScene).instantiate()
	add_child(main)
	_player = main.get_node(^"Player")
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	for i: int in 5:
		await get_tree().process_frame
	hall.go_to(&"snow")
	await _wait(1.5)
	_lane = hall.lane(&"snow")
	for what: StringName in speeds:
		for speed: float in speeds[what]:
			await _measure(what, speed)
	print("slide steer test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _measure(what: StringName, speed: float) -> void:
	_player.on_foot()
	if is_instance_valid(_sledge):
		_sledge.queue_free()
	_player.put_at(Vector3(_lane.position.x - 4.0, LabHill.height(-4.0, DOWN) + 0.05, LabHill.z_of(DOWN)), PI)
	await get_tree().physics_frame
	_player.velocity = Vector3(0, -0.3, 1) * speed
	match what:
		&"alpine": _player.go_by(AlpineSkiing.new(false, SkiOutfit.Kind.JACKET))
		&"old": _player.go_by(Skiing.new())
		&"sledge":
			_sledge = HornSledge.new()
			var ride := Sledging.new(_sledge)
			_player.go_by(ride)
			ride.seat = 1.0
			ride.state = Sledging.State.RIDE
	_player.velocity = Vector3(0, -0.3, 1) * speed
	await _wait(0.15)
	var one: PackedFloat32Array = await _rates(&"move_right", HOLD)
	Input.action_release(&"move_right")
	var other: PackedFloat32Array = await _rates(&"move_left", HOLD)
	Input.action_release(&"move_left")
	var free: PackedFloat32Array = await _rates(&"", 0.8)
	var most: float = 0.0
	for rate: float in one:
		most = maxf(most, -rate)
	var half: float = _first(one, func(rate: float) -> bool: return -rate > most * 0.5)
	var nearly: float = _first(one, func(rate: float) -> bool: return -rate > most * 0.9)
	var turned: float = _first(other, func(rate: float) -> bool: return rate > most * 0.5)
	var ends: float = _first(free, func(rate: float) -> bool: return absf(rate) < most * 0.25)
	var jerk: float = 0.0
	for i: int in range(1, one.size()):
		jerk = maxf(jerk, absf(one[i] - one[i - 1]) / maxf(most, 0.01))
	var fine: bool = half <= half_there and ends <= still_turns
	_failures += int(not fine)
	print("%s  %s %2.0f m/s: %3.0f degrees a second, half after %.2f s, nearly all after %.2f s; to the other side %.2f s, straight again %.2f s, biggest step %.0f %%" % [
		"ok  " if fine else "FAIL", what, speed, rad_to_deg(most), half, nearly, turned, ends, jerk * 100.0])


## How quickly the way turns to the left in every physics step, radians a second.
func _rates(key: StringName, seconds: float) -> PackedFloat32Array:
	if key != &"":
		Input.action_press(key)
	var found := PackedFloat32Array()
	var before: float = _heading()
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		await get_tree().process_frame
		var now: float = _heading()
		found.append(angle_difference(before, now) * 60.0)
		before = now
	return found


func _heading() -> float:
	return (_player.get_node(^"Body") as Node3D).global_rotation.y


func _first(rates: PackedFloat32Array, holds: Callable) -> float:
	for i: int in rates.size():
		if holds.call(rates[i]):
			return i / 60.0
	return 9.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
