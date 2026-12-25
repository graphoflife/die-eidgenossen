class_name KitHouse
extends RefCounted
## One house from a wish and a piece of land. Draws in its own coordinates and holds
## no node, so any core can build it: first new(), then draw(), then nodes().

const PLAIN_FROM: float = 95.0        ## metres; from here on plain walls and roofs
const WORN_FROM: float = 0.58         ## age from which plaster is missing
const REACH: float = 1600.0
const NEAR_REACH: float = 90.0
const FINE_REACH: float = 48.0
const COVERED := LucernePlan.Side.COVERED
const SHOWN := LucernePlan.Side.SHOWN
const OPEN := LucernePlan.Side.OPEN

var look: KitLook
var foot: KitFoot
## Which sides neighbours cover: front, back, left, right.
var sides: Array[int] = [SHOWN, OPEN, OPEN, OPEN]
## For smoke; ZERO = no chimney. In the world after draw().
var chimney := Vector3.ZERO
var door: Vector3
## The room on the ground floor, or null.
var room: KitRoom
var wall_top: float
## Then it smokes and has light.
var lived_in: bool = true
var _forge: KitForge
## The front door in the scene, once node() has made it; null = nobody goes in.
var leaf: SwingDoor
var _leaf: MeshSketch
var _door_hole: WallHole
## Asked for an open gate; its landing stays when the gate is shut.
var _gate_opens: bool = false

var _rng := RandomNumberGenerator.new()
var _brush := HouseBrush.new()
var _snow := MeshSketch.new()
var _wheel: MeshSketch
var _glass: MeshSketch
var _wheel_at: Transform3D


## at and facing as in a recipe; land: Vector2 -> height; water_at the same, may be empty.
func _init(wish: KitWish, at: Vector2, facing: float, land: Callable, water_at := Callable()) -> void:
	_rng.seed = wish.luck if wish.luck != 0 else hash(Vector2i(roundi(at.x * 10.0), roundi(at.y * 10.0)))
	look = KitStyles.look_for(wish, _rng)
	foot = KitFoot.new(at, facing, Vector2(look.width, look.depth), land, water_at, wish.room != "" or wish.gate == "open")
	look.room = wish.room
	look.closed = wish.state != "open"
	look.nailed = wish.state == "dead"
	look.open_gate = wish.gate == "open" and not look.closed
	_gate_opens = wish.gate == "open"
	lived_in = wish.is_lived_in()
	_brush.solids = foot.boxes
	if wish.room != "":
		room = KitRoom.new(look)
	_brush.unlit = not lived_in
	if wish.density < 0.35:
		sides = [SHOWN, OPEN, SHOWN, SHOWN]


## Width and depth of the house that a wish with a luck of its own becomes.
static func size_of(wish: KitWish) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = wish.luck
	var with: KitLook = KitStyles.look_for(wish, rng)
	return Vector2(with.width, with.depth)


func outline() -> PackedVector2Array:
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = foot.place * Vector3(corner.x * look.width * 0.5, 0, corner.y * look.depth * 0.5)
		corners.append(Vector2(p.x, p.z))
	return corners


