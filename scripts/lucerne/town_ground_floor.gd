class_name TownGroundFloor
extends RefCounted
## The ground floor of a house on one side: arched doorway, open shop, cart
## gate, barred windows, and the things people leave in front of it.

enum Part { DOOR, SHOP, WINDOW, GATE }

## Door, shop, window, gate.
## So deep in the wall hangs the leaf of a door.
const LEAF_DEEP: float = 0.26
const WIDTHS: Array[float] = [1.12, 1.95, 0.62, 2.25]
const CLOTHS: Array[Color] = [Color(0.52, 0.085, 0.040, 0.35), Color(0.62, 0.36, 0.09, 0.35), Color(0.070, 0.190, 0.200, 0.35), Color(0.60, 0.52, 0.36, 0.35), Color(0.16, 0.22, 0.07, 0.35)]

var brush: HouseBrush
var style: HouseStyle
var width: float
## Ground at the left and right end of this side, over the street.
var ground := Vector2.ZERO
## Not the main front: rooms behind the shop windows are shallow.
var beside: bool = false
## The holes in this wall, known after drawing it.
var found_holes: Array[WallHole] = []
## How deep doors and windows of the front lie in the wall.
var thick: float = 0.30
var _high: float


func _init(on: HouseBrush, with: HouseStyle, wide: float) -> void:
	brush = on
	style = with
	width = wide
	_high = with.ground_high


## The side people walk past. z = wall, lean = how far the next floor stands out.
func draw_front(z: float, lean: float, narrow_street: bool) -> void:
	var parts: Array[Part] = _choose_parts()
	var used: float = 0.0
	for part: Part in parts:
		used += WIDTHS[part]
	var gap: float = (width - used) / (parts.size() + 1)
	var holes: Array[WallHole] = []
	var gaps: Array[Vector2] = []
	var x: float = -width * 0.5
	for part: Part in parts:
		gaps.append(Vector2(x, x + gap))
		x += gap + WIDTHS[part] * 0.5
		holes.append(_hole(part, x))
		x += WIDTHS[part] * 0.5
	gaps.append(Vector2(x, x + gap))
	found_holes = holes
	brush.gloom(0.0, 0.70 if lean > 0.0 else 0.25, _high * 0.5, _high)
	brush.wall(-width * 0.5, width * 0.5, -2.6, _high, z, holes, thick, style.ground, style.stone * Color(1.15, 1.15, 1.15, 1.0))
	_plinth(holes, z, true)
	_corners(z)
	for i: int in parts.size():
		match parts[i]:
			Part.DOOR, Part.GATE:
				_door(holes[i], z, parts[i] == Part.GATE)
			Part.SHOP:
				_shop(holes[i], z)
			Part.WINDOW:
				_small_window(holes[i], z)
	brush.gloom(0.0, 0.35, 0.5, _high)
	for space: Vector2 in gaps:
		if space.y - space.x > 0.75 and brush.chance(0.72):
			_put_something(space, z, narrow_street)
	if lean < 0.1 and brush.chance(0.35):
		_climber(gaps[0].x + 0.35 if brush.chance(0.5) else gaps[-1].y - 0.35, z, brush.rng.randf_range(3.0, 5.5))


## A side without a street: a small window, sometimes stacked wood.
func draw_plain(z: float) -> void:
	var holes: Array[WallHole] = []
	brush.gloom(0.0, 0.3, _high * 0.5, _high)
	if width > 4.0:
		holes.append(_hole(Part.WINDOW, brush.rng.randf_range(-0.3, 0.3) * width))
	_plinth(holes, z, false)
	brush.wall(-width * 0.5, width * 0.5, -2.6, _high, z, holes, 0.22, style.ground, style.stone)
	for hole: WallHole in holes:
		_small_window(hole, z)
	if brush.chance(0.4):
		StreetProps.firewood(brush.near, brush.at * Transform3D(Basis.IDENTITY, Vector3(brush.rng.randf_range(-0.2, 0.2) * width, 0, z + 0.32)), brush.rng, brush.rng.randf_range(1.2, 2.4))
	elif brush.chance(0.5):
		_climber(brush.rng.randf_range(-0.4, 0.4) * width, z, brush.rng.randf_range(2.5, 6.0))


