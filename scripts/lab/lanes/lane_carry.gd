extends LabLane
## Carrying and throwing: a heavy barrel in front of a tall tower, and tables
## that never become empty.

const TABLE_HIGH: float = 0.78
const TABLES: float = -6.4
## The camera looks over the right shoulder: straight ahead one aims a little to the right.
const TOWER := Vector3(0.65, 0.0, -14.0)
## Seconds until a new thing stands where one has been taken away.
const AGAIN: float = 1.0
## So many things may lie about.
const LEFT_OVER: int = 12

## When so many boxes have fallen the ground shakes, the second time more.
const CRASHES: Array[int] = [5, 13]

## Where which thing stands.
const PLACES: Array[Array] = [
	["barrel", Vector3(0.0, 0.0, -5.4)], ["barrel", Vector3(-1.0, 0.0, -6.4)], ["barrel", Vector3(1.0, 0.0, -6.4)],
	["stone", Vector3(-3.9, TABLE_HIGH, TABLES)], ["stone", Vector3(-3.4, TABLE_HIGH, TABLES)],
	["snowball", Vector3(-2.9, TABLE_HIGH, TABLES)], ["snowball", Vector3(-2.4, TABLE_HIGH, TABLES)],
	["jug", Vector3(2.4, TABLE_HIGH, TABLES)], ["jug", Vector3(2.9, TABLE_HIGH, TABLES)], ["jug", Vector3(3.4, TABLE_HIGH, TABLES)],
	["hen", Vector3(4.1, TABLE_HIGH, TABLES)],
]

var _on_place: Array[Carried] = []
var _empty_for: Array[float] = []
var _about: Array[Carried] = []
var _boxes: Array[LabBox] = []
var _crashes: int = 0


func _init() -> void:
	id = &"carry"
	title = "Carrying and throwing"
	title_de = "Tragen und werfen"
	card = &"throwing"
	long = 34.0


func furnish() -> void:
	for x: float in [-3.2, 3.2]:
		LabParts.box(self, Vector3(x, TABLE_HIGH - 0.06, TABLES), Vector3(2.4, 0.06, 0.7))
		for side: float in [-1.05, 1.05]:
			LabParts.box(self, Vector3(x + side, 0, TABLES), Vector3(0.08, TABLE_HIGH - 0.06, 0.6), LabParts.GREY)
	# Shelf with jugs, and something behind it all, so that nothing flies too far.
	for y: float in [0.9, 1.7]:
		LabParts.box(self, Vector3(4.9, y, -17.0), Vector3(3.4, 0.06, 0.4), LabParts.GREY)
	for x: float in [3.2, 6.6]:
		LabParts.box(self, Vector3(x, 0, -17.0), Vector3(0.1, 1.76, 0.4), LabParts.GREY)
	LabParts.box(self, Vector3(0, 0, -long + 2.0), Vector3(15.0, 4.0, 0.3))


func put_up_loose(to: Node3D) -> void:
	_on_place.clear()
	_empty_for.clear()
	_about.clear()
	_boxes.clear()
	_crashes = 0
	for place: Array in PLACES:
		_on_place.append(_new_thing(to, place))
		_empty_for.append(0.0)
	# The tower: two boxes a storey, laid crosswise, an orange one on top.
	const HIGH: float = 0.42
	for storey: int in 9:
		for side: float in [-0.23, 0.23]:
			var across: bool = storey % 2 == 0
			_box(to, Vector3(0.44, HIGH, 0.92) if across else Vector3(0.92, HIGH, 0.44), TOWER + Vector3(side if across else 0.0, HIGH * (storey + 0.5), 0.0 if across else side))
	_box(to, Vector3(0.5, 0.5, 0.5), TOWER + Vector3(0, HIGH * 9.0 + 0.25, 0), LabParts.ACCENT)
	# A low pyramid on the left.
	for row: int in 4:
		for i: int in 4 - row:
			_box(to, Vector3(0.5, 0.5, 0.5), Vector3(-5.0 + (i - (3 - row) * 0.5) * 0.53, 0.5 * (row + 0.5), -17.0), LabParts.ACCENT if row == 3 else LabParts.WHITE)
	for x: float in [-2.6, 2.6]:
		var straw := StrawMan.new()
		straw.position = Vector3(x, 0, -11.5)
		to.add_child(straw)
	for y: float in [0.96, 1.76]:
		for i: int in 4:
			var jug := Jug.new()
			jug.position = Vector3(3.7 + i * 0.8, y, -17.0)
			to.add_child(jug)


