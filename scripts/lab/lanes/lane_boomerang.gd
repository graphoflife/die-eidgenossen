extends LabLane
## The boomerang: five goals in a half round, small things out of reach on a
## pillar and across a gap, people, and discs behind walls for whoever steers.

const KINDS: Array[Dictionary] = [{"id": Boomeranging.MARKS, "title": "A: Hold and mark", "title_de": "A: Halten und Ziele wählen"}, {"id": Boomeranging.STEERS, "title": "B: Hold and steer", "title_de": "B: Halten und lenken"}]
const ROUND := Vector2(-3.6, -9.5)
const PILLAR := Vector3(4.6, 3.2, -12.0)
const PEOPLE: Array[Vector2] = [Vector2(2.4, -18.5), Vector2(4.2, -19.6), Vector2(6.0, -18.3)]
const DISCS: Array[Vector3] = [Vector3(-6.0, 1.7, -17.2), Vector3(-1.4, 1.7, -20.4), Vector3(-5.0, 3.6, -24.0)]
const WALLS: Array[Vector3] = [Vector3(-6.0, 2.6, -15.6), Vector3(-1.4, 2.6, -18.8)]

var _straw: Array[StrawMan] = []
var _discs: Array[TargetDisc] = []
var _hits: int = 0
var _brought: int = 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	id = &"boomerang"
	title = "Boomerang"
	title_de = "Bumerang"
	card = &"boomerang"
	long = 36.0
	_rng.seed = 11


func furnish() -> void:
	LabParts.box(self, Vector3(PILLAR.x, 0, PILLAR.z), Vector3(1.6, PILLAR.y, 1.6))
	for at: Vector3 in WALLS:
		LabParts.box(self, Vector3(at.x, 0, at.z), Vector3(2.6, at.y, 0.4))
	for at: Vector3 in DISCS:
		LabParts.box(self, Vector3(at.x, 0, at.z - 0.25), Vector3(0.14, at.y, 0.14), LabParts.GREY)


func put_up_loose(to: Node3D) -> void:
	_straw.clear()
	_discs.clear()
	_hits = 0
	_brought = 0
	for i: int in 5:
		var turn: float = PI * (0.08 + 0.21 * i)
		var one := StrawMan.new()
		one.position = Vector3(ROUND.x + cos(turn) * 2.6, 0, ROUND.y - sin(turn) * 2.2)
		to.add_child(one)
		_straw.append(one)
	for at: Vector3 in DISCS:
		var disc := TargetDisc.new()
		disc.position = at
		to.add_child(disc)
		_discs.append(disc)
	for x: float in [-0.35, 0.35]:
		var stone := Throwable.new(Throwable.Kind.STONE)
		stone.position = PILLAR + Vector3(x, 0, 0.2)
		to.add_child(stone)
	var crystal: LoosePiece = LoosePiece.crystal(0.12)
	crystal.position = PILLAR + Vector3(0, 0.3, -0.3)
	to.add_child(crystal)
	for at: Vector2 in PEOPLE:
		var one: Figure = Fighters.make(Fighters.Kind.ROBBER, _rng)
		one.position = Vector3(at.x, 0, at.y)
		one.rotation.y = PI
		one.ready.connect(func() -> void: one.wake().stays = true)
		to.add_child(one)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(Boomeranging.LEVEL, Boomeranging.MARKS)


func choose_version(version: StringName) -> void:
	PlayWays.choose(Boomeranging.LEVEL, version)


func arrive(who: Player) -> void:
	who.gear.choose(&"boomerang")
	if not who.gear.drawn:
		who.gear.draw()


## The tool may be drawn anew at any time.
func _process(_delta: float) -> void:
	if hall == null or hall.current != id:
		return
	var skill := player().skill as Boomeranging
	if skill != null and not skill.caught.is_connected(_count_brought):
		skill.caught.connect(_count_brought)
		skill.thrown.connect(func(it: Boomerang) -> void: it.struck.connect(_count_hit))


func leave(who: Player) -> void:
	who.gear.sheathe()
	put_back()


func _count_hit(thing: Object, made_of: StringName) -> void:
	if made_of != Hit.MISSED and Hit.answers(thing) != null:
		_hits += 1


func _count_brought(things: Array[Node3D]) -> void:
	_brought += things.size()


func numbers() -> Array:
	return [["hits", str(_hits)], ["brought", str(_brought)]]