func _choose_parts() -> Array[Part]:
	var parts: Array[Part] = [Part.DOOR]
	var room: float = width - 0.8 - WIDTHS[Part.DOOR]
	if width > 7.6 and brush.chance(0.45):
		parts = [Part.GATE]
		room = width - 0.8 - WIDTHS[Part.GATE]
	for part: Part in [Part.SHOP, Part.SHOP, Part.WINDOW, Part.WINDOW] as Array[Part]:
		var need: float = WIDTHS[part] + 0.45
		if room > need and brush.chance(0.78 if part == Part.SHOP else 0.6):
			room -= need
			if brush.chance(0.5):
				parts.push_front(part)
			else:
				parts.push_back(part)
	return parts


func _hole(part: Part, x: float) -> WallHole:
	match part:
		Part.DOOR:
			return WallHole.make(x, 0.12, WIDTHS[part], 2.2, 0.56 if style.build != HouseStyle.Build.BOARDS else 0.18)
		Part.GATE:
			return WallHole.make(x, 0.0, WIDTHS[part], minf(2.55, _high - 0.2), 0.95)
		Part.SHOP:
			return WallHole.make(x, 0.95, WIDTHS[part], 1.30, 0.28 if style.build == HouseStyle.Build.STONE else 0.0)
	return WallHole.make(x, 1.35, WIDTHS[part], 0.68)


## Rough foot of the wall, thicker than the wall itself. It follows the ground.
func _plinth(holes: Array[WallHole], z: float, stony: bool) -> void:
	var from: float = -width * 0.5 - 0.04
	for hole: WallHole in holes:
		if hole.y < 0.5:
			_plinth_part(from, hole.x - hole.w * 0.5 - 0.30, z, stony)
			from = hole.x + hole.w * 0.5 + 0.30
	_plinth_part(from, width * 0.5 + 0.04, z, stony)


func _plinth_part(a: float, b: float, z: float, stony: bool) -> void:
	if b - a < 0.2:
		return
	var stone: Color = style.stone * Color(0.90, 0.88, 0.84, 1.0)
	var low := Vector2(lerpf(ground.x, ground.y, a / width + 0.5), lerpf(ground.x, ground.y, b / width + 0.5))
	var high: Vector2 = low + Vector2(1, 1) * brush.rng.randf_range(0.34, 0.48)
	var out := Vector3(0, 0, 0.075)
	var back := Vector3(a, high.x, z)
	var end := Vector3(b, high.y, z)
	var down := Vector3(0, -1.2, 0)
	var parts: int = maxi(ceili((b - a) / 1.7), 1)
	for i: int in parts:
		var p: Vector3 = back.lerp(end, float(i) / parts)
		var q: Vector3 = back.lerp(end, float(i + 1) / parts)
		brush.face(brush.base, p + out + down, q + out + down, q + out, p + out, Vector3.BACK, stone * Color(0.7, 0.7, 0.7, 1.0))
		brush.face(brush.base, p, q, q + out, p + out, Vector3.UP, stone)
	brush.face(brush.base, back, back + out, back + out + down, back + down, Vector3.LEFT, stone)
	brush.face(brush.base, end, end + out, end + out + down, end + down, Vector3.RIGHT, stone)
	if stony:
		StoneWork.courses(brush.fine, brush.at * Transform3D(Basis.IDENTITY, Vector3(a, 0, z + 0.075)), b - a, low - Vector2(0.12, 0.12), high, brush.rng, stone, 0.23, 0.045)


func _corners(z: float) -> void:
	quoins(brush, width, maxf(ground.x, ground.y) + 0.45, _high - 0.04, z, style.stone * Color(1.0, 0.98, 0.94, 1.0))


## Corner stones, long and short in turns. The next side has them the other way round.
static func quoins(on: HouseBrush, wide: float, from: float, to: float, z: float, color: Color) -> void:
	var rows: int = int((to - from) / 0.40)
	var place: Transform3D = on.at * Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	for i: int in rows:
		var y0: float = lerpf(from, to, float(i) / rows)
		var y1: float = lerpf(from, to, float(i + 1) / rows)
		for side: float in [-1.0, 1.0]:
			var long: float = (0.54 if (i % 2 == 0) == (side > 0.0) else 0.32) + on.rng.randf_range(-0.04, 0.05)
			var outer: float = side * (wide * 0.5 + 0.012)
			var inner: float = side * (wide * 0.5 - long)
			var lean: float = on.rng.randf_range(-0.02, 0.02)
			StoneWork.block(on.fine, place, Vector2(minf(outer, inner), y0), Vector2(maxf(outer, inner), y0), Vector2(maxf(outer, inner) + (lean if side < 0.0 else 0.0), y1),
					Vector2(minf(outer, inner) + (lean if side > 0.0 else 0.0), y1), 0.030, StoneWork.tone(color, on.rng, 0.13), 0.007, 0.018)


