extends Node3D
## Boats under way, as on the woodcut of 1507: flat ones rowed standing, one
## with a sail, a fisherman who hardly moves. They follow closed courses.

@export var pace: float = 0.85
## Beyond this distance the people on board are not drawn.
@export var people_reach: float = 160.0
@export var smooth_reach: float = 30.0
## How far an oar goes forward and back, and up out of the water, radians.
@export var swing: float = 0.40
@export var lift: float = 0.20

enum Kind { ROWED, SAIL, FISHER }

const FLOAT: float = 0.12
## Inner end of an oar, from the rim towards the middle and up.
const INNER := Vector2(-0.52, 0.86)
const CANVAS := Color(0.620, 0.540, 0.390, 1.0)
const ROPE := Color(0.330, 0.250, 0.135, 0.0)
## Kind, length, points of the course.
const COURSES: Array[Array] = [
	[Kind.SAIL, 8.6, [Vector2(150, 70), Vector2(235, 40), Vector2(330, -20), Vector2(420, -40), Vector2(330, 30), Vector2(230, 70)]],
	[Kind.ROWED, 6.6, [Vector2(120, 20), Vector2(150, -40), Vector2(170, -100), Vector2(195, -90), Vector2(180, -20), Vector2(145, 40)]],
	[Kind.FISHER, 4.8, [Vector2(76, 78), Vector2(84, 84), Vector2(80, 92), Vector2(72, 86)]],
	[Kind.ROWED, 6.0, [Vector2(-60, 90), Vector2(-120, 105), Vector2(-150, 122), Vector2(-120, 135), Vector2(-60, 125), Vector2(-40, 105)]],
	[Kind.FISHER, 4.8, [Vector2(-210, 118), Vector2(-203, 112), Vector2(-196, 118), Vector2(-203, 124)]],
]


class Boat:
	var node: Node3D
	## Each with the one who holds it, and its side: 1 = right.
	var oars: Array[Array] = []
	var crew: Array[Figure] = []
	var course: PackedVector2Array
	var part: int = 0
	var speed: float = 1.0
	var skipped: float = 0.0


var _shape: TerrainShape = TerrainShape.shared()
var _boats: Array[Boat] = []
var _rng := RandomNumberGenerator.new()
var _time: float = 0.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1507
	for plan: Array in COURSES:
		_boats.append(_build(plan[0], plan[1], PackedVector2Array(plan[2])))


func _build(kind: Kind, long: float, course: PackedVector2Array) -> Boat:
	var boat := Boat.new()
	boat.course = course
	boat.speed = pace * (0.12 if kind == Kind.FISHER else (1.35 if kind == Kind.SAIL else 1.0))
	boat.node = Node3D.new()
	add_child(boat.node)
	boat.node.position = Vector3(course[0].x, _shape.water_line(), course[0].y)
	var way: Vector2 = course[1] - course[0]
	boat.node.rotation.y = atan2(-way.x, -way.y)
	var sketch := MeshSketch.new()
	var size := Vector3(1.0 + long * 0.11, 0.30 + long * 0.055, long)
	BoatShape.draw(sketch, Vector3.UP * FLOAT, Basis.IDENTITY, size, _rng)
	if kind == Kind.SAIL:
		_sail(sketch, long)
	BuildingParts.add_mesh(boat.node, sketch)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	boat.node.add_child(body)
	BuildingParts.add_box(body, Vector3.UP * 0.3, Vector3(size.x - 0.1, 0.9, long - 0.4))
	var stand: float = FLOAT + size.y * BoatShape.KEEL + BoatShape.DRY + 0.012
	var aft: float = long * 0.27
	_man(boat, Vector3(0.0, stand, aft), 0.0)
	if kind != Kind.FISHER:
		_man(boat, Vector3(0.1, stand, -long * 0.08), PI * 0.8 if kind == Kind.SAIL else 0.0)
		_add_oar(boat, boat.crew[0], 1.0, Vector3(size.x * 0.46, FLOAT + size.y + 0.15, aft - 0.42))
		if kind == Kind.ROWED:
			_add_oar(boat, boat.crew[1], -1.0, Vector3(-size.x * 0.46, FLOAT + size.y + 0.15, -long * 0.08 - 0.42))
	else:
		_net(boat.node, size)
	return boat


## An oar through a loop on the rim. Whoever stands behind it holds it with both hands.
func _add_oar(boat: Boat, man: Figure, side: float, rim: Vector3) -> void:
	var oar := Node3D.new()
	oar.position = rim
	boat.node.add_child(oar)
	var wood := MeshSketch.new()
	wood.stick(Vector3(side * INNER.x, INNER.y, 0), Vector3(side * 0.85, -1.35, 0), 0.030, 0.035, 6, BuildingParts.OLD_LOG * 1.2)
	wood.box(Vector3(side * 0.93, -1.48, 0), Vector3(0.05, 0.6, 0.17), BuildingParts.OLD_LOG * 1.2, Basis(Vector3.BACK, side * 0.54))
	BuildingParts.add_mesh(oar, wood)
	man.position.x = side * 0.12
	boat.oars.append([oar, man, side])


## Lean into the oar, lift the blade out, swing it back. The hands follow the wood.
func _pull_oars(boat: Boat, beat: float) -> void:
	for i: int in boat.oars.size():
		var oar: Node3D = boat.oars[i][0]
		var man: Figure = boat.oars[i][1]
		var side: float = boat.oars[i][2]
		var lifted: float = smoothstep(0.1, 0.8, -cos(beat))
		oar.rotation = Vector3(-swing * sin(beat), 0.0, side * (0.04 + lift * lifted))
		var low: Vector3 = Vector3(side * INNER.x, INNER.y, 0) * 0.62
		var top: Vector3 = Vector3(side * INNER.x, INNER.y, 0) * 0.96
		var points: Array[Vector3] = [man.to_local(oar.to_global(top)), man.to_local(oar.to_global(low))]
		if side < 0.0:
			points.reverse()
		man.motion.handles = points


