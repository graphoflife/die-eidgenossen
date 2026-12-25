class_name KitGroundFloor
extends TownGroundFloor
## Ground floor of a house of the kit: the kind of house says which doors and
## windows it has, and everything in front of it stands on the land.

const PARTS: Dictionary[String, Part] = {"door": Part.DOOR, "shop": Part.SHOP, "window": Part.WINDOW, "gate": Part.GATE}

var look: KitLook
var foot: KitFoot
var side: int = 0
## Middle of the main door, seen from outside. Known after draw_front().
var door_at: float = 0.0
## The hole of the main door.
var door_hole: WallHole
var _has_bench: bool = false
## Takes the leaf of the front door, so that it can swing; null = it belongs to the wall.
var leaf: MeshSketch
## The workshop behind an open gate, or null.
var forge: KitForge
var gate_hole: WallHole


func _init(on: HouseBrush, with: KitLook, wide: float, on_foot: KitFoot, which: int) -> void:
	super(on, with, wide)
	look = with
	foot = on_foot
	side = which
	if look.room != "":
		thick = KitRoom.THICK
	# Where the land stands above the floor the rough foot of the wall climbs along.
	ground = foot.ends_of(side).max(Vector2.ONE * -0.30)


## The land in front of this wall, over the floor.
func _land(x: float, out: float) -> float:
	return foot.ground_at(KitFoot.turn_of(side) * Vector3(x, 0, out))


func _choose_parts() -> Array[Part]:
	var parts: Array[Part] = []
	var room: float = width - 0.6
	var wishes: Array = look.kind.front
	# The door first, then what still finds room, from the middle outwards.
	for wish: String in ["door", "gate", "shop", "window"]:
		for i: int in wishes.count(wish):
			var need: float = WIDTHS[PARTS[wish]] + 0.42
			if room > need:
				room -= need
				parts.append(PARTS[wish])
	var row: Array[Part] = []
	for part: Part in parts:
		if row.size() % 2 == 1:
			row.push_front(part)
		else:
			row.push_back(part)
	if brush.chance(0.5):
		row.reverse()
	return row


func _hole(part: Part, x: float) -> WallHole:
	match part:
		Part.DOOR:
			door_at = x
			door_hole = WallHole.make(x, 0.10, WIDTHS[part], minf(2.15, _high - (0.40 if look.room != "" else 0.22)), 0.0 if look.ground_is_wood() else (0.22 if look.wealth < 0.6 else 0.56))
			return door_hole
		Part.GATE:
			if not look.kind.front.has("door"):
				door_at = x
			return WallHole.make(x, 0.02, WIDTHS[part], minf(2.55, _high - 0.2), 0.0 if look.ground_is_wood() else 0.75)
		Part.WINDOW:
			return WallHole.make(x, minf(0.84 if look.room in KitRoom.WAITING else 1.02, _high - look.ground_light.y - 0.4) if not look.is_blind() else 1.45, look.ground_light.x, look.ground_light.y)
	return super(part, x)


## The door of a house with a room is a leaf of its own that swings, see KitRoom.
func _door(hole: WallHole, z: float, gate: bool) -> void:
	if gate and side == 0:
		gate_hole = hole
	if gate and side == 0 and look.open_gate:
		_open_gate(hole, z)
		return
	if look.nailed and side == 0:
		KitShutters.nail_up(brush, hole, z)
	if look.room == "" or gate:
		super(hole, z, gate)
		return
	var stone: Color = look.stone * Color(1.08, 1.06, 1.0, 1.0)
	brush.stone_frame(hole, z, stone, 0.24)
	# The threshold goes through the wall, a step lies before it.
	brush.block(Vector3(hole.x, -0.04, z + 0.06), Vector3(hole.w + 0.1, 0.28, 0.86), brush.shade(stone, 0.1))
	brush.slab(Vector3(hole.x, -0.16, z + 0.52), Vector3(hole.w + 0.9, 0.36, 0.50), brush.shade(stone, 0.1))
	_lantern(Vector3(hole.x + hole.w * 0.5 + 0.48, 2.05, z))


## The leaf of the front door is a piece of its own, so that it can swing.
func _draw_leaf(hole: WallHole, deep: float, gate: bool) -> void:
	if not _swings(gate):
		super(hole, deep, gate)
		return
	var on: HouseBrush = brush
	brush = on.unseen()
	brush.base = leaf
	brush.near = leaf
	brush.fine = leaf
	brush.far = on.far
	super(hole, deep, gate)
	brush = on


func _behind_door(hole: WallHole, z: float, gate: bool) -> void:
	if not _swings(gate):
		super(hole, z, gate)
		return
	# From afar it stays painted on the wall.
	var on: HouseBrush = brush
	brush = on.unseen()
	brush.far = on.far
	super(hole, z, gate)
	brush = on.seen_from(Transform3D.IDENTITY)
	brush.far = null
	KitDoor.hall(brush, hole, z)
	brush = on


