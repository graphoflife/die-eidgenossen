class_name TownFacade
extends RefCounted
## One upper floor on one side of a house: windows set deep into the wall,
## timber frame with braces, shutters, herb boxes, gallery and oriel.

const REVEAL: float = 0.17
const HERB := Color(0.100, 0.190, 0.040)
const BLOSSOMS: Array[Color] = [Color(0.72, 0.09, 0.05), Color(0.85, 0.50, 0.05), Color(0.80, 0.74, 0.60), Color(0.50, 0.12, 0.35)]

var brush: HouseBrush
var style: HouseStyle
var width: float
## Full detail only where people walk past.
var shown: bool = true


func _init(on: HouseBrush, with: HouseStyle, wide: float, detailed: bool) -> void:
	brush = on
	style = with
	width = wide
	shown = detailed
	brush.slab_faces = MeshSketch.NO_BACK if shown else MeshSketch.NO_BACK_NO_TOP


## y = floor, z = how far this floor stands out.
func draw_floor(y: float, z: float, below: float, top: bool, with_oriel: bool) -> void:
	var high: float = style.floor_high
	var groups: Array[WallHole] = _window_groups(y, with_oriel)
	var color: Color = style.boards if style.build == HouseStyle.Build.BOARDS else style.wall
	# Darker towards the floor or roof that leans out above.
	brush.gloom(0.0, 0.62 if style.jetty > 0.0 or top else 0.25, y + high * 0.45, y + high)
	if style.build == HouseStyle.Build.BOARDS:
		brush.base.grain = brush.at.basis.x if style.lying else brush.at.basis.y
	brush.wall(-width * 0.5, width * 0.5, y, y + high, z, groups, REVEAL, color, color * Color(0.8, 0.8, 0.8, 1.0) if style.build != HouseStyle.Build.STONE else style.stone * Color(1.2, 1.2, 1.2, 1.0))
	brush.base.grain = Vector3.ZERO
	for group: WallHole in groups:
		_window(group, z)
	if with_oriel:
		_oriel(y, z)
	match style.build:
		HouseStyle.Build.TIMBER:
			_timber_frame(y, z, groups)
		HouseStyle.Build.BOARDS:
			_board_frame(y, z)
		HouseStyle.Build.STONE:
			_corner_stones(y, z)
	if z > below + 0.01:
		_jetty(y, z, below)


## Windows of one floor, side by side with even gaps.
func _window_groups(y: float, with_oriel: bool) -> Array[WallHole]:
	var groups: Array[WallHole] = []
	var lights: int = 1
	var count: int = 0
	var kind: HouseStyle.Windows = style.windows if shown else HouseStyle.Windows.SINGLE
	match kind:
		HouseStyle.Windows.SINGLE:
			count = maxi(int((width - 0.7) / (1.55 if shown else 2.7)), 1)
		HouseStyle.Windows.PAIRS:
			lights = 2
			count = maxi(int((width - 0.6) / 2.55), 1)
		HouseStyle.Windows.RIBBON:
			lights = clampi(int((width - 1.8) / 0.72), 2, 5)
			count = 1
	var wide: float = lights * style.light.x + (lights - 1) * 0.09
	var shift: float = 0.0
	if kind == HouseStyle.Windows.RIBBON:
		shift = (width * 0.5 - wide * 0.5 - 0.5) * (-0.6 if style.hoist else 0.6)
	for i: int in count:
		var x: float = (i + 0.5 - count * 0.5) * (width - 0.4) / count + shift
		if with_oriel and absf(x) < wide * 0.5 + 1.0:
			continue
		var group := WallHole.make(x, y + style.sill, wide, style.light.y)
		group.lights = lights
		groups.append(group)
	return groups