func draw() -> void:
	_brush.base = MeshSketch.new()
	_brush.near = MeshSketch.new()
	_brush.fine = MeshSketch.new()
	_brush.green = MeshSketch.new()
	_brush.far = MeshSketch.new()
	_brush.rng = _rng
	# Only really old houses lose plaster; how much, says this luck, see building.gdshader.
	var kept: float = clampf(1.9 - look.age * 1.7 + _rng.randf_range(-0.12, 0.12), 0.0, 1.0)
	for sketch: MeshSketch in [_brush.base, _brush.near, _brush.fine, _brush.far]:
		sketch.begin_house(minf(foot.lowest, 0.0), minf(kept, 0.97) if look.age > WORN_FROM else 1.0, look.age > 0.35)
	_leaf = MeshSketch.new()
	_leaf.begin_house(minf(foot.lowest, 0.0), 1.0)
	foot.draw(_brush, look.stone)
	# Old houses lean a little, each its own way.
	var tilt: float = look.bent
	_brush.at.basis = Basis(Vector3.RIGHT, Vector3(_rng.randf_range(-0.014, 0.014) * tilt, 1.0, _rng.randf_range(-0.004, 0.012) * tilt), Vector3.BACK)
	if room != null:
		_brush.glass_of_rooms = MeshSketch.new()
		_brush.glass_of_rooms.begin_house(minf(foot.lowest, 0.0), 1.0, look.age > 0.35)
		_glass = _brush.glass_of_rooms
	var door_at: float = _draw_ground()
	_brush.glass_of_rooms = null
	if room != null:
		room.draw(_brush)
		if look.room in KitRoom.WAITING:
			# Beside the room the house is hollow, there panes stay in the windows.
			for side: int in 4:
				for hole: WallHole in room.holes[side]:
					if hole.y > 0.5 and hole not in room.openings(side):
						_wall(side).pane(Vector3(hole.x, hole.y + hole.h * 0.5, _out(side) - 0.17), Vector2(hole.w, hole.h))
	var y: float = _draw_floors()
	wall_top = y
	_draw_roof(y)
	_brush.at = Transform3D.IDENTITY
	_brush.slab_faces = MeshSketch.NO_BACK
	if look.room in KitRoom.WAITING:
		foot.window_beside = room.holes[0].filter(func(hole: WallHole) -> bool: return hole != room.door)
	if foot.gate != null:
		foot.window_beside = [foot.gate]
	var way: float = foot.draw_stairs(_brush, door_at, look.stone, look.beam * 1.4)
	if room != null:
		room.stairs_to = way
	foot.draw_cellar(_brush, clampf(door_at - way * 2.6, -look.width * 0.5 + 1.1, look.width * 0.5 - 1.1), look.stone, look.boards)
	_draw_trade(door_at)
	door = foot.place * Vector3(door_at, 0, look.depth * 0.5 + 0.6)
	if room != null:
		foot.boxes.append_array(room.boxes(wall_top))
	elif _forge != null:
		foot.boxes.append_array(_forge.boxes(look, wall_top))
	else:
		foot.boxes.append([Vector3(0, wall_top * 0.5, 0), Vector3(look.width, wall_top, look.depth), Basis.IDENTITY])
	# Upper floors that lean out over the street.
	var leans: float = _front - look.depth * 0.5
	if leans > 0.05:
		foot.boxes.append([Vector3(0, (look.ground_high + wall_top) * 0.5, look.depth * 0.5 + leans * 0.5), Vector3(look.width, wall_top - look.ground_high, leans), Basis.IDENTITY])


## People can go in by the front door, into the dark or into a room.
func has_hall() -> bool:
	return not _leaf.is_empty()


func has_forge() -> bool:
	return _forge != null


## Before the open gate, behind it, and the fire, for tests and stories.
func forge_spots() -> Dictionary:
	var gate: float = _forge.gate.x
	return {"gate": Vector3(gate, 0, look.depth * 0.5 + 0.7), "inside": Vector3(gate + 0.45, 0, _forge.front - 1.0), "smith": _forge.smith, "fire": _forge.fire}


## Coordinates of one side (front, back, left, right); z = 0 in the middle.
func _wall(side: int) -> HouseBrush:
	return _brush.seen_from(Transform3D(KitFoot.turn_of(side), Vector3.ZERO))


func _out(side: int) -> float:
	return (look.depth if side < 2 else look.width) * 0.5


func _wide(side: int) -> float:
	return look.width if side < 2 else look.depth


func _draw_ground() -> float:
	var door_at: float = 0.0
	for side: int in 4:
		var part := KitGroundFloor.new(_wall(side), look, _wide(side), foot, side)
		if look.ground_is_wood():
			_brush.base.grain = _wall(side).at.basis.x
		if side == 0:
			part.leaf = _leaf
			part.draw_front(_out(side), 0.4 if look.jetty > 0.0 or look.gallery else 0.0, look.density > 0.5)
			door_at = part.door_at
			_door_hole = part.door_hole
			_forge = part.forge
			if _gate_opens:
				foot.gate = part.gate_hole
		elif sides[side] == COVERED:
			_wall(side).sheet(-_wide(side) * 0.5, -0.2, _wide(side) * 0.5, look.ground_high, _out(side), look.ground)
		else:
			part.beside = true
			part.draw_plain(_out(side))
		if room != null:
			room.holes[side] = part.found_holes
			if side == 0:
				room.door = part.door_hole
		_brush.base.grain = Vector3.ZERO
	if look.logs and look.ground_is_wood():
		KitHouseTrim.new(_brush, look).log_heads(0.1, look.ground_high, look.width, look.depth)
	return door_at


