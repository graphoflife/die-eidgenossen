extends LabLane
## The plank: on the left two gaps that wait for a long and a short one, on the
## right blocks to lay one against, as a ramp or from top to top.

const KINDS: Array[Dictionary] = [{"id": Plank.GAPS, "title": "A: Only at gaps", "title_de": "A: Nur bei Lücken"}, {"id": Plank.FREE, "title": "B: Anywhere", "title_de": "B: Überall"}]
const SHORT: float = 4.8
## The way on the left: middle, half its width, height, and z of its corners.
const LEFT: float = -3.6
const HALF: float = 2.0
const HIGH: float = 1.6
const UP: float = -10.0
const TOPS: Array[Vector2] = [Vector2(-16.0, -21.0), Vector2(-27.2, -33.0), Vector2(-36.8, -42.0)]
const DOWN: float = -48.0
## On the right: z of the front, depth, height.
const RIGHT: float = 4.4
const BLOCKS: Array[Vector3] = [Vector3(-15.0, 5.0, 1.8), Vector3(-25.5, 5.0, 1.8), Vector3(-41.0, 5.0, 3.4)]

var _laid: int = 0


func _init() -> void:
	id = &"plank"
	title = "Plank"
	title_de = "Brett"
	card = &"plank"
	long = 54.0


func furnish() -> void:
	LabParts.wedge(self, LEFT - HALF, LEFT + HALF, UP, 0.0, TOPS[0].x, HIGH)
	LabParts.wedge(self, LEFT - HALF, LEFT + HALF, TOPS[-1].y, HIGH, DOWN, 0.0)
	for top: Vector2 in TOPS:
		LabParts.wedge(self, LEFT - HALF, LEFT + HALF, top.x, HIGH, top.y, HIGH)
	for i: int in 2:
		for z: float in [TOPS[i].y + 0.12, TOPS[i + 1].x - 0.12]:
			add_child(LabParts.slab(Vector3(LEFT, HIGH + 0.01, z), Vector3(HALF * 2.0, 0.03, 0.22), LabParts.ACCENT))
		LabParts.floor_words(self, "%.1f m" % (TOPS[i].y - TOPS[i + 1].x), Vector3(LEFT, 0, (TOPS[i].y + TOPS[i + 1].x) * 0.5), 0.7)
	for at: Vector3 in BLOCKS:
		LabParts.box(self, Vector3(RIGHT, 0, at.x - at.y * 0.5), Vector3(4.4, at.z, at.y))
		LabParts.sign_at(self, "%.1f m" % at.z, Vector3(RIGHT, at.z * 0.5, at.x + 0.02), 0.4)


func put_up_loose(to: Node3D) -> void:
	_laid = 0
	for i: int in 2:
		var edge := Vector3(position.x + LEFT, HIGH, 0)
		var gap := PlankGap.new(edge + Vector3(0, 0, TOPS[i].y), edge + Vector3(0, 0, TOPS[i + 1].x))
		gap.laid.connect(func() -> void: _laid += 1)
		to.add_child(gap)
	_plank(to, Plank.LONG, Vector3(LEFT, 0, -6.0))
	_plank(to, SHORT, Vector3(LEFT - 0.6, 0, -7.4))
	_plank(to, Plank.LONG, Vector3(RIGHT - 0.3, 0, -7.4))


func _plank(to: Node3D, how_long: float, at: Vector3) -> void:
	var plank := Plank.new(how_long)
	plank.position = at
	plank.rotation.y = PI * 0.5
	to.add_child(plank)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(Plank.LEVEL, Plank.GAPS)


func choose_version(version: StringName) -> void:
	PlayWays.choose(Plank.LEVEL, version)


func leave(who: Player) -> void:
	for hand: int in 2:
		if who.hands.things[hand] is Plank:
			who.hands.hand_over(hand).queue_free()


func numbers() -> Array:
	return [["bridges", "%d / 2" % _laid]]
