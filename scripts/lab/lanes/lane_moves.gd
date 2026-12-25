extends LabLane
## Walking, running, jumping and climbing over white shapes with their sizes on them.

const BLOCKS: Array[float] = [0.5, 0.9, 1.3, 1.7, 2.1]
const GAPS: Array[float] = [1.5, 2.2, 2.9]
const RAMPS: Array[float] = [20.0, 35.0, 45.0]
const TOP: float = 1.8
## Two walls to run along, then a jump that needs a second one in the air.
const WALLS: float = -56.0
const WALLS_LONG: float = 13.0
const HIGH: float = 3.0
const FAR_GAP: float = 10.0
const KINDS: Array[Dictionary] = [{"id": &"quick", "title": "A: Quick", "title_de": "A: Flink"},
	{"id": &"acrobat", "title": "B: Acrobat", "title_de": "B: Akrobat", "card": &"acrobat"}, {"id": &"real", "title": "C: Real", "title_de": "C: Echt"}]

var _highest: float = 0.0


func _init() -> void:
	id = &"moves"
	title = "Walking and jumping"
	title_de = "Gehen und springen"
	card = &"jumping"
	long = 100.0


func furnish() -> void:
	for i: int in BLOCKS.size():
		var at := Vector3((i - 2) * 2.9, 0, -8.0)
		LabParts.box(self, at, Vector3(2.2, BLOCKS[i], 2.6))
		LabParts.sign_at(self, "%.1f m" % BLOCKS[i], at + Vector3(0, minf(BLOCKS[i] * 0.5, 1.2), 1.32), 0.18)
	# Left: stairs, then jumps from platform to platform.
	const STEPS: int = 10
	for i: int in STEPS:
		LabParts.box(self, Vector3(-4.6, 0, -15.0 - i * 0.34), Vector3(3.0, TOP * (i + 1) / STEPS, 0.34))
	var z: float = -18.23
	LabParts.box(self, Vector3(-4.6, 0, z - 1.3), Vector3(3.0, TOP, 2.6))
	z -= 2.6
	for gap: float in GAPS:
		LabParts.floor_words(self, "%.1f m" % gap, Vector3(-2.2, 0, z - gap * 0.5), 0.4)
		z -= gap
		LabParts.box(self, Vector3(-4.6, 0, z - 1.2), Vector3(3.0, TOP, 2.4))
		z -= 2.4
	# From the last one a narrow beam leads across to the ramps.
	LabParts.box(self, Vector3(0.2, TOP - 0.24, z + 1.2), Vector3(6.6, 0.24, 0.30), LabParts.GREY)
	# Right: ramps, each steeper than the one before; behind each a platform to jump off.
	for i: int in RAMPS.size():
		var angle: float = deg_to_rad(RAMPS[i])
		var foot := Vector3(4.9, 0, -15.0 - i * 8.0)
		var run: float = TOP / sin(angle)
		var up := Vector3(0, sin(angle), -cos(angle))
		LabParts.box(self, foot + up * run * 0.5 - Vector3(0, cos(angle), sin(angle)) * 0.3, Vector3(2.8, 0.3, run), LabParts.WHITE, Vector3(angle, 0, 0))
		LabParts.box(self, foot + Vector3(0, 0, -cos(angle) * run - 0.9), Vector3(2.8, TOP, 1.8))
		LabParts.floor_words(self, "%d°" % int(RAMPS[i]), Vector3(2.6, 0, foot.z - 0.6), 0.5)
	# At the end a low way for those who sneak.
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(side * 0.95, 0, -45.0), Vector3(0.3, 1.32, 5.0))
	LabParts.box(self, Vector3(0, 1.32, -45.0), Vector3(2.2, 0.2, 5.0))
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(side * 2.4, 0, WALLS - WALLS_LONG * 0.5), Vector3(0.4, 6.0, WALLS_LONG))
	var from: float = WALLS - WALLS_LONG + 1.0
	LabParts.box(self, Vector3(0, 0, from - 4.0), Vector3(4.4, HIGH, 6.0))
	LabParts.box(self, Vector3(0, 0, from - 7.0 - FAR_GAP - 3.0), Vector3(4.4, HIGH, 6.0))
	LabParts.floor_words(self, "%.0f m" % FAR_GAP, Vector3(0, 0, from - 7.0 - FAR_GAP * 0.5), 0.8)
	LabParts.sign_at(self, "%.0f m" % HIGH, Vector3(0, HIGH * 0.5, from - 0.98), 0.4)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	if Levels.of(Player.LEVEL) == Levels.Kind.REAL:
		return &"real"
	return PlayWays.of(Player.LEVEL, &"quick")


func choose_version(version: StringName) -> void:
	Levels.choose(Player.LEVEL, Levels.Kind.REAL if version == &"real" else Levels.Kind.PLAYFUL)
	if version != &"real":
		PlayWays.choose(Player.LEVEL, version)


func arrive(_player: Player) -> void:
	_highest = 0.0


func numbers() -> Array:
	var who: Player = player()
	_highest = maxf(_highest, who.global_position.y)
	return [["speed", "%.1f m/s" % Vector2(who.velocity.x, who.velocity.z).length()], ["highest", "%.1f m" % _highest]]
