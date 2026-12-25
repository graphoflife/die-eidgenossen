extends LabLane
## The horse: fences of growing height, up a ramp, over a gap and down again,
## posts to weave through, and somebody who stands in the way.

const FENCES: Array[float] = [0.5, 0.8, 1.1, 1.4]
const FIRST: float = -24.0
const APART: float = 17.0
const TOP: float = 4.0
const UP: float = 30.0
const DOWN: float = 45.0
const GAP: float = 4.0
const BROAD: float = 9.0
const KINDS: Array[Dictionary] = [{"id": &"playful", "title": "A: Playful", "title_de": "A: Verspielt"},
	{"id": &"middle", "title": "B: Middle", "title_de": "B: Mittel"}, {"id": &"real", "title": "C: Real", "title_de": "C: Echt"}]

var horse: Horse

var _highest: float = 0.0
var _horses := Spare.new(func() -> Node: return Horse.new())
var _people := Spare.new(func() -> Node: return Figure.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_horses.drop()
		_people.drop()


func _init() -> void:
	id = &"horse"
	title = "Horse"
	title_de = "Pferd"
	card = &"riding"
	long = 200.0
	wide = 30.0


func furnish() -> void:
	_horses.make()
	_people.make()
	var z: float = FIRST
	for high: float in FENCES:
		_fence(high, z)
		z -= APART
	# Up, over the gap, down.
	z -= 6.0
	z = _ramp(z, UP, 1.0)
	LabParts.box(self, Vector3(0, 0, z - 6.0), Vector3(BROAD, TOP, 12.0))
	z -= 12.0
	LabParts.floor_words(self, "%.0f m" % GAP, Vector3(0, 0, z - GAP * 0.5), 0.8)
	z -= GAP
	LabParts.box(self, Vector3(0, 0, z - 5.0), Vector3(BROAD, TOP, 10.0))
	z = _ramp(z - 10.0, DOWN, -1.0)
	# Posts to weave through.
	z -= 14.0
	for i: int in 5:
		LabParts.box(self, Vector3(2.0 if i % 2 == 0 else -2.0, 0, z - i * 8.0), Vector3(0.16, 2.4, 0.16), LabParts.GREY)


func _fence(high: float, z: float) -> void:
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(side * BROAD * 0.5, 0, z), Vector3(0.18, high + 0.25, 0.18), LabParts.GREY)
	LabParts.box(self, Vector3(0, high - 0.16, z), Vector3(BROAD, 0.16, 0.10))
	LabParts.box(self, Vector3(0, high * 0.45 - 0.08, z), Vector3(BROAD, 0.14, 0.08))
	LabParts.floor_words(self, "%.1f m" % high, Vector3(BROAD * 0.5 + 1.2, 0, z), 0.5)


## Gives back where it ends. way: 1 = up, -1 = down.
func _ramp(z: float, steep: float, way: float) -> float:
	var angle: float = deg_to_rad(steep)
	var run: float = TOP / sin(angle)
	var flat: float = cos(angle) * run
	var middle := Vector3(0, TOP * 0.5, z - flat * 0.5)
	var out := Vector3(0, cos(angle), way * sin(angle)) * 0.15
	# The foot of a box is its underside, turned with it.
	LabParts.box(self, middle - out * 2.0, Vector3(BROAD, 0.3, run), LabParts.WHITE, Vector3(way * angle, 0, 0))
	LabParts.floor_words(self, "%d°" % int(steep), Vector3(BROAD * 0.5 + 1.2, 0, z - flat * 0.5), 0.5)
	return z - flat


func _ready() -> void:
	super()
	# Built just now, inside the scene, it stands there already.
	if horse == null:
		_put_up()


## Not on the other core: the horse asks for the floor of this place.
func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	horse = _horses.take() as Horse
	# Before it is in the scene: where it wakes up is its home.
	horse.position = Vector3(1.8, 0.05, -7.5)
	horse.rotation.y = 0.9
	_loose.add_child(horse)
	var man := _people.take() as Figure
	man.position = Vector3(0, 0, -long + 12.0)
	_loose.add_child(man)


func put_back() -> void:
	var who: Player = player()
	if who != null and who.other_way is Riding:
		who.on_foot()
	super()
	if who != null and hall.current == id:
		OwnHorse.of(who).adopt(horse)


func arrive(who: Player) -> void:
	_highest = 0.0
	if not who.other_way is Riding:
		OwnHorse.of(who).adopt(horse)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return KINDS[Levels.of(Horse.LEVEL)].id


func choose_version(version: StringName) -> void:
	for i: int in KINDS.size():
		if KINDS[i].id == version:
			Levels.choose(Horse.LEVEL, i as Levels.Kind)


func numbers() -> Array:
	if not is_instance_valid(horse):
		return []
	_highest = maxf(_highest, horse.global_position.y - global_position.y)
	return [["speed", "%.1f m/s" % horse.speed], ["highest", "%.1f m" % _highest]]
