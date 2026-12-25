extends LabLane
## Bombs: people who take it with patience, a tower of boxes, bombs that light
## each other, two trees, and at the end a way closed by rock.

const KINDS: Array[Dictionary] = [{"id": Bomb.FUSE, "title": "A: After two seconds", "title_de": "A: Nach zwei Sekunden"}, {"id": Bomb.LANDS, "title": "B: Where it lands", "title_de": "B: Wo sie aufschlägt"}]
const PEOPLE: Array[Vector2] = [Vector2(-5.6, -12.5), Vector2(-4.4, -13.4), Vector2(-3.4, -12.3)]
const TOWER := Vector2(4.6, -13.0)
const BOX: float = 0.6
const ROW: float = -22.0
const TREES: Array[Array] = [["birch", Vector2(-6.0, -21.5), 8.0], ["beech", Vector2(-3.6, -23.0), 9.0]]
const WALL_AT: float = -31.0
const WAY_WIDE: float = 3.2
const HIGH: float = 3.0
const DEEP: float = 5.4
const SIDE: float = 5.4
const MOST: int = 10

var _wall: RockWall
var _boxes: Array[LabBox] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	id = &"bomb"
	title = "Bombs"
	title_de = "Bomben"
	card = &"bomb"
	long = 46.0
	_rng.seed = 7


func furnish() -> void:
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(side * (WAY_WIDE + SIDE) * 0.5, 0, WALL_AT - DEEP * 0.5), Vector3(SIDE, HIGH, DEEP))
	add_child(LabParts.slab(Vector3(0, 0.02, WALL_AT - DEEP - 1.5), Vector3(WAY_WIDE, 0.04, 0.3), LabParts.ACCENT))


func put_up_loose(to: Node3D) -> void:
	_boxes.clear()
	for at: Vector2 in PEOPLE:
		var one: Figure = Fighters.make(Fighters.Kind.MERCENARY, _rng)
		one.position = Vector3(at.x, 0, at.y)
		one.rotation.y = PI + _rng.randf_range(-0.4, 0.4)
		one.ready.connect(func() -> void: one.wake().stays = true)
		to.add_child(one)
	for row: int in 4:
		for i: int in 4 - row:
			var box := LabBox.new(Vector3.ONE * BOX, Vector3(TOWER.x + (i - (3 - row) * 0.5) * BOX * 1.06, BOX * (row + 0.5), TOWER.y), LabParts.ACCENT if (i + row) % 3 == 0 else LabParts.WHITE)
			to.add_child(box)
			_boxes.append(box)
	for i: int in 5:
		var bomb := Bomb.new()
		bomb.position = Vector3(2.6 + i * 1.25, 0, ROW - 0.5 * (i % 2))
		to.add_child(bomb)
	for one: Array in TREES:
		var at: Vector2 = one[1]
		to.add_child(StruckTree.new(StandingTrees.single(one[0], Vector3(position.x + at.x, 0, at.y), one[2])))
	_wall = RockWall.make(Vector3(0, 0, WALL_AT), Vector3.FORWARD, WAY_WIDE, HIGH, DEEP)
	to.add_child(_wall)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(Bomb.LEVEL, Bomb.FUSE)


func choose_version(version: StringName) -> void:
	PlayWays.choose(Bomb.LEVEL, version)


func arrive(who: Player) -> void:
	who.gear.choose(&"bomb")
	if not who.gear.drawn:
		who.gear.draw()
	var bombs := who.skill as Bombing
	if bombs != null:
		# Here one may play about.
		bombs.most = MOST


func leave(who: Player) -> void:
	who.gear.sheathe()
	put_back()


func numbers() -> Array:
	var down: int = _boxes.filter(func(box: LabBox) -> bool: return is_instance_valid(box) and box.is_down()).size()
	return [["boxes", "%d / %d" % [down, _boxes.size()]], ["wall", "%.0f %%" % (_wall.share() * 100.0)]]