func _swings(gate: bool) -> bool:
	return leaf != null and side == 0 and not gate and not look.closed and look.room == ""


func _small_window(hole: WallHole, z: float) -> void:
	# Land that stands against the wall must not hide a window.
	if maxf(ground.x, ground.y) > hole.y - 0.1:
		return
	# Into a house with a laid table one may look.
	if look.room not in KitRoom.WAITING:
		brush.pane(Vector3(hole.x, hole.y + hole.h * 0.5, z - 0.17), Vector2(hole.w, hole.h))
	var frame: Color = look.beam if look.ground_is_wood() else look.stone * Color(1.3, 1.28, 1.22, 1.0)
	if look.ground_is_wood():
		brush.slab(Vector3(hole.x, hole.y - 0.06, z + 0.05), Vector3(hole.w + 0.34, 0.11, 0.22), frame)
		brush.slab(Vector3(hole.x, hole.top() + 0.08, z + 0.045), Vector3(hole.w + 0.30, 0.15, 0.16), frame)
		for way: float in [-1.0, 1.0]:
			brush.slab(Vector3(hole.x + way * (hole.w * 0.5 + 0.06), hole.y + hole.h * 0.5, z + 0.045), Vector3(0.13, hole.h, 0.13), frame)
	else:
		brush.stone_frame(hole, z, frame, 0.15)
	if look.room not in KitRoom.WAITING:
		brush.trim(Vector3(hole.x, hole.y + hole.h * 0.62, z - 0.12), Vector3(hole.w, 0.05, 0.05), look.beam * 1.3)
	brush.trim(Vector3(hole.x, hole.y + hole.h * 0.5, z - 0.12), Vector3(0.05 if look.room not in KitRoom.WAITING else 0.035, hole.h, 0.05), look.beam * 1.3)
	if look.is_blind() or side == 1:
		return
	var on: HouseBrush = brush
	if look.closed:
		brush = on.unseen()
		KitShutters.close(on, look, hole, z)
	if brush.chance(look.shutters * 0.8):
		_leaves_of_shutters(hole, z)
	if look.closed and not look.nailed:
		brush = on
	if side == 0 and look.room not in KitRoom.WAITING and brush.chance(0.15 + 0.35 * look.wealth):
		TownFacade.new(brush, style, width, true)._herb_box(hole, z)
	brush = on


func _shop(hole: WallHole, z: float) -> void:
	if not look.closed:
		super(hole, z)
		return
	KitShutters.board_up(brush, look, hole, z)
	var on: HouseBrush = brush
	brush = on.unseen()
	super(hole, z)
	brush = on


## The same numbers of luck as a shut gate, so that nothing else of the house changes.
func _open_gate(hole: WallHole, z: float) -> void:
	var on: HouseBrush = brush
	brush = on.unseen()
	super._door(hole, z, true)
	brush = on
	var after: int = brush.rng.state
	brush.stone_frame(hole, z, look.stone * Color(1.08, 1.06, 1.0, 1.0), 0.30)
	forge = KitForge.new(hole, z, look)
	forge.draw(brush, look)
	brush.rng.state = after


func _leaves_of_shutters(hole: WallHole, z: float) -> void:
	var broad: float = hole.w * 0.52
	for way: float in [-1.0, 1.0]:
		var hinge := Vector3(hole.x + way * (hole.w * 0.5 + 0.16), hole.y + hole.h * 0.5, z + 0.12)
		var turn := Basis(Vector3.UP, -way * brush.rng.randf_range(0.06, 0.28))
		var tone: Color = brush.shade(look.shutter, 0.08)
		brush.block(hinge + turn * Vector3(way * broad * 0.5, 0, 0), Vector3(broad, hole.h + 0.06, 0.04), tone, turn)
		for share: float in [-0.3, 0.3]:
			brush.trim(hinge + turn * Vector3(way * broad * 0.5, hole.h * share, 0.03), Vector3(broad * 0.94, 0.08, 0.03), tone * 0.72, turn)