func _door(hole: WallHole, z: float, gate: bool) -> void:
	var stone: Color = style.stone * Color(1.08, 1.06, 1.0, 1.0)
	_draw_leaf(hole, z - LEAF_DEEP, gate)
	_behind_door(hole, z, gate)
	brush.stone_frame(hole, z, stone, 0.30 if gate else 0.24)
	if not gate:
		brush.slab(Vector3(hole.x, -0.06, z + 0.18), Vector3(hole.w + 0.7, 0.34, 0.62), brush.shade(stone, 0.1))
		brush.slab(Vector3(hole.x, -0.16, z + 0.52), Vector3(hole.w + 0.9, 0.36, 0.50), brush.shade(stone, 0.1))
	if brush.chance(0.45):
		_lantern(Vector3(hole.x + hole.w * 0.5 + 0.48, 2.05, z))


func _draw_leaf(hole: WallHole, deep: float, gate: bool) -> void:
	var leaf: Color = brush.shade(style.boards * (0.75 if gate else 0.9), 0.2) if brush.chance(0.6) else style.shutter * 0.75
	leaf.a = 0.0
	var boards: int = roundi(hole.w / 0.26)
	for i: int in boards:
		brush.slab(Vector3(hole.x + ((i + 0.5) / boards - 0.5) * hole.w, hole.y + hole.h * 0.5, deep), Vector3(hole.w / boards - 0.012, hole.h, 0.07), brush.shade(leaf, 0.14))
	# Iron straps, a ring to pull, the threshold.
	for up: float in [0.24, 0.66]:
		brush.trim(Vector3(hole.x - hole.w * 0.06, hole.y + hole.h * up, deep + 0.045), Vector3(hole.w * 0.80, 0.075, 0.03), BuildingParts.DARK)
	brush.trim(Vector3(hole.x + hole.w * 0.36, hole.y + 1.02, deep + 0.06), Vector3(0.10, 0.16, 0.05), BuildingParts.DARK * 1.6)
	if gate:
		brush.trim(Vector3(hole.x, hole.y + hole.h * 0.5, deep + 0.05), Vector3(0.10, hole.h, 0.05), leaf * 0.6)


## The dark house behind the gaps between the boards.
func _behind_door(hole: WallHole, z: float, _gate: bool) -> void:
	brush.sheet(hole.left(), hole.y, hole.right(), hole.top(), z - LEAF_DEEP - 0.02, BuildingParts.DARK * 0.6)


func _lantern(p: Vector3) -> void:
	brush.thing(p + Vector3(0, 0.26, 0.17), Vector3(0.05, 0.05, 0.36), BuildingParts.DARK)
	for turn: int in 4:
		var side: HouseBrush = brush.seen_from(Transform3D(Basis(Vector3.UP, turn * PI * 0.5), p + Vector3(0, 0.05, 0.32)))
		side.near.quad(side.at * Vector3(-0.08, -0.12, 0.08), side.at * Vector3(-0.08, 0.12, 0.08), side.at * Vector3(0.08, 0.12, 0.08), side.at * Vector3(0.08, -0.12, 0.08), Color(0.05, 0.05, 0.31, HouseBrush.PANE_ALPHA))
	brush.thing(p + Vector3(0, 0.19, 0.32), Vector3(0.22, 0.05, 0.22), BuildingParts.DARK)
	brush.thing(p + Vector3(0, -0.09, 0.32), Vector3(0.20, 0.04, 0.20), BuildingParts.DARK)


