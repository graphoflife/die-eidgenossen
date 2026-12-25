extends LabLane
## The grapnel: blocks to be pulled up to, a tree, and beams high above a gap to
## swing from one to the next.

const KINDS: Array[Dictionary] = [{"id": Hooking.PULL, "title": "A: Pulls", "title_de": "A: Zieht"}, {"id": Hooking.SWING, "title": "B: Swings", "title_de": "B: Schwingt"}]
## Left: x, z of the front edge, and height. Each is deeper than one jump.
const BLOCKS: Array[Vector3] = [Vector3(-4.6, -10.0, 4.0), Vector3(-4.6, -18.0, 8.0)]
const DEEP: float = 5.0
const TREE := Vector2(4.8, -14.0)
const TREE_HIGH: float = 15.0
## The gap: from here to there, so high, and the beams above it.
const START: float = -32.0
const HIGH: float = 4.0
const BEAMS: Array[float] = [-45.0, -58.0, -71.0]
const BEAM_HIGH: float = 13.0
const END: float = -82.0
const START_DEEP: float = 6.0
const END_DEEP: float = 14.0

var _highest: float = 0.0
var _fastest: float = 0.0


func _init() -> void:
	id = &"hook"
	title = "Grapnel"
	title_de = "Wurfanker"
	card = &"hook"
	long = 100.0


func furnish() -> void:
	for at: Vector3 in BLOCKS:
		LabParts.box(self, Vector3(at.x, 0, at.y - DEEP * 0.5), Vector3(5.0, at.z, DEEP))
		LabParts.sign_at(self, "%.0f m" % at.z, Vector3(at.x, at.z * 0.5, at.y + 0.02), 0.5)
		add_child(LabParts.slab(Vector3(at.x, at.z + 0.01, at.y - 0.12), Vector3(5.0, 0.03, 0.22), LabParts.ACCENT))
	for z: float in [START, END]:
		var deep: float = END_DEEP if z == END else START_DEEP
		LabParts.box(self, Vector3(0, 0, z - deep * 0.5 if z == END else z + deep * 0.5), Vector3(8.0, HIGH, deep))
		add_child(LabParts.slab(Vector3(0, HIGH + 0.01, z - 0.12 if z == END else z + 0.12), Vector3(8.0, 0.03, 0.22), LabParts.ACCENT))
	add_child(LabParts.slab(Vector3(0, HIGH + 0.01, START + 5.88), Vector3(8.0, 0.03, 0.22), LabParts.ACCENT))
	for z: float in BEAMS:
		for side: float in [-1.0, 1.0]:
			LabParts.box(self, Vector3(side * 6.6, 0, z), Vector3(0.4, BEAM_HIGH, 0.4))
		LabParts.box(self, Vector3(0, BEAM_HIGH, z), Vector3(13.6, 0.4, 0.5), LabParts.ACCENT)
	LabParts.floor_words(self, "%.0f m" % (START - END), Vector3(0, 0, (START + END) * 0.5), 1.4)


func put_up_loose(to: Node3D) -> void:
	to.add_child(StruckTree.new(StandingTrees.single("beech", Vector3(position.x + TREE.x, 0, TREE.y), TREE_HIGH)))


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(Hooking.LEVEL, Hooking.PULL)


func choose_version(version: StringName) -> void:
	PlayWays.choose(Hooking.LEVEL, version)


func arrive(who: Player) -> void:
	_highest = 0.0
	_fastest = 0.0
	who.gear.choose(&"hook")
	if not who.gear.drawn:
		who.gear.draw()


func leave(who: Player) -> void:
	who.gear.sheathe()


func numbers() -> Array:
	var who: Player = player()
	_highest = maxf(_highest, who.global_position.y)
	if who.other_way is OnRope:
		_fastest = maxf(_fastest, who.velocity.length())
	return [["highest", "%.1f m" % _highest], ["fastest", "%.1f m/s" % _fastest]]