func _window(group: WallHole, z: float) -> void:
	var frame: Color = style.stone * 1.3 if style.build == HouseStyle.Build.STONE else style.beam
	frame.a = 1.0 if style.build == HouseStyle.Build.STONE else 0.0
	var lights: int = group.lights
	var part: float = group.w / lights
	var middle: float = group.y + group.h * 0.5
	for i: int in lights:
		var x: float = group.x + (i + 0.5 - lights * 0.5) * part
		brush.pane(Vector3(x, middle, z - REVEAL + 0.01), Vector2(part, group.h))
		if i > 0:
			brush.slab(Vector3(x - part * 0.5, middle, z - 0.07), Vector3(0.10, group.h, 0.14), frame)
		if shown:
			# Casement around the panes.
			brush.trim(Vector3(x, group.y + group.h * 0.66, z - 0.13), Vector3(part, 0.05, 0.06), style.beam * 1.3)
	brush.slab(Vector3(group.x, group.y - 0.065, z + 0.05), Vector3(group.w + 0.34, 0.10, 0.24), frame)
	brush.slab(Vector3(group.x, group.y + group.h + 0.09, z + 0.045), Vector3(group.w + 0.30, 0.15, 0.16), frame)
	for side: float in [-1.0, 1.0]:
		brush.slab(Vector3(group.x + side * (group.w * 0.5 + 0.06), middle, z + 0.048), Vector3(0.13, group.h, 0.13), frame)
	if not shown:
		return
	if style.build != HouseStyle.Build.STONE or lights == 1:
		_shutters(group, z)
	else:
		_without_shutters(group, z)
	if brush.chance(0.24):
		_herb_box(group, z)


func _without_shutters(_group: WallHole, _z: float) -> void:
	pass


## Mostly folded back, some half closed.
func _shutters(group: WallHole, z: float) -> void:
	var leaf: float = minf(group.w * 0.5, 0.42)
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(group.x + side * (group.w * 0.5 + 0.10), group.y + group.h * 0.5, z + 0.12)
		var open: float = brush.rng.randf_range(0.10, 0.40) if brush.chance(0.84) else brush.rng.randf_range(1.2, 2.1)
		var turn := Basis(Vector3.UP, -side * open)
		var color: Color = brush.shade(style.shutter, 0.10)
		brush.block(hinge + turn * Vector3(side * leaf * 0.5, 0, 0), Vector3(leaf, group.h + 0.04, 0.04), color, turn)
		brush.trim(hinge + turn * Vector3(side * leaf * 0.5, 0.0, 0.03), Vector3(leaf * 0.94, 0.10, 0.03), color * 0.75, turn)


func _herb_box(group: WallHole, z: float) -> void:
	var foot := Vector3(group.x, group.y + 0.04, z + 0.27)
	brush.thing(foot, Vector3(group.w + 0.1, 0.17, 0.22), brush.shade(style.boards))
	var flowers: Color = BLOSSOMS[brush.rng.randi() % BLOSSOMS.size()]
	for i: int in int(group.w / 0.13) + 2:
		var p: Vector3 = foot + Vector3(brush.rng.randf_range(-0.5, 0.5) * group.w, 0.13, brush.rng.randf_range(-0.05, 0.10))
		brush.leaves(p, Vector3(brush.rng.randf_range(-0.4, 0.4), 0.6, 1.0), brush.rng.randf_range(0.26, 0.40), HERB)
		if i % 2 == 0:
			brush.blossom(p + Vector3(0.03, brush.rng.randf_range(0.02, 0.16), 0.08), 0.045, flowers)


func _timber_frame(y: float, z: float, groups: Array[WallHole]) -> void:
	var high: float = style.floor_high
	var beam: Color = style.beam
	var half: float = width * 0.5
	brush.block(Vector3(0, y + 0.155, z + 0.04), Vector3(width + 0.10, 0.27, 0.22), brush.shade(beam))
	brush.block(Vector3(0, y + high - 0.09, z + 0.02), Vector3(width + 0.04, 0.20, 0.17), brush.shade(beam))
	for side: float in [-1.0, 1.0]:
		brush.slab(Vector3(side * (half - 0.12), y + high * 0.5, z + 0.03), Vector3(0.27, high - 0.3, 0.19), brush.shade(beam))
	var from: float = -half + 0.25
	var low: float = y + 0.26
	var head: float = y + high - 0.19
	for group: WallHole in groups:
		var left: float = group.x - group.w * 0.5 - 0.10
		var right: float = group.x + group.w * 0.5 + 0.10
		_field(from, left, low, head, z, from < -half + 0.3, false)
		for x: float in [left, right]:
			brush.slab(Vector3(x, (low + head) * 0.5, z + 0.01), Vector3(0.17, head - low, 0.14), brush.shade(beam))
		_panel(left + 0.09, right - 0.09, low, group.y - 0.08, z)
		from = right
	_field(from, half - 0.25, low, head, z, groups.is_empty(), true)