func versions() -> Array[Dictionary]:
	return [{id = &"throw", title = "A: Aim and throw", title_de = "A: Zielen und werfen"},
		{id = &"quick", title = "B: Throw at once", title_de = "B: Sofort werfen"},
		{id = &"careful", title = "C: Careful", title_de = "C: Vorsichtig"}]


func chosen() -> StringName:
	return PlayWays.of(TwoHands.CARRYING, TwoHands.WAYS[0])


func choose_version(version: StringName) -> void:
	PlayWays.choose(TwoHands.CARRYING, version)


func leave(who: Player) -> void:
	_empty_hands(who)


func put_back() -> void:
	_empty_hands(player())
	for heap: Node in get_tree().get_nodes_in_group(&"shards"):
		heap.queue_free()
	super()


func numbers() -> Array:
	return [["boxes", "%d / %d" % [_down(), _boxes.size()]]]


func _down() -> int:
	return _boxes.filter(func(box: LabBox) -> bool: return is_instance_valid(box) and box.is_down()).size()


## A deep rumble, dust, and a little shake for hand and eye.
func _crash() -> void:
	var much: float = 0.55 + 0.45 * _crashes
	_crashes += 1
	var foot: Vector3 = to_global(TOWER)
	SkillSounds.play(self, &"stones_fall", foot, 3.0 + 4.0 * much, 0.42)
	SkillSounds.play(self, &"far_rockfall", foot, 6.0 * much, 0.6, 2.5)
	WoodChips.burst(self, foot + Vector3.UP * 0.3, Vector3.UP, WoodChips.Shape.DUST, Color(0.90, 0.91, 0.93), 26, 2.6, 2.4, 85.0, 1.1)
	player().hands.felt.emit(0.8 * much, 0.35)
	player().get_node(^"CameraRig").call(&"quake", much)


func _process(delta: float) -> void:
	if hall.current == id and _crashes < CRASHES.size() and _down() >= CRASHES[_crashes]:
		_crash()
	for i: int in _on_place.size():
		var thing: Carried = _on_place[i] if is_instance_valid(_on_place[i]) else null
		if thing != null and thing.state == Carried.State.STANDS and thing.global_position.distance_to(to_global(PLACES[i][1])) < 0.3:
			continue
		if thing != null and thing.state == Carried.State.HELD:
			continue
		_empty_for[i] += delta
		if _empty_for[i] < AGAIN:
			continue
		_empty_for[i] = 0.0
		if thing != null:
			_about.append(thing)
		_on_place[i] = _new_thing(_loose, PLACES[i])
	while _about.size() > LEFT_OVER:
		var old: Variant = _about.pop_front()
		if is_instance_valid(old) and (old as Carried).state != Carried.State.HELD:
			(old as Carried).queue_free()


func _new_thing(to: Node3D, place: Array) -> Carried:
	var thing: Carried
	match place[0]:
		"barrel": thing = Throwable.new(Throwable.Kind.BARREL)
		"stone": thing = Throwable.new(Throwable.Kind.STONE)
		"snowball": thing = Throwable.new(Throwable.Kind.SNOWBALL)
		"hen": thing = LiveHen.new()
		_: thing = Jug.new()
	thing.position = place[1]
	to.add_child(thing)
	return thing


func _box(to: Node3D, size: Vector3, at: Vector3, tone: Color = LabParts.WHITE) -> void:
	var box := LabBox.new(size, at, tone)
	to.add_child(box)
	_boxes.append(box)


func _empty_hands(who: Player) -> void:
	for hand: int in 2:
		who.hands.drop(hand)
