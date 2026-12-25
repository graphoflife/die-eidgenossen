class_name KitRoom
extends RefCounted
## The ground floor of a kit house as a room to walk into: floor, ceiling, inner
## walls with the same holes as outside, and what bodies touch. House coordinates.

const THICK: float = 0.34             ## walls, metres
const FLOOR: float = 0.06
const CEILING: float = 0.24           ## from the ceiling to the next floor
## The largest room: width, height, depth. What lies beyond is shut off by walls.
const HOME := Vector3(6.2, 2.28, 5.4)
const INN := Vector3(9.2, 2.56, 8.0)
## Rooms of a house where a table waits and nobody lives, see KitHomeThings.
const WAITING: Array[String] = ["laid", "cleared", "one"]
const PANEL: float = 0.92             ## height of the boards along plastered walls
const LIME := Color(0.74, 0.67, 0.54, 1.0)

var look: KitLook
## Holes in the walls by side: front, back, left, right; as seen from outside.
var holes: Array[Array] = [[], [], [], []]
var door: WallHole


## The side to which the stairs before the door go down, -1 or 1; 0 = straight on.
var stairs_to: float = 0.0

func _init(with: KitLook) -> void:
	look = with


func _most() -> Vector3:
	return INN if look.room == "inn" else HOME


## Inner measures: width, height, depth.
func size() -> Vector3:
	return Vector3(_right() - _left(), minf(look.ground_high - CEILING - FLOOR, _most().y), _front() - _back())


## Where its middle lies on the floor.
func middle() -> Vector3:
	return Vector3((_left() + _right()) * 0.5, FLOOR, (_front() + _back()) * 0.5)


func _front() -> float:
	return look.depth * 0.5 - THICK


func _back() -> float:
	return -_cut(_front(), _most().z, [[2, -1.0], [3, 1.0]])


## The side away from the door is the one that is shut off.
func _left() -> float:
	return -_side(1.0) if door == null or door.x > 0.0 else -look.width * 0.5 + THICK


func _right() -> float:
	return _side(-1.0) if door != null and door.x <= 0.0 else look.width * 0.5 - THICK


func _side(way: float) -> float:
	return _cut(look.width * 0.5 - THICK, _most().x, [[0, -way], [1, way]])


## Distance of an inner wall from the middle of the house, for a room that begins at
## the opposite outer wall. It cuts through no window of the sides it meets.
func _cut(outer: float, most: float, meets: Array) -> float:
	var at: float = minf(outer, most - outer)
	if outer - at < 1.2:
		return outer
	for pair: Array in meets:
		for hole: WallHole in holes[pair[0]]:
			var window: float = hole.x * float(pair[1])
			if absf(at - window) < hole.w * 0.5 + 0.25:
				at = window - hole.w * 0.5 - 0.25
	return at


## Holes of a side that open into this room and not behind its back wall.
func openings(side: int) -> Array[WallHole]:
	var found: Array[WallHole] = []
	for hole: WallHole in holes[side]:
		var on: Vector3 = KitFoot.turn_of(side) * Vector3(hole.x, 0, (look.depth if side < 2 else look.width) * 0.5 - THICK)
		if on.x > _left() - 0.05 and on.x < _right() + 0.05 and on.z > _back() - 0.05 and on.z < _front() + 0.05:
			found.append(hole)
	return found


func draw(brush: HouseBrush) -> void:
	var on: HouseBrush = brush.seen_from(Transform3D.IDENTITY)
	# From afar nobody sees the inside.
	on.far = null
	var room: Vector3 = size()
	on.gloom(0.22, 0.72, room.y * 0.45, room.y)
	var wood: bool = look.ground_is_wood() or look.logs
	var inner: Color = look.boards * Color(1.15, 1.15, 1.15, 1.0) if wood else LIME
	for side: int in 4:
		var out: float = [_front(), -_back(), -_left(), _right()][side]
		var from: float = [-_right(), _left(), -_front(), _back()][side]
		var to: float = [-_left(), _right(), -_back(), _front()][side]
		# Seen from inside left and right change places.
		var mirrored: Array[WallHole] = []
		for hole: WallHole in openings(side):
			mirrored.push_front(WallHole.make(-hole.x, hole.y, hole.w, hole.h, hole.rise))
		var wall: HouseBrush = on.seen_from(Transform3D(KitFoot.turn_of(side) * Basis(Vector3.UP, PI), Vector3.ZERO))
		wall.wall(from, to, 0.0, FLOOR + room.y + 0.08, -out, mirrored, 0.0, inner, inner)
		_dress(wall, from, to, -out, mirrored, wood, side == 1 and _back() > -_front() + 0.01)
	var boards: int = int(room.x / 0.36)
	on.base.box(on.at * Vector3(middle().x, FLOOR - 0.05, middle().z), Vector3(room.x, 0.04, room.z), BuildingParts.DARK * 0.4, on.at.basis)
	for i: int in boards:
		var x: float = middle().x + ((i + 0.5) / boards - 0.5) * room.x
		on.base.box(on.at * Vector3(x, FLOOR - 0.02, middle().z), Vector3(room.x / boards - 0.012, 0.04, room.z), on.shade(BuildingParts.PLANK * 0.8, 0.2), on.at.basis)
		on.base.box(on.at * Vector3(x, FLOOR + room.y + 0.04, middle().z), Vector3(room.x / boards, 0.06, room.z), on.shade(look.boards * 0.8, 0.2), on.at.basis)
	var beams: int = maxi(int(room.z / 1.5), 2)
	for i: int in beams:
		on.base.box(on.at * Vector3(middle().x, FLOOR + room.y - 0.07, middle().z + ((i + 0.5) / beams - 0.5) * room.z), Vector3(room.x, 0.19, 0.18), on.shade(look.beam, 0.2), on.at.basis)