func _man(boat: Boat, at: Vector3, turn: float) -> void:
	var man := Figure.new()
	man.look = TownPeople.dress(TownPeople.Kind.BOATMAN, _rng)
	man.animate_itself = false
	man.motion_seed = _rng.randi()
	Ahead.adopt(boat.node, man)
	man.position = at
	man.rotation.y = turn
	man.settle()
	boat.crew.append(man)


## A square sail on a yard, full of a light wind.
func _sail(sketch: MeshSketch, long: float) -> void:
	var foot := Vector3(0, FLOAT + 0.2, -long * 0.14)
	var high: float = long * 0.72
	sketch.stick(foot, foot + Vector3.UP * high, 0.085, 0.05, 7, BuildingParts.OLD_LOG)
	var wide: float = long * 0.42
	var yard: Vector3 = foot + Vector3.UP * (high - 0.45)
	sketch.stick(yard - Vector3.RIGHT * wide * 0.54, yard + Vector3.RIGHT * wide * 0.54, 0.05, 0.05, 5, BuildingParts.OLD_LOG)
	const PARTS: int = 6
	var drop: float = high - 1.6
	for i: int in PARTS:
		for k: int in PARTS:
			var corner: Array[Vector3] = []
			for spot: Vector2 in [Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)]:
				var u: float = spot.x / PARTS
				var v: float = spot.y / PARTS
				corner.append(yard + Vector3((u - 0.5) * wide, -v * drop, -sin(u * PI) * sin(clampf(v * 0.9 + 0.1, 0.0, 1.0) * PI) * wide * 0.24))
			var tone: Color = CANVAS * (0.92 + 0.08 * (i % 2))
			tone.a = 1.0
			sketch.quad(corner[0], corner[1], corner[2], corner[3], tone)
			sketch.quad(corner[3], corner[2], corner[1], corner[0], tone)
	for side: float in [-1.0, 1.0]:
		sketch.stick(yard + Vector3(side * wide * 0.5, -drop, 0), Vector3(side * 0.6, FLOAT + 0.75, long * 0.12), 0.012, 0.012, 3, ROPE)
	sketch.stick(foot + Vector3.UP * high, Vector3(0, FLOAT + 0.9, long * 0.44), 0.012, 0.012, 3, ROPE)


## A net that hangs over the side, with floats of bark.
func _net(node: Node3D, size: Vector3) -> void:
	var sketch := MeshSketch.new()
	for i: int in 9:
		var z: float = (i / 8.0 - 0.5) * 1.5
		sketch.stick(Vector3(-size.x * 0.40, FLOAT + size.y + 0.03, z), Vector3(-size.x * 0.5 - 0.35, -0.25, z * 1.25), 0.012, 0.012, 3, ROPE)
	for i: int in 5:
		var y: float = lerpf(FLOAT + size.y, -0.15, i / 4.0)
		var x: float = lerpf(-size.x * 0.40, -size.x * 0.5 - 0.35, i / 4.0)
		sketch.stick(Vector3(x, y, -0.8 - i * 0.04), Vector3(x, y, 0.8 + i * 0.04), 0.012, 0.012, 3, ROPE)
	for i: int in 7:
		sketch.box(Vector3(-size.x * 0.5 - 0.7 - 0.25 * sin(i * 0.9), 0.03, -1.6 + i * 0.55), Vector3(0.14, 0.08, 0.10), BuildingParts.OLD_LOG * 1.4)
	BuildingParts.add_mesh(node, sketch)


func _process(delta: float) -> void:
	_time += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	for i: int in _boats.size():
		var boat: Boat = _boats[i]
		var here := Vector2(boat.node.position.x, boat.node.position.z)
		var goal: Vector2 = boat.course[(boat.part + 1) % boat.course.size()]
		if here.distance_to(goal) < 5.0 * minf(boat.speed, 1.0) + 0.5:
			boat.part = (boat.part + 1) % boat.course.size()
		var way: Vector2 = goal - here
		boat.node.rotation.y = rotate_toward(boat.node.rotation.y, atan2(-way.x, -way.y), 0.16 * delta * maxf(boat.speed, 0.4))
		# Each pull of the oar pushes a little.
		var beat: float = _time * 1.9 + i * 1.3
		var ahead: Vector3 = -boat.node.basis.z.normalized()
		boat.node.position += ahead * boat.speed * delta * (1.0 + 0.25 * sin(beat))
		boat.node.position.y = _shape.water_line() + 0.03 * sin(_time * 1.1 + i * 2.0)
		boat.node.rotation.z = 0.015 * sin(_time * 0.9 + i)
		_pull_oars(boat, beat)
		_show_crew(boat, delta, camera)


func _show_crew(boat: Boat, delta: float, camera: Camera3D) -> void:
	if camera == null:
		return
	var far: float = camera.global_position.distance_to(boat.node.global_position)
	boat.skipped += delta
	var often: float = 0.0 if far < smooth_reach else 0.12
	for man: Figure in boat.crew:
		man.visible = far < people_reach
		if man.visible and boat.skipped >= often:
			man.motion.simple = far > 12.0
			man.set_near(far < 12.0, far < smooth_reach)
			man.animate(minf(boat.skipped, 0.25))
	if boat.skipped >= often:
		boat.skipped = 0.0
