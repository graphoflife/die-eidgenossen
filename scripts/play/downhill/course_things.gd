class_name CourseThings
extends RefCounted
## What people have built on a downhill course: the start hut, arches, a railway
## bridge over the piste. Simple shapes of our own; no names of sponsors.

const WOOD := Color(0.30, 0.19, 0.10, 0.0)
const DARK := Color(0.035, 0.15, 0.18, 0.0)
const RED := Color(0.62, 0.10, 0.03, 0.0)
const STONE := Color(0.30, 0.29, 0.27, 0.0)
const STEEL := Color(0.14, 0.13, 0.12, 0.0)

## Feet of an arch stand so far outside the groomed snow, metres.
const ARCH_OUT: float = 1.5
const ARCH_HIGH: float = 5.6
## Height of the board with the word, metres.
const BOARD: float = 1.7
## Railway bridge: from snow to the rails, thickness of the deck, half the opening.
const RAILS_AT: float = 5.6
const DECK: float = 0.7
const BRIDGE_WIDE: float = 4.6
## Thickness of a pier, and from one pier to the next.
const PIER: float = 2.4
const SPAN: float = 9.0
## The viaduct ends at the latest so far from the piste, metres; its galleries are no longer than this.
const LONGEST: float = 160.0
const LONGEST_GALLERY: float = 70.0
## From the rails to the roof of a gallery.
const GALLERY_HIGH: float = 4.3


## A frame at `down`, looking down the course: x right, y up, -z ahead.
static func frame(course: SkiCourse, down: float) -> Transform3D:
	var ahead: Vector2 = course.ahead_at(down)
	return Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.y)), TerrainShape.shared().on_ground(course.middle(down)))


static func arch(course: SkiCourse, down: float, word: String) -> Node3D:
	var node := Node3D.new()
	node.transform = frame(course, down)
	var s := MeshSketch.new()
	var half: float = course.half_at(down) + ARCH_OUT
	for side: float in [-1.0, 1.0]:
		s.stick(Vector3(side * half, -2.5, 0), Vector3(side * half, ARCH_HIGH, 0), 0.13, 0.10, 8, Color(0.60, 0.58, 0.52, 0.0), true)
	s.box(Vector3(0, ARCH_HIGH - BOARD * 0.5, 0), Vector3(half * 2.0, BOARD, 0.12), DARK)
	s.box(Vector3(0, ARCH_HIGH - BOARD - 0.06, 0), Vector3(half * 2.0, 0.10, 0.14), RED)
	BuildingParts.add_mesh(node, s)
	for turn: float in [0.0, PI]:
		node.add_child(Station.write(word, Vector3(0, ARCH_HIGH - BOARD * 0.5, 0.08 if turn == 0.0 else -0.08), turn, 0.024 * BOARD))
	return node


## A hut on a platform; one starts out of its open front.
static func start_hut(course: SkiCourse, down: float) -> Node3D:
	var node := Node3D.new()
	node.transform = frame(course, down)
	var s := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(side * 2.4, 1.3, 2.2), Vector3(0.14, 3.4, 4.4), WOOD)
		s.box(Vector3(side * 0.95, 0.55, -0.1), Vector3(0.10, 0.9, 0.10), RED)
	s.box(Vector3(0, 1.3, 4.4), Vector3(4.9, 3.4, 0.14), WOOD)
	s.box(Vector3(0, 3.08, 2.0), Vector3(5.6, 0.18, 5.6), DARK)
	s.box(Vector3(0, 3.24, 2.0), Vector3(5.5, 0.16, 5.5), Color(0.82, 0.86, 0.92, 0.0))
	BuildingParts.add_mesh(node, s)
	var body := StaticBody3D.new()
	for side: float in [-1.0, 1.0]:
		BuildingParts.add_box(body, Vector3(side * 2.4, 1.3, 2.2), Vector3(0.14, 3.4, 4.4))
	BuildingParts.add_box(body, Vector3(0, 1.3, 4.4), Vector3(4.9, 3.4, 0.14))
	node.add_child(body)
	return node