## Side or back: a window every few metres, and what leans there stands on the land.
func draw_plain(z: float) -> void:
	var holes: Array[WallHole] = []
	brush.gloom(0.0, 0.3, _high * 0.5, _high)
	var from: float = 0.0
	if look.kind.has("barn") and side > 1 and width > 9.0:
		# The rear part of a farmhouse belongs to the cows and the hay.
		from = float(look.kind.barn) * width
		var way: float = -1.0 if side == 2 else 1.0
		var gate: WallHole = _hole(Part.GATE, way * (width * 0.5 - from * 0.5))
		if absf(_land(gate.x, z + 0.8)) < 0.7:
			holes.append(gate)
			_door(gate, z, true)
	var room: float = width - from
	var middle: float = (from * 0.5) * (1.0 if side == 2 else -1.0)
	var count: int = clampi(int(room / 3.3), 1, 4) if not look.is_blind() else 1
	for i: int in count:
		if brush.chance(0.85):
			holes.append(_hole(Part.WINDOW, middle + ((i + 0.5) / count - 0.5) * room + brush.rng.randf_range(-0.25, 0.25)))
	_plinth(holes, z, false)
	found_holes = holes
	brush.wall(-width * 0.5, width * 0.5, -0.2, _high, z, holes, thick if look.room != "" else 0.22, style.ground, style.stone)
	for hole: WallHole in holes:
		if hole.w < 1.4:
			_small_window(hole, z)
	var x: float = brush.rng.randf_range(-0.3, 0.3) * width
	var low: float = _land(x, z + 0.4)
	if brush.chance(0.65 * float(look.kind.things)) and low > -0.9 and low < 0.4:
		var wide: float = brush.rng.randf_range(1.2, 2.4)
		StreetProps.firewood(brush.near, brush.at * Transform3D(Basis.IDENTITY, Vector3(x, low, z + KitFoot.PROUD + 0.32)), brush.rng, wide)
		brush.solid(Vector3(x, low + 0.42, z + KitFoot.PROUD + 0.32), Vector3(wide, 0.85, 0.42))
	elif brush.chance(0.5):
		_climber(x, z, brush.rng.randf_range(2.5, 6.0))


## The foot of the kit carries the wall already; only where the land stands
## higher than the floor the wall needs its rough stones.
func _plinth(holes: Array[WallHole], z: float, stony: bool) -> void:
	if maxf(ground.x, ground.y) > -0.02 and not look.ground_is_wood():
		super(holes, z, stony)


func _corners(z: float) -> void:
	if not look.ground_is_wood():
		quoins(brush, width, 0.12, _high - 0.04, z, look.stone * Color(1.15, 1.12, 1.06, 1.0))


func _put_something(space: Vector2, z: float, narrow: bool) -> void:
	var x: float = (space.x + space.y) * 0.5
	var low: float = _land(x, z + 0.55)
	# Before a high foot things would stand in the shade of the stairs.
	if low < -1.1 or low > 0.5 or not brush.chance(float(look.kind.things) * (1.0 if not _has_bench else 0.8)):
		return
	if not _has_bench and not look.is_blind() and space.y - space.x > 1.0:
		_has_bench = true
		var stands := Transform3D(Basis.IDENTITY, Vector3(x, low, z + KitFoot.PROUD + 0.28))
		StreetProps.bench(brush.near, brush.at * stands, minf(space.y - space.x - 0.1, 1.7), brush.rng)
		brush.seat(stands, minf(space.y - space.x - 0.1, 1.7))
		return
	var on_land := brush.seen_from(Transform3D(Basis.IDENTITY, Vector3(0, low, 0)))
	var whole: HouseBrush = brush
	brush = on_land
	# No ladders (5): they stand before the windows here.
	while _next_is_ladder():
		brush.rng.randi()
	super(space, z + KitFoot.PROUD, narrow)
	brush = whole


## The rule for town houses first turns the thing a little, then chooses it.
func _next_is_ladder() -> bool:
	var before: int = brush.rng.state
	brush.rng.randf_range(-0.12, 0.12)
	var ladder: bool = brush.rng.randi() % 8 == 5
	brush.rng.state = before
	return ladder


func _climber(x: float, z: float, high: float) -> void:
	if look.age > 0.3 and absf(_land(x, z + 0.4)) < 0.8:
		_vine(x, z, high)


## A crooked stem with side shoots, and many small leaves around them.
func _vine(x: float, z: float, high: float) -> void:
	const PACE: float = 0.30
	var last := Vector3(x, 0, z + 0.05)
	var steps: int = int(high / PACE)
	for i: int in steps:
		var part: float = float(i + 1) / steps
		var next := Vector3(last.x + brush.rng.randf_range(-0.12, 0.12), (i + 1) * PACE, z + 0.05)
		brush.stick(last, next, lerpf(0.04, 0.012, part), BuildingParts.OLD_LOG, 4)
		var spread: float = 0.10 + 0.62 * sin(PI * clampf(part, 0.0, 0.92))
		for k: int in 13:
			var p: Vector3 = next + Vector3(brush.rng.randfn(0.0, spread * 0.55), brush.rng.randf_range(-0.2, 0.2), brush.rng.randf_range(0.02, 0.09))
			brush.leaves(p, Vector3(brush.rng.randf_range(-0.5, 0.5), brush.rng.randf_range(-0.1, 0.6), 1.0), brush.rng.randf_range(0.13, 0.21), Color(0.085, 0.165, 0.030))
		last = next