## Low field under a window.
func _panel(a: float, b: float, low: float, head: float, z: float) -> void:
	if not shown or head - low < 0.4:
		return
	var parts: int = maxi(roundi((b - a) / 0.75), 1)
	for i: int in parts:
		var x0: float = lerpf(a, b, float(i) / parts)
		var x1: float = lerpf(a, b, float(i + 1) / parts)
		if i > 0:
			brush.slab(Vector3(x0, (low + head) * 0.5, z + 0.01), Vector3(0.13, head - low, 0.12), style.beam)
		match style.braces:
			HouseStyle.Braces.CROSS:
				brush.strut(Vector2(x0, low), Vector2(x1, head), z + 0.005, 0.11, 0.09, style.beam)
				brush.strut(Vector2(x0, head), Vector2(x1, low), z + 0.025, 0.11, 0.09, style.beam)
			HouseStyle.Braces.BENT:
				brush.bent(Vector2(x0, head), Vector2((x0 + x1) * 0.5, low), -0.10, z + 0.05, 0.12, style.beam)
				brush.bent(Vector2(x1, head), Vector2((x0 + x1) * 0.5, low), 0.10, z + 0.05, 0.12, style.beam)
			HouseStyle.Braces.FAN:
				brush.strut(Vector2(x0, low), Vector2((x0 + x1) * 0.5, head), z + 0.005, 0.11, 0.09, style.beam)
				brush.strut(Vector2(x1, low), Vector2((x0 + x1) * 0.5, head), z + 0.022, 0.11, 0.09, style.beam)


## Tall field between two posts.
func _field(a: float, b: float, low: float, head: float, z: float, first: bool, last: bool) -> void:
	var wide: float = b - a
	if wide < 0.34:
		return
	if wide > 1.55:
		var middle: float = (a + b) * 0.5
		brush.slab(Vector3(middle, (low + head) * 0.5, z + 0.01), Vector3(0.18, head - low, 0.14), brush.shade(style.beam))
		if shown and style.braces != HouseStyle.Braces.PLAIN:
			# A post with four arms.
			var reach: float = minf(wide * 0.5 - 0.12, 0.75)
			for side: float in [-1.0, 1.0]:
				brush.bent(Vector2(middle + side * reach, low), Vector2(middle, low + 1.0), -side * 0.09, z + 0.05, 0.14, style.beam)
				brush.bent(Vector2(middle + side * reach, head), Vector2(middle, head - 0.75), side * 0.07, z + 0.05, 0.13, style.beam)
			return
		_field(a, middle - 0.09, low, head, z, first, false)
		_field(middle + 0.09, b, low, head, z, false, last)
		return
	var up: float = lerpf(low, head, 0.62)
	# Struts at the corners lean outwards and hold the frame.
	var foot: float = b if first else a
	var tip: float = a if first else b
	if style.braces == HouseStyle.Braces.BENT:
		brush.bent(Vector2(foot, low), Vector2(tip, up), 0.13 * signf(tip - foot), z + 0.05, 0.16, style.beam)
	else:
		brush.strut(Vector2(foot, low), Vector2(tip, up), z + 0.01, 0.16, 0.11, brush.shade(style.beam))
	if style.braces == HouseStyle.Braces.CROSS and shown and wide > 0.6 and not (first or last):
		brush.strut(Vector2(tip, low), Vector2(foot, up), z + 0.030, 0.15, 0.11, brush.shade(style.beam))
	if shown and wide > 0.5:
		brush.slab(Vector3((a + b) * 0.5, up + 0.06, z - 0.008), Vector3(wide, 0.13, 0.11), brush.shade(style.beam))