## Open workshop window: a dim room behind, a counter that folds down, an
## awning of wood or cloth and the sign of the trade.
func _shop(hole: WallHole, z: float) -> void:
	# At a corner two shops must not reach into each other.
	var deep: float = 0.55 if beside else 1.1
	var left: float = hole.x - hole.w * 0.5
	var right: float = hole.x + hole.w * 0.5
	var top: float = hole.y + hole.h
	var wood: Color = style.boards * 0.7
	wood.a = 0.0
	brush.gloom(0.30, 0.60, hole.y, top)
	brush.sheet(left - 0.3, hole.y - 0.3, right + 0.3, top + 0.2, z - deep, wood)
	brush.face(brush.base, Vector3(left, hole.y, z - 0.3), Vector3(right, hole.y, z - 0.3), Vector3(right, hole.y, z - deep), Vector3(left, hole.y, z - deep), Vector3.UP, wood)
	brush.face(brush.base, Vector3(left, top, z - 0.3), Vector3(right, top, z - 0.3), Vector3(right, top, z - deep), Vector3(left, top, z - deep), Vector3.DOWN, wood)
	for side: float in [-1.0, 1.0]:
		var x: float = hole.x + side * hole.w * 0.5
		brush.face(brush.base, Vector3(x, hole.y, z - 0.3), Vector3(x, top, z - 0.3), Vector3(x, top, z - deep), Vector3(x, hole.y, z - deep), Vector3(-side, 0, 0), wood)
	# A lamp at the back lights the room in the evening.
	brush.pane(Vector3(hole.x + 0.45, hole.y + 0.95, z - deep + 0.03), Vector2(0.34, 0.34))
	brush.gloom(0.35, 0.35, 0.0, 1.0)
	brush.trim(Vector3(hole.x - 0.2, hole.y + 0.72, z - deep + 0.14), Vector3(hole.w * 0.6, 0.05, 0.26), style.boards)
	for i: int in 3:
		StreetProps.pot(brush.near, brush.at * Vector3(hole.x - 0.65 + i * 0.35, hole.y + 0.745, z - deep + 0.15), brush.rng, brush.rng.randf_range(0.6, 0.95))
	brush.gloom(0.0, 0.3, 0.5, _high)
	for side: float in [-1.0, 1.0]:
		brush.slab(Vector3(hole.x + side * (hole.w * 0.5 + 0.03), hole.y + hole.h * 0.5, z + 0.03), Vector3(0.15, hole.h + 0.1, 0.18), brush.shade(style.beam))
	if hole.rise <= 0.0:
		brush.slab(Vector3(hole.x, top + 0.07, z + 0.04), Vector3(hole.w + 0.36, 0.18, 0.20), brush.shade(style.beam))
	var counter: float = z + 0.22
	brush.solid(Vector3(hole.x, hole.y - 0.02, counter - 0.05), Vector3(hole.w + 0.12, 0.08, 0.72))
	brush.block(Vector3(hole.x, hole.y - 0.02, counter - 0.05), Vector3(hole.w + 0.12, 0.08, 0.72), brush.shade(style.boards * 1.15))
	for side: float in [-0.7, 0.7]:
		brush.bracket(Vector3(hole.x + side, hole.y - 0.06, z + 0.04), 0.42, 0.45, 0.09, style.beam)
	var trade: ShopGoods.Trade = (brush.rng.randi() % ShopGoods.Trade.size()) as ShopGoods.Trade
	ShopGoods.lay_out(brush.near, brush.at * Transform3D(Basis.IDENTITY, Vector3(hole.x, hole.y + 0.03, counter)), hole.w, trade, brush.rng)
	ShopGoods.hang_sign(brush.near, brush.at * Transform3D(Basis.IDENTITY, Vector3(hole.x + hole.w * 0.5 + 0.26, _high - 0.36, z)), trade)
	if brush.chance(0.6):
		_awning(Vector3(hole.x, top + 0.20, z + 0.08), hole.w + 0.35, CLOTHS[brush.rng.randi() % CLOTHS.size()])
	else:
		brush.block(Vector3(hole.x, top + 0.12, z + 0.46), Vector3(hole.w + 0.1, 0.06, 0.85), brush.shade(style.boards), Basis(Vector3.RIGHT, 0.34))
		for side: float in [-1.0, 1.0]:
			brush.stick(Vector3(hole.x + side * hole.w * 0.46, hole.y + 0.75, z + 0.08), Vector3(hole.x + side * hole.w * 0.46, top - 0.02, z + 0.80), 0.022, BuildingParts.DARK, 4)