## Boards along the foot of plastered walls, frames around the windows, and a
## shut door in the wall to the rooms behind.
func _dress(wall: HouseBrush, from: float, to: float, z: float, open: Array[WallHole], wood: bool, back: bool) -> void:
	var tone: Color = look.boards * Color(0.95, 0.95, 0.95, 1.0)
	var x: float = from
	while x < to - 0.05 and not wood:
		var next: float = minf(x + wall.rng.randf_range(0.20, 0.30), to)
		if open.all(func(hole: WallHole) -> bool: return hole.y > 0.5 or next < hole.left() - 0.05 or x > hole.right() + 0.05):
			wall.trim(Vector3((x + next) * 0.5, PANEL * 0.5, z + 0.015), Vector3(next - x - 0.008, PANEL, 0.03), wall.shade(tone, 0.16))
			wall.trim(Vector3((x + next) * 0.5, PANEL, z + 0.03), Vector3(next - x, 0.06, 0.07), look.beam)
		x = next
	for hole: WallHole in open:
		if hole.y < 0.5:
			continue
		for up: float in [hole.y - 0.05, hole.top() + 0.05]:
			wall.trim(Vector3(hole.x, up, z + 0.02), Vector3(hole.w + 0.24, 0.10, 0.06 if up > hole.y else 0.16), look.beam)
		for way: float in [-1.0, 1.0]:
			wall.trim(Vector3(hole.x + way * (hole.w * 0.5 + 0.05), hole.y + hole.h * 0.5, z + 0.02), Vector3(0.10, hole.h, 0.05), look.beam)
	if back:
		for i: int in 4:
			wall.trim(Vector3(middle().x + (i - 1.5) * 0.23 + 0.9, 1.0, z + 0.05), Vector3(0.22, 1.9, 0.05), wall.shade(tone * 0.8, 0.12))
		for way: float in [-1.0, 1.0]:
			wall.trim(Vector3(middle().x + 0.9 + way * 0.52, 1.0, z + 0.05), Vector3(0.12, 2.0, 0.09), look.beam)
		wall.trim(Vector3(middle().x + 0.9, 2.02, z + 0.05), Vector3(1.2, 0.13, 0.09), look.beam)


## Volumes like KitFoot.boxes: walls with a gap for the door, floor, and all above.
func boxes(high: float) -> Array[Array]:
	var w: float = look.width
	var d: float = look.depth
	var top: float = FLOOR + size().y
	var found: Array[Array] = [
		_box(-w * 0.5, w * 0.5, -0.4, FLOOR, -d * 0.5, d * 0.5),
		_box(-w * 0.5, w * 0.5, top, high, -d * 0.5, d * 0.5),
		_box(-w * 0.5, w * 0.5, 0.0, top, -d * 0.5, -d * 0.5 + THICK),
		_box(-w * 0.5, -w * 0.5 + THICK, 0.0, top, -d * 0.5, d * 0.5),
		_box(w * 0.5 - THICK, w * 0.5, 0.0, top, -d * 0.5, d * 0.5)]
	if _back() > -_front() + 0.01:
		found.append(_box(-w * 0.5, w * 0.5, 0.0, top, _back() - 0.2, _back()))
	if _left() > -w * 0.5 + THICK + 0.01:
		found.append(_box(_left() - 0.2, _left(), 0.0, top, -d * 0.5, d * 0.5))
	if _right() < w * 0.5 - THICK - 0.01:
		found.append(_box(_right(), _right() + 0.2, 0.0, top, -d * 0.5, d * 0.5))
	var front: float = d * 0.5
	if door == null:
		found.append(_box(-w * 0.5, w * 0.5, 0.0, top, front - THICK, front))
		return found
	found.append(_box(-w * 0.5, door.left(), 0.0, top, front - THICK, front))
	found.append(_box(door.right(), w * 0.5, 0.0, top, front - THICK, front))
	if look.closed:
		found.append(_box(door.left(), door.right(), 0.0, door.top(), front - THICK, front - THICK + 0.1))
	if top - door.top() > 0.05:
		found.append(_box(door.left(), door.right(), door.top(), top, front - THICK, front))
	return found