func _board_frame(y: float, z: float) -> void:
	var beam: Color = style.beam
	brush.block(Vector3(0, y + 0.155, z + 0.04), Vector3(width + 0.10, 0.27, 0.24), brush.shade(beam))
	brush.block(Vector3(0, y + style.floor_high - 0.08, z + 0.02), Vector3(width + 0.04, 0.18, 0.14), brush.shade(beam))
	for side: float in [-1.0, 1.0]:
		brush.slab(Vector3(side * (width * 0.5 - 0.11), y + style.floor_high * 0.5, z + 0.03), Vector3(0.25, style.floor_high, 0.18), brush.shade(beam))


func _corner_stones(y: float, z: float) -> void:
	brush.block(Vector3(0, y + 0.02, z + 0.03), Vector3(width + 0.04, 0.16, 0.16), style.stone * Color(1.25, 1.25, 1.25, 1.0))
	if not shown:
		return
	TownGroundFloor.quoins(brush, width, y + 0.12, y + style.floor_high - 0.06, z, style.stone * Color(1.15, 1.15, 1.15, 1.0))


## Underside, beam ends and brackets of a floor that leans out.
func _jetty(y: float, z: float, below: float) -> void:
	var half: float = width * 0.5
	brush.gloom(0.45, 0.60, y - 0.6, y)
	brush.face(brush.base, Vector3(-half, y, below), Vector3(half, y, below), Vector3(half, y, z), Vector3(-half, y, z), Vector3.DOWN, style.beam)
	var ends: int = maxi(int(width / 0.95), 2)
	for i: int in ends + 1:
		var x: float = lerpf(-half + 0.12, half - 0.12, float(i) / ends)
		brush.slab(Vector3(x, y - 0.10, (below + z) * 0.5 + 0.05), Vector3(0.20, 0.21, z - below + 0.12), brush.shade(style.beam))
		if shown and (i == 0 or i == ends or i % 2 == 0):
			brush.bracket(Vector3(x, y - 0.20, below), z - below + 0.02, 0.62, 0.15, style.beam)
	brush.gloom(0.0, 0.0, 0.0, 1.0)


## Bay window on carved stones, with its own small roof.
func _oriel(y: float, z: float) -> void:
	const HALF: float = 0.85
	const DEEP: float = 0.72
	var stone: Color = style.stone * Color(1.25, 1.25, 1.25, 1.0)
	var skin: Color = stone if style.build == HouseStyle.Build.STONE else style.boards
	var low: float = y + 0.35
	var high: float = y + style.floor_high - 0.12
	brush.gloom(0.1, 0.3, low, high)
	# Three steps that grow out of the wall.
	for i: int in 3:
		var t: float = (i + 1) / 3.0
		brush.slab(Vector3(0, low - 0.62 + i * 0.22, z + DEEP * t * 0.5), Vector3(HALF * 2.0 * lerpf(0.45, 1.0, t), 0.23, DEEP * t), stone)
	brush.slab(Vector3(0, low + 0.36, z + DEEP * 0.5), Vector3(HALF * 2.0, 0.80, DEEP), skin)
	brush.slab(Vector3(0, high - 0.08, z + DEEP * 0.5), Vector3(HALF * 2.0 + 0.06, 0.18, DEEP + 0.03), skin)
	brush.slab(Vector3(0, low + 0.80, z + DEEP * 0.5), Vector3(HALF * 2.0 + 0.14, 0.09, DEEP + 0.07), skin * 0.8 if skin.a < 0.5 else stone)
	var sill: float = low + 0.84
	var tall: float = high - 0.17 - sill
	for x: float in [-HALF + 0.06, -0.28, 0.28, HALF - 0.06]:
		brush.slab(Vector3(x, sill + tall * 0.5, z + DEEP - 0.06), Vector3(0.12, tall, 0.12), skin)
	for x: float in [-0.54, 0.0, 0.54]:
		brush.pane(Vector3(x, sill + tall * 0.5, z + DEEP - 0.09), Vector2(0.46, tall))
	for side: float in [-1.0, 1.0]:
		var flank: HouseBrush = brush.seen_from(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (HALF - 0.05), 0, z)))
		flank.pane(Vector3(-side * DEEP * 0.5, sill + tall * 0.5, 0.0), Vector2(DEEP, tall))
	# Three-sided roof.
	var eave: float = high + 0.01
	var tip: float = eave + 0.75
	var tile: Color = style.tile
	brush.face(brush.base, Vector3(-HALF - 0.15, eave, z + DEEP + 0.15), Vector3(HALF + 0.15, eave, z + DEEP + 0.15), Vector3(HALF * 0.45, tip, z), Vector3(-HALF * 0.45, tip, z), Vector3(0, 1, 1), tile)
	for side: float in [-1.0, 1.0]:
		brush.face(brush.base, Vector3(side * (HALF + 0.15), eave, z + DEEP + 0.15), Vector3(side * (HALF + 0.15), eave, z), Vector3(side * HALF * 0.45, tip, z), Vector3(side * HALF * 0.45, tip, z), Vector3(side, 1, 0), tile)
	brush.face(brush.base, Vector3(-HALF - 0.15, eave, z), Vector3(HALF + 0.15, eave, z), Vector3(HALF + 0.15, eave, z + DEEP + 0.15), Vector3(-HALF - 0.15, eave, z + DEEP + 0.15), Vector3.DOWN, style.beam)
	brush.gloom(0.0, 0.0, 0.0, 1.0)


