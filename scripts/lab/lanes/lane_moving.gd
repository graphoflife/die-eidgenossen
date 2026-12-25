extends LabLane
## Moving heavy things. On the left: stack up to a high edge, then a stone on a
## slope with people and rock below. On the right: a beam for a gap, and a wheel
## that has to be stopped. How it is done, nobody asks.

const LEVEL: StringName = &"moving"
const HANDS: StringName = &"hands"
const HOIST: StringName = &"hoist"
const KINDS: Array[Dictionary] = [{"id": HANDS, "title": "A: By hand", "title_de": "A: Von Hand"}, {"id": HOIST, "title": "B: Hoist", "title_de": "B: Hebeseil"}]

## Task 1: the block with the high edge, near side and depth.
const EDGE := Vector3(-5.0, 4.1, -10.5)
const EDGE_DEEP: float = 4.0
## Task 2: middle, half its width, height, and z of its corners.
const RIGHT: float = 5.0
const HALF: float = 1.7
const HIGH: float = 1.9
const NEAR := Vector2(-11.5, -15.5)
const FAR := Vector2(-20.6, -25.0)
## Task 3: the wheel in its house, and the way beside it.
const WHEEL := Vector3(2.0, 0, -37.0)
const HOUSE_WIDE: float = 3.8
const HOUSE_DEEP: float = 8.4
const WAY_FROM: float = 2.7
const WAY_TO: float = 5.8
const GOAL_3 := Vector3(4.25, 0, -45.0)
## The slope on the left: top edge near and far, height, end.
const TOP := Vector2(-23.0, -26.5)
const TOP_HIGH: float = 3.0
const SLOPE_END: float = -33.5
const LEFT: float = -5.0
const PEOPLE: Array[Vector2] = [Vector2(-5.5, -35.0), Vector2(-4.4, -35.4)]

var _done: Array[bool] = [false, false, false]
var _wheel: TurningWheel
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	id = &"moving"
	title = "Moving things"
	title_de = "Dinge bewegen"
	card = &"moving"
	long = 52.0
	_rng.seed = 3


func furnish() -> void:
	LabParts.box(self, Vector3(EDGE.x, 0, EDGE.z - EDGE_DEEP * 0.5), Vector3(4.0, EDGE.y, EDGE_DEEP))
	LabParts.sign_at(self, "1", Vector3(EDGE.x, 3.2, EDGE.z + 0.02), 0.8)
	LabParts.wedge(self, RIGHT - HALF, RIGHT + HALF, NEAR.x + 5.0, 0.0, NEAR.x, HIGH)
	LabParts.wedge(self, RIGHT - HALF, RIGHT + HALF, NEAR.x, HIGH, NEAR.y, HIGH)
	LabParts.wedge(self, RIGHT - HALF, RIGHT + HALF, FAR.x, HIGH, FAR.y, HIGH)
	LabParts.wedge(self, RIGHT - HALF, RIGHT + HALF, FAR.y, HIGH, FAR.y - 4.5, 0.0)
	LabParts.floor_words(self, "2", Vector3(RIGHT, 0, (NEAR.y + FAR.x) * 0.5), 1.0)
	# The house hides the arms on their way back.
	LabParts.box(self, Vector3(WAY_FROM - HOUSE_WIDE * 0.5, 0, WHEEL.z), Vector3(HOUSE_WIDE, 2.6, HOUSE_DEEP))
	add_child(LabParts.slab(Vector3(WAY_FROM + 0.005, 0.92, WHEEL.z), Vector3(0.02, 0.95, 7.0), LabParts.GREY))
	LabParts.box(self, Vector3(WAY_TO + 0.2, 0, WHEEL.z), Vector3(0.4, 2.6, HOUSE_DEEP))
	LabParts.sign_at(self, "3", Vector3(WAY_FROM - HOUSE_WIDE * 0.5, 1.9, WHEEL.z + HOUSE_DEEP * 0.5 + 0.02), 0.8)
	LabParts.wedge(self, LEFT - 2.0, LEFT + 2.0, TOP.x + 5.5, 0.0, TOP.x, TOP_HIGH)
	LabParts.wedge(self, LEFT - 2.0, LEFT + 2.0, TOP.x, TOP_HIGH, TOP.y, TOP_HIGH)
	LabParts.wedge(self, LEFT - 2.0, LEFT + 2.0, TOP.y, TOP_HIGH, SLOPE_END, 0.0)
	for at: Vector3 in _goals():
		add_child(LabParts.slab(at + Vector3.UP * 0.02, Vector3(1.0, 0.03, 1.0), LabParts.ACCENT))