static func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> Array:
	return [Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(x1 - x0, y1 - y0, z1 - z0), Basis.IDENTITY]


## Door, light, zone without weather, and furniture.
## Returns the leaf of the front door.
func add_to(house: Node3D, kind: String) -> SwingDoor:
	var room: Vector3 = size()
	var heart: Vector3 = middle() + Vector3.UP * room.y * 0.5
	var zone := RoomZone.new()
	zone.name = "Room"
	zone.size = room + Vector3(0.3, 0.1, 0.3)
	zone.position = heart
	house.add_child(zone)
	var light := RoomLight.new()
	light.room = room + Vector3(0.1, 0.12, 0.1)
	# Dim; what is bright in here is the sun, the sky in the windows and the fire.
	light.share = 0.15 if kind != "home" else 0.20
	light.glow = Color(0.008, 0.011, 0.015) if kind in WAITING else Color(0.026, 0.017, 0.009)
	light.position = heart
	house.add_child(light)
	var day := RoomDaylight.new()
	day.strength = 4.5
	var beams := RoomSunbeams.new()
	for side: int in 4:
		var out: float = [_front(), -_back(), -_left(), _right()][side]
		day.add_wall(openings(side), KitFoot.turn_of(side), out)
		beams.add_wall(openings(side), KitFoot.turn_of(side), out)
	if kind in WAITING:
		var there: Dictionary = spots()
		if there.has("window"):
			var glass: Vector3 = there.window
			day.fall_on(Vector3(glass.x, FLOOR + room.y - 0.12, _front() - 0.15), there.table + Vector3(0, 0, -0.2), 2.6)
	house.add_child(day)
	house.add_child(beams)
	var leaf: SwingDoor = null
	if door != null:
		# Turned, so that the leaf swings into the room.
		var hinge := Node3D.new()
		hinge.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(door.left() - 0.03, FLOOR, _front() - 0.05))
		leaf = SwingDoor.new()
		leaf.width = door.w + 0.06
		leaf.height = door.top() + 0.02 - FLOOR
		leaf.shut = look.closed
		hinge.add_child(leaf)
		house.add_child(hinge)
	var home := KitHomeThings.new()
	home.room = room
	home.kind = kind
	home.position = middle()
	home.name = "Things"
	home.cloth = look.shutter
	home.door_at = door_at()
	home.table_side = table_side()
	for hole: WallHole in openings(0):
		if hole != door:
			home.windows.append(WallHole.make(hole.x - middle().x, hole.y - FLOOR, hole.w, hole.h))
	house.add_child(home)
	if kind == "inn":
		var inn := InnFurniture.new()
		inn.room = room
		inn.fire_energy = 4.2
		inn.position = middle()
		inn.name = "InnThings"
		house.add_child(inn)
		var more := KitInnThings.new()
		more.room = room
		more.position = middle()
		more.name = "Counter"
		house.add_child(more)
	return leaf


## The side away from the door gets the table. Where the stairs run along the wall it
## is their side, for people look in from there.
func table_side() -> float:
	if look.room == "inn":
		return -1.0
	if look.room in WAITING and stairs_to != 0.0:
		return stairs_to
	return -1.0 if door_at() > 0.0 else 1.0


## The door as seen from the middle of the room, metres to the right.
func door_at() -> float:
	return door.x - middle().x if door != null else 0.0


## Where things stand that a story may speak of, in the house.
func spots() -> Dictionary:
	var found: Dictionary = KitHomeThings.spots(look.room, size(), table_side())
	for hole: WallHole in openings(0):
		if hole != door and not found.has("window"):
			found.window = Vector3(hole.x - middle().x, hole.y + hole.h * 0.5 - FLOOR, size().z * 0.5)
	for id: String in found:
		found[id] += middle()
	return found