## Returns the height of the top of the walls.
func _draw_floors() -> float:
	var trim := KitHouseTrim.new(_brush, look)
	var y: float = look.ground_high
	var front: float = look.depth * 0.5
	var upper: int = look.floors - 1
	var top: float = y + upper * look.floor_high
	for number: int in upper:
		var last: bool = number == upper - 1
		var below: float = front
		if not (look.gallery and last):
			front += look.jetty * (1.0 if number == 0 else 0.7)
		var facade := KitFacade.new(_wall(0), look, look.width, true)
		facade.draw_floor(y, front, below, last, look.oriel and number == 0)
		if look.gallery and last:
			facade.draw_gallery(y, front, top)
		if look.pent_roofs:
			trim.pent_roof(y + 0.12, front, look.width)
		_other_walls(y, front, last)
		if look.logs:
			trim.log_heads(y + 0.05, y + look.floor_high, look.width, look.depth)
		y += look.floor_high
	_front = front
	return y

var _front: float


## Back and sides of an upper floor. The front may lean out, so the sides grow.
func _other_walls(y: float, front: float, last: bool) -> void:
	var deep: float = look.depth * 0.5 + front
	var shift: float = (front - look.depth * 0.5) * 0.5
	for side: int in range(1, 4):
		var wide: float = look.width if side == 1 else deep
		var wall: HouseBrush = _wall(side)
		if side > 1:
			wall = wall.seen_from(Transform3D(Basis.IDENTITY, Vector3(shift if side == 2 else -shift, 0, 0)))
		if sides[side] == COVERED:
			wall.sheet(-wide * 0.5, y, wide * 0.5, y + look.floor_high, _out(side), look.boards if look.build == HouseStyle.Build.BOARDS else look.wall)
			continue
		KitFacade.new(wall, look, wide, sides[side] == SHOWN).draw_floor(y, _out(side), _out(side), last, false)
		if last and side > 1 and look.side_gallery and look.gable_to_street:
			KitHouseTrim.new(wall, look).side_gallery(y, _out(side), wide, look.floor_high)


func _draw_roof(y: float) -> void:
	var deep: float = look.depth * 0.5 + _front
	var middle := Vector3(0, y, (_front - look.depth * 0.5) * 0.5)
	var along: bool = look.gable_to_street
	var turn := Basis.IDENTITY if along else Basis(Vector3.UP, PI * 0.5)
	var roof := KitRoof.new(_brush.seen_from(Transform3D(turn, middle)), look, look.width if along else deep, deep if along else look.width)
	roof.snow = _snow
	# Sides of the roof as left/right, or back/front when the ridge runs along the street.
	var over: Array[float] = [_over(2, look.eaves), _over(3, look.eaves)]
	var ends: Array[float] = [_over(1, look.gable_out * 0.7), look.gable_out if not look.stepped else -0.1]
	if not along:
		over = [look.eaves + (0.4 if look.gallery else 0.0), look.eaves]
		over.reverse()
		ends = [_over(2, look.gable_out), _over(3, look.gable_out)]
		ends.reverse()
	if look.side_gallery and along:
		over = [maxf(over[0], 1.35), maxf(over[1], 1.35)]
	if look.gallery and along:
		ends[1] = maxf(ends[1], 1.2)
	roof.over = over
	roof.ends = ends
	var solid := PackedVector3Array()
	for z: float in [-roof.long * 0.5 - ends[0], roof.long * 0.5 + ends[1]]:
		for x: float in [-roof.span * 0.5 - over[0], 0.0, roof.span * 0.5 + over[1]]:
			solid.append(roof.brush.at * Vector3(x, roof.height_at(x), z))
	foot.ramps.append(solid)
	var hips: Array[bool] = [look.hipped, look.hipped]
	roof.draw(hips)
	roof.draw_gable(-1.0, not along, hips[0], ends[0])
	roof.draw_gable(1.0, true, hips[1], ends[1])
	var trim := KitHouseTrim.new(roof.brush, look)
	if not look.stepped and look.build != HouseStyle.Build.STONE and not look.hipped:
		trim.purlins(roof, 0.0, roof.long * 0.5, ends[1])
		KitHouseTrim.new(roof.brush.seen_from(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)), look).purlins(roof, 0.0, roof.long * 0.5, ends[0])
	if look.cover == KitLook.Cover.WEIGHTED:
		roof.draw_weights()
	elif not along and look.steepness > 0.5 and _brush.chance(0.35 + 0.5 * look.wealth):
		roof.draw_dormers(1, maxi(int(look.width / 3.6), 1))
	if look.chimneys > 0:
		chimney = foot.place * roof.draw_chimneys(look.chimneys)