func _goals() -> Array[Vector3]:
	return [Vector3(EDGE.x, EDGE.y, EDGE.z - 2.2), Vector3(RIGHT, HIGH, FAR.x - 2.4), GOAL_3]


func put_up_loose(to: Node3D) -> void:
	_done = [false, false, false]
	for at: Vector3 in [Vector3(-6.3, 0.5, -6.6), Vector3(-4.6, 0.5, -7.4), Vector3(-3.2, 0.5, -8.6)]:
		_thing(to, HeavyThing.Kind.CRATE, at)
	_thing(to, HeavyThing.Kind.BARREL, Vector3(-1.4, 0.5, -10.0))
	_thing(to, HeavyThing.Kind.BARREL, Vector3(1.6, 0.5, -29.0))
	_thing(to, HeavyThing.Kind.CRATE, Vector3(3.4, 0.5, -31.4))
	_thing(to, HeavyThing.Kind.BEAM, Vector3(RIGHT, HIGH + 3.3, NEAR.y + 0.95))
	_thing(to, HeavyThing.Kind.CART, Vector3(0.2, 0.45, -14.0))
	var log_: HeavyThing = _thing(to, HeavyThing.Kind.LOG, Vector3(0.0, 0.3, -19.0))
	log_.rotation = Vector3(0, 0, PI * 0.5)
	_thing(to, HeavyThing.Kind.STONE, Vector3(LEFT, TOP_HIGH + 0.62, TOP.y + 1.6))
	to.add_child(RockWall.make(Vector3(LEFT, 0, SLOPE_END - 3.2), Vector3.FORWARD, 4.0, 2.4, 3.2))
	for at: Vector2 in PEOPLE:
		var one: Figure = Fighters.make(Fighters.Kind.ROBBER, _rng)
		one.position = Vector3(at.x, 0, at.y)
		one.rotation.y = PI
		to.add_child(one)
	_wheel = TurningWheel.new()
	_wheel.position = WHEEL
	# Wherever a crate stops it, one gets past on the right.
	_wheel.way_free = 0.63
	to.add_child(_wheel)


func _thing(to: Node3D, kind: HeavyThing.Kind, at: Vector3) -> HeavyThing:
	var one := HeavyThing.new(kind)
	one.position = at
	one.sleeping = true
	to.add_child(one)
	return one


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(LEVEL, HANDS)


func choose_version(version: StringName) -> void:
	PlayWays.choose(LEVEL, version)
	if hall != null and hall.current == id:
		_give(player())


func arrive(who: Player) -> void:
	_give(who)


## Whose hold is it now: HandMoving begins by itself beside a thing, Hoisting is the tool of B.
func _holds(who: Player) -> HeavyThing:
	if who.skill is HandMoving:
		return (who.skill as HandMoving).thing
	return (who.skill as Hoisting).thing if who.skill is Hoisting else null


func _give(who: Player) -> void:
	who.put_away()
	if chosen() == HOIST:
		who.gear.choose(&"hoist")
		who.gear.draw()


func leave(who: Player) -> void:
	who.put_away()
	put_back()


func _process(_delta: float) -> void:
	if hall == null or hall.current != id:
		return
	var at: Vector3 = to_local(player().global_position)
	var goals: Array[Vector3] = _goals()
	for i: int in goals.size():
		if not _done[i] and player().is_on_floor() and at.distance_to(goals[i]) < 0.9:
			_done[i] = true
			SkillSounds.play(self, &"gate_good", to_global(goals[i]), 0.0, 1.0)
			Rumble.hit(0.3)


func numbers() -> Array:
	var held: HeavyThing = _holds(player()) if hall != null and hall.current == id else null
	var all: Array = [["tasks", "%d / 3" % _done.count(true)]]
	if held != null:
		all.append(["weight", "%d kg" % int(held.mass)])
	return all