## Sagging cloth over a pole, striped by its seams.
func _awning(p: Vector3, wide: float, color: Color) -> void:
	const STRIPS: int = 5
	const REACH: float = 1.0
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	for i: int in STRIPS:
		var x0: float = p.x + (float(i) / STRIPS - 0.5) * wide
		var x1: float = p.x + (float(i + 1) / STRIPS - 0.5) * wide
		var tone: Color = color if i % 2 == 0 else color.lerp(Color(0.62, 0.52, 0.34, 0.35), 0.55)
		tone.a = 0.35
		var rows: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(REACH * 0.5, -0.24), Vector2(REACH, -0.40), Vector2(REACH + 0.02, -0.62)]
		for k: int in 3:
			var a := Vector3(x0, p.y + rows[k].x * 0.0 + rows[k].y, p.z + rows[k].x)
			var b := Vector3(x1, a.y, a.z)
			var c := Vector3(x1, p.y + rows[k + 1].y, p.z + rows[k + 1].x)
			var d := Vector3(x0, c.y, c.z)
			brush.face(brush.base, a, b, c, d, Vector3(0, 1, 1), tone)
			brush.face(brush.base, a, b, c, d, Vector3(0, -1, -1), tone * Color(0.55, 0.55, 0.55, 1.0))
	brush.stick(Vector3(p.x - wide * 0.52, p.y - 0.42, p.z + REACH), Vector3(p.x + wide * 0.52, p.y - 0.42, p.z + REACH), 0.025, style.beam, 5)
	for side: float in [-1.0, 1.0]:
		brush.stick(Vector3(p.x + side * wide * 0.49, p.y - 0.85, p.z - 0.04), Vector3(p.x + side * wide * 0.49, p.y - 0.42, p.z + REACH), 0.022, style.beam, 5)


func _small_window(hole: WallHole, z: float) -> void:
	brush.pane(Vector3(hole.x, hole.y + hole.h * 0.5, z - 0.2), Vector2(hole.w, hole.h))
	brush.stone_frame(hole, z, style.stone * Color(1.25, 1.25, 1.25, 1.0), 0.16)
	brush.trim(Vector3(hole.x, hole.y - 0.082, z + 0.05), Vector3(hole.w + 0.35, 0.13, 0.22), style.stone * Color(1.25, 1.25, 1.25, 1.0))
	for i: int in 3:
		brush.stick(Vector3(hole.x + (i - 1) * 0.18, hole.y, z - 0.08), Vector3(hole.x + (i - 1) * 0.18, hole.y + hole.h, z - 0.08), 0.014, BuildingParts.DARK, 4)


## Something ordinary in a gap between door and window.
func _put_something(space: Vector2, z: float, narrow: bool) -> void:
	var wide: float = space.y - space.x
	var x: float = (space.x + space.y) * 0.5
	var stands := Transform3D(Basis(Vector3.UP, brush.rng.randf_range(-0.12, 0.12)), Vector3(x, 0, z + 0.42))
	var place: Transform3D = brush.at * stands
	match brush.rng.randi() % 8:
		0:
			StreetProps.barrel(brush.near, place, brush.rng)
			brush.solid(Vector3(0, 0.45, 0), Vector3(0.60, 0.90, 0.60), stands)
			if wide > 1.4:
				StreetProps.barrel(brush.near, place * Transform3D(Basis.IDENTITY, Vector3(0.62, 0, 0.05)), brush.rng, 0.8)
				brush.solid(Vector3(0.62, 0.36, 0.05), Vector3(0.48, 0.72, 0.48), stands)
		1:
			StreetProps.crate(brush.near, place, brush.rng)
			brush.solid(Vector3(0, 0.27, 0), Vector3(0.74, 0.54, 0.56), stands)
			StreetProps.basket(brush.near, place * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.5, 0)), brush.rng)
		2:
			StreetProps.bench(brush.near, place, minf(wide - 0.1, 1.7), brush.rng)
			brush.seat(stands, minf(wide - 0.1, 1.7))
		3:
			StreetProps.firewood(brush.near, place * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.10)), brush.rng, minf(wide - 0.1, 2.2))
			brush.solid(Vector3(0, 0.42, -0.10), Vector3(minf(wide - 0.1, 2.2), 0.85, 0.42), stands)
		4:
			StreetProps.sacks(brush.near, place, brush.rng)
			brush.solid(Vector3(0, 0.25, 0), Vector3(0.70, 0.50, 0.50), stands)
		5:
			StreetProps.ladder(brush.near, brush.at * Vector3(x, 0, z + 0.75), brush.at * Vector3(x + 0.25, _high - 0.05, z + 0.12), brush.at.basis.x)
		6:
			if narrow or wide < 1.3:
				StreetProps.basket(brush.near, place, brush.rng)
			else:
				StreetProps.handcart(brush.near, place * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.30)), brush.rng)
				brush.solid(Vector3(0, 0.45, 0.30), Vector3(1.5, 0.9, 1.0), stands)
		_:
			_tub(Vector3(x, 0, z + 0.36))


