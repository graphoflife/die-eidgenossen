class_name HuntField
extends Node3D
## Everything a hunt needs besides the hunter: the animals, what they can
## notice, the trail that leads to them and the one of a wounded animal.
## Lives only while somebody hunts.

const KINDS: Array[StringName] = [&"chamois", &"hare"]

@export var longest_step: float = 0.05

var sense := HuntSense.new()
var quarry: Quarry
## The way they went, and the one where they did not go.
var right_way := PackedVector2Array()
var wrong_way := PackedVector2Array()
var trail := GameTrail.new()
var flight := GameTrail.new()

var _sounds := LifeSounds.new()
var _drawn: int = 0


func _ready() -> void:
	add_child(_sounds)
	add_child(trail)
	add_child(flight)


## common: the way before the fork.
func begin(kind: StringName, common: PackedVector2Array, right: PackedVector2Array, wrong: PackedVector2Array, place: Vector3) -> void:
	end()
	right_way = common.duplicate()
	right_way.append_array(right)
	wrong_way = wrong
	quarry = _make(kind)
	quarry.sense = sense
	quarry.sounds = _sounds
	add_child(quarry)
	quarry.prepare()
	# The last sign stands right where it lies.
	quarry.lies_still.connect(func(at: Vector3) -> void: flight.mark(at))
	sense.update(self, 0.001)
	# As after a journey: they stand there at once, each at its own spot.
	sense.arrived = true
	quarry.call_up(place)
	sense.arrived = false
	trail.wipe()
	flight.wipe()
	_drawn = 0
	trail.along(right_way, quarry)
	set_process(true)


func end() -> void:
	set_process(false)
	if quarry != null:
		quarry.clear()
		quarry.queue_free()
		quarry = null
	if trail.is_inside_tree():
		trail.wipe()
		flight.wipe()


func _process(delta: float) -> void:
	if quarry == null or not sense.update(self, delta):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	sense.sneaking = player != null and player.sneaking
	var steps: int = clampi(ceili(delta / longest_step), 1, 10)
	for i: int in steps:
		quarry.live(delta / steps)
	while _drawn < quarry.trail.size() - 1:
		flight.walk(quarry.trail[_drawn], quarry.trail[_drawn + 1], quarry, true, 1.7)
		_drawn += 1


func _exit_tree() -> void:
	if quarry != null:
		quarry.clear()


static func _make(kind: StringName) -> Quarry:
	var it := Quarry.new()
	if kind == &"hare":
		it.title = "hare"
		_set_up(it, {group_min = 1, group_max = 1, size_min = 1.05, size_max = 1.12, fine_until = 24.0, walk_pace = 0.7, run_pace = 8.5, leap = 0.16, rise = 0.62, crouch = 0.75, doubles_back = true,
			ambles = true, spread = 1.0, roam = 6.0, alert = 24.0, eyes = -0.92, eye_height = 0.34, lies_high = 0.06, flight_metres = Vector2(45.0, 65.0), flight_pace = 4.6,
			print_kind = 5, print_size = Vector2(0.034, 0.062), print_step = Vector2(0.055, 0.30)})
	else:
		_set_up(it, {group_min = 2, group_max = 3, fine_until = 45.0, walk_pace = 0.7, run_pace = 9.0, leap = 0.38, spread = 6.0, roam = 9.0, alert = 50.0})
	it.shyness = 40.0
	it.add_skin(kind)
	return it


static func _set_up(it: Quarry, values: Dictionary) -> void:
	for key: StringName in values:
		it.set(key, values[key])