## Wooden gallery in front of the top floor, under the eaves.
func draw_gallery(y: float, z: float, up_to: float) -> void:
	const DEEP: float = 0.85
	var half: float = width * 0.5 - 0.05
	var outer: float = z + DEEP
	brush.solid(Vector3(0, y + 0.02, z + DEEP * 0.5), Vector3(half * 2.0, 0.12, DEEP))
	brush.solid(Vector3(0, y + 0.54, outer), Vector3(half * 2.0, 1.06, 0.14))
	brush.gloom(0.25, 0.75, y + 0.8, up_to)
	brush.block(Vector3(0, y + 0.02, z + DEEP * 0.5), Vector3(half * 2.0, 0.12, DEEP), brush.shade(style.boards * 0.8))
	brush.slab(Vector3(0, y + 1.02, outer), Vector3(half * 2.0 + 0.1, 0.10, 0.16), brush.shade(style.beam))
	brush.slab(Vector3(0, y + 0.10, outer + 0.02), Vector3(half * 2.0 + 0.1, 0.18, 0.12), brush.shade(style.beam))
	var boards: int = int(half * 2.0 / 0.24)
	for i: int in boards:
		var x: float = ((i + 0.5) / boards - 0.5) * half * 2.0
		var color: Color = brush.shade(style.boards, 0.18)
		brush.block(Vector3(x, y + 0.58, outer), Vector3(0.20, 0.80, 0.035), color)
	var posts: int = maxi(roundi(width / 2.3), 2)
	for i: int in posts + 1:
		var x: float = (float(i) / posts - 0.5) * half * 2.0
		brush.block(Vector3(x, (y + up_to) * 0.5, outer), Vector3(0.15, up_to - y, 0.15), brush.shade(style.beam))
		brush.bracket(Vector3(x, y - 0.03, z - 0.02), DEEP, 0.75, 0.14, style.beam)
		for side: float in [-1.0, 1.0]:
			if absf(x + side * 0.4) < half:
				brush.block(Vector3(x + side * 0.26, up_to - 0.32, outer), Vector3(0.62, 0.10, 0.10), style.beam, Basis(Vector3.BACK, side * 0.85))
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	if brush.chance(0.6):
		StreetProps.washing(brush.near, brush.at * Vector3(-half + 0.2, y + 1.75, outer + 0.02), brush.at * Vector3(half - 0.2, y + 1.72, outer + 0.02), brush.rng)