## Half a barrel with a bush in it.
func _tub(p: Vector3) -> void:
	brush.near.stick(brush.at * p, brush.at * (p + Vector3.UP * 0.42), 0.24, 0.30, 9, brush.shade(style.boards * 0.8))
	brush.solid(p + Vector3.UP * 0.21, Vector3(0.54, 0.42, 0.54))
	for i: int in 13:
		var out := Vector3(brush.rng.randf_range(-1, 1), brush.rng.randf_range(0.2, 1.2), brush.rng.randf_range(-0.6, 1))
		brush.leaves(p + Vector3.UP * 0.55 + out * 0.20, out, brush.rng.randf_range(0.30, 0.48), TownFacade.HERB)
	for i: int in 5:
		brush.blossom(p + Vector3(brush.rng.randf_range(-0.28, 0.28), brush.rng.randf_range(0.65, 0.9), brush.rng.randf_range(0.1, 0.3)), 0.05, TownFacade.BLOSSOMS[i % 2])


## Vine or ivy: a crooked stem and leaves that spread as it climbs.
func _climber(x: float, z: float, high: float) -> void:
	var last := Vector3(x, 0, z + 0.06)
	var steps: int = int(high / 0.45)
	for i: int in steps:
		var next := Vector3(last.x + brush.rng.randf_range(-0.16, 0.16), (i + 1) * 0.45, z + 0.06)
		brush.stick(last, next, lerpf(0.045, 0.015, float(i) / steps), BuildingParts.OLD_LOG, 4)
		var spread: float = 0.15 + 0.75 * sin(PI * clampf((i + 1.0) / steps, 0.0, 0.92))
		for k: int in 6:
			var p: Vector3 = next + Vector3(brush.rng.randf_range(-spread, spread), brush.rng.randf_range(-0.3, 0.3), 0.05)
			brush.leaves(p, Vector3(brush.rng.randf_range(-0.4, 0.4), brush.rng.randf_range(-0.1, 0.5), 1.0), brush.rng.randf_range(0.36, 0.58), Color(0.085, 0.165, 0.030))
		last = next


## Walk under the upper floors: round arches on pillars, the real wall behind.
func draw_arcade(z: float, deep: float) -> void:
	var count: int = maxi(roundi(width / 3.0), 2)
	var bay: float = width / count
	var holes: Array[WallHole] = []
	for i: int in count:
		holes.append(WallHole.make((i + 0.5 - count * 0.5) * bay, -2.6, bay - 0.72, 2.6 + minf(_high - 0.28, 2.75), minf((bay - 0.72) * 0.5, 1.1)))
	var stone: Color = style.stone * Color(1.2, 1.2, 1.2, 1.0)
	brush.gloom(0.0, 0.2, 1.0, _high)
	brush.wall(-width * 0.5, width * 0.5, -2.6, _high, z, holes, 0.55, style.ground, stone)
	for hole: WallHole in holes:
		brush.stone_frame(WallHole.make(hole.x, 0.0, hole.w, hole.h - 2.6, hole.rise), z, stone, 0.26)
	brush.gloom(0.35, 0.7, 0.0, _high)
	var inside: HouseBrush = brush.seen_from(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	inside.wall(-width * 0.5, width * 0.5, -2.6, _high, -z + 0.55, holes, 0.0, style.ground, stone)
	brush.face(brush.base, Vector3(-width * 0.5, _high, z), Vector3(width * 0.5, _high, z), Vector3(width * 0.5, _high, z - deep), Vector3(-width * 0.5, _high, z - deep), Vector3.DOWN, style.boards * 0.7)
	var beams: int = int(width / 0.9)
	for i: int in beams:
		brush.thing(Vector3(((i + 0.5) / beams - 0.5) * width, _high - 0.10, z - deep * 0.5 - 0.25), Vector3(0.18, 0.20, deep - 0.5), brush.shade(style.beam))