## The mountain railway goes over the piste here, over a small viaduct from one gallery to the
## other, with its train. `half`: half the opening.
static func rail_bridge(course: SkiCourse, down: float, half: float) -> Node3D:
	var node := Node3D.new()
	node.transform = frame(course, down)
	var s := MeshSketch.new()
	var body := StaticBody3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1893
	# How far the deck goes to the left and to the right, and where the train comes out of the dark.
	var ends := Vector2.ZERO
	var mouths := Vector2.ZERO
	for side: float in [-1.0, 1.0]:
		var mouth: float = half + PIER
		while mouth < LONGEST and _ground(node, side * mouth) < RAILS_AT - 1.2:
			mouth += 2.0
		var x: float = half + PIER * 0.5
		while x < mouth + 2.0:
			var low: float = _ground(node, side * x) - 1.5
			for row: int in ceili(maxf(RAILS_AT - DECK - low, 0.0) / 0.62):
				s.box(Vector3(side * x, RAILS_AT - DECK - 0.31 - row * 0.62, 0), Vector3(PIER + rng.randf_range(-0.06, 0.06), 0.64, BRIDGE_WIDE + rng.randf_range(-0.08, 0.08)), BuildingParts.shade(STONE, rng, 0.3))
			BuildingParts.add_box(body, Vector3(side * x, (RAILS_AT - DECK + low) * 0.5, 0), Vector3(PIER, maxf(RAILS_AT - DECK - low, 0.5), BRIDGE_WIDE))
			x += SPAN
		var end: float = mouth + 4.0
		while end < mouth + LONGEST_GALLERY and _ground(node, side * end) < RAILS_AT + GALLERY_HIGH:
			end += 2.0
		_gallery(s, body, side, mouth, end + 3.0)
		ends[0 if side < 0.0 else 1] = end + 3.0
		mouths[0 if side < 0.0 else 1] = mouth
	var long: float = ends.x + ends.y
	var middle: float = (ends.y - ends.x) * 0.5
	s.box(Vector3(middle, RAILS_AT - DECK * 0.5, 0), Vector3(long, DECK, BRIDGE_WIDE), STEEL)
	BuildingParts.add_box(body, Vector3(middle, RAILS_AT - DECK * 0.5, 0), Vector3(long, DECK, BRIDGE_WIDE))
	for z: float in [-0.4, 0.4]:
		s.box(Vector3(middle, RAILS_AT + 0.10, z), Vector3(long, 0.14, 0.07), Color(0.32, 0.30, 0.28, 0.0))
	var open: float = mouths.x + mouths.y
	for z: float in [-BRIDGE_WIDE * 0.5 + 0.1, BRIDGE_WIDE * 0.5 - 0.1]:
		s.box(Vector3((mouths.y - mouths.x) * 0.5, RAILS_AT + 1.05, z), Vector3(open, 0.07, 0.07), RED)
		for i: int in int(open / 2.0) + 1:
			s.box(Vector3(i * 2.0 - mouths.x, RAILS_AT + 0.5, z), Vector3(0.07, 1.1, 0.07), RED)
	BuildingParts.add_mesh(node, s)
	node.add_child(body)
	var train := SmallTrain.new()
	train.position.y = RAILS_AT + 0.17
	train.mouths = mouths
	train.ends = ends
	node.add_child(train)
	return node


## Height of the ground beside the middle of the bridge, over the piste there.
static func _ground(node: Node3D, x: float) -> float:
	var at: Vector3 = node.transform * Vector3(x, 0, 0)
	return TerrainShape.shared().height_at(at.x, at.z) - node.position.y


## A roof against avalanches, open to the train at the mouth.
static func _gallery(s: MeshSketch, body: StaticBody3D, side: float, from: float, to: float) -> void:
	var middle: float = side * (from + to) * 0.5
	var long: float = to - from
	var roof := Vector3(middle, RAILS_AT + GALLERY_HIGH, 0)
	s.box(roof, Vector3(long, 0.45, BRIDGE_WIDE + 0.8), STONE)
	s.box(roof + Vector3(0, 0.38, 0), Vector3(long - 0.4, 0.35, BRIDGE_WIDE + 0.6), Color(0.82, 0.86, 0.92, 0.0))
	BuildingParts.add_box(body, roof, Vector3(long, 0.6, BRIDGE_WIDE + 0.8))
	for z: float in [-1.0, 1.0]:
		var wall := Vector3(middle, RAILS_AT + GALLERY_HIGH * 0.5 - 1.5, z * BRIDGE_WIDE * 0.5)
		s.box(wall, Vector3(long, GALLERY_HIGH + 3.0, 0.4), STONE)
		BuildingParts.add_box(body, wall, Vector3(long, GALLERY_HIGH + 3.0, 0.4))
	# Dark inside, so that nobody sees how short it is.
	s.box(Vector3(side * (to - 0.3), RAILS_AT + GALLERY_HIGH * 0.5, 0), Vector3(0.4, GALLERY_HIGH, BRIDGE_WIDE), Color(0.004, 0.004, 0.005, 0.0))