func _over(side: int, wish: float) -> float:
	return 0.12 if sides[side] == COVERED else wish


## Sign over the door, wheel at the side where the land falls away.
func _draw_trade(door_at: float) -> void:
	var extras := KitHouseExtras.new(_brush, look)
	if look.kind.has("sign"):
		var aside: float = -1.0 if door_at > 0.0 else 1.0
		extras.sign_at(clampf(door_at + aside * 1.35, -look.width * 0.5 + 0.3, look.width * 0.5 - 0.3), look.ground_high - 0.12, _out(0) + 0.05)
	if not look.kind.has("wheel"):
		return
	var side: int = 3 if foot.ends_of(3).x + foot.ends_of(3).y <= foot.ends_of(2).x + foot.ends_of(2).y else 2
	var radius: float = clampf(look.width * 0.21, 1.5, 2.1)
	var wall: HouseBrush = _wall(side)
	var out: float = _out(side) + KitFoot.PROUD + 0.25 + KitHouseExtras.WHEEL_WIDE * 0.5
	var land := func(x: float, z: float) -> float: return foot.ground_at(KitFoot.turn_of(side) * Vector3(x, 0, z))
	var high: float = maxf(land.call(0.0, out), foot.water) + radius * 0.86
	_wheel_at = Transform3D(KitFoot.turn_of(side) * Basis(Vector3.UP, PI * 0.5), KitFoot.turn_of(side) * Vector3(0, high, out))
	_wheel = KitHouseExtras.wheel_mesh(radius, look.beam * 1.5, _rng)
	var way: float = 1.0 if side == 3 else -1.0
	KitHouseExtras.new(wall, look).channel(high + radius + 0.22, out, way * (_wide(side) * 0.5 + 2.2), way * 0.15, land)
	foot.boxes.append([_wheel_at.origin, Vector3(KitHouseExtras.WHEEL_WIDE, radius * 1.7, radius * 1.7), _wheel_at.basis])


## Everything ready for the scene, but not in it yet. Stands where the house stands.
func node() -> Node3D:
	var house := Node3D.new()
	house.transform = foot.place
	var sketches: Array[MeshSketch] = [_brush.base, _brush.near, _brush.fine, _brush.far]
	for i: int in sketches.size():
		if sketches[i].is_empty():
			continue
		var instance: MeshInstance3D = BuildingParts.add_mesh(house, sketches[i])
		instance.visibility_range_end = [PLAIN_FROM, NEAR_REACH, FINE_REACH, REACH][i]
		if i == 3:
			instance.visibility_range_begin = PLAIN_FROM
		if i == 2:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _glass != null and not _glass.is_empty():
		var panes: MeshInstance3D = BuildingParts.add_mesh(house, _glass)
		panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panes.visibility_range_end = PLAIN_FROM
	if not _brush.green.is_empty():
		house.add_child(BuildingParts.leaf_instance(_brush.green.commit(), Vector3.ZERO, NEAR_REACH))
	RoofSnow.add_to(house, _snow, Vector3.ZERO, REACH)
	if _wheel != null:
		var wheel := KitWheel.new()
		wheel.mesh = _wheel.commit()
		wheel.material_override = BuildingParts.material()
		wheel.transform = _wheel_at
		wheel.visibility_range_end = 260.0
		house.add_child(wheel)
	house.add_child(_body())
	for seat: Array in _brush.seats:
		var on: Transform3D = seat[0]
		house.add_child(RestSeat.new(on.origin, on.basis.z, seat[1], 0.49))
	if _forge != null:
		_forge.add_to(house)
	if has_hall():
		leaf = KitDoor.make(_leaf, _door_hole, look.depth * 0.5 - TownGroundFloor.LEAF_DEEP)
		house.add_child(leaf)
	if room != null:
		leaf = room.add_to(house, look.room)
	return house


func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	for box: Array in foot.boxes:
		BuildingParts.add_box(body, box[0], box[1], box[2])
	for corners: PackedVector3Array in foot.ramps:
		var shape := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = corners
		shape.shape = hull
		body.add_child(shape)
	return body
