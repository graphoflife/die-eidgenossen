class_name KitShutters
extends RefCounted
## What closes a house whose people are gone. Uses no random numbers, so that the house
## itself stays the same in every state.

const THICK: float = 0.045


## Two closed leaves before a window or a group of windows.
static func close(brush: HouseBrush, look: KitLook, hole: WallHole, z: float) -> void:
	var tone: Color = look.shutter * Color(0.86, 0.86, 0.86, 1.0)
	var leaf: float = hole.w * 0.5 + 0.05
	for way: float in [-1.0, 1.0]:
		var middle := Vector3(hole.x + way * leaf * 0.5, hole.y + hole.h * 0.5, z + 0.13)
		_piece(brush, middle, Vector3(leaf - 0.012, hole.h + 0.10, THICK), tone * (1.0 if way > 0.0 else 0.93))
		for share: float in [-0.32, 0.32]:
			_piece(brush, middle + Vector3(0, hole.h * share, 0.035), Vector3(leaf * 0.92, 0.08, 0.03), tone * 0.72)


## Boards before an open shop.
static func board_up(brush: HouseBrush, look: KitLook, hole: WallHole, z: float) -> void:
	var count: int = maxi(roundi(hole.w / 0.24), 2)
	var wood: Color = look.boards * Color(0.9, 0.9, 0.9, 1.0)
	wood.a = 0.0
	for i: int in count:
		var tone: Color = wood * (0.88 + 0.09 * ((i * 7) % 4))
		tone.a = 0.0
		_piece(brush, Vector3(hole.x + ((i + 0.5) / count - 0.5) * hole.w, hole.y + hole.h * 0.5, z - 0.03), Vector3(hole.w / count - 0.008, hole.h, 0.05), tone)
	for side: float in [-1.0, 1.0]:
		_piece(brush, Vector3(hole.x + side * (hole.w * 0.5 + 0.03), hole.y + hole.h * 0.5, z + 0.03), Vector3(0.15, hole.h + 0.1, 0.18), look.beam)
	for up: float in [-0.07, hole.h + 0.07]:
		_piece(brush, Vector3(hole.x, hole.y + up, z + 0.04), Vector3(hole.w + 0.36, 0.16, 0.20), look.beam)
	_piece(brush, Vector3(hole.x, hole.y + hole.h * 0.45, z + 0.03), Vector3(hole.w, 0.12, 0.06), look.beam * 0.9)


## Two planks nailed across a door nobody shall open.
static func nail_up(brush: HouseBrush, hole: WallHole, z: float) -> void:
	for i: int in 2:
		var turn := Basis(Vector3.BACK, [0.20, -0.13][i])
		brush.base.box(brush.at * Vector3(hole.x + [0.03, -0.05][i], hole.y + hole.h * [0.36, 0.66][i], z + 0.09 + i * 0.01), Vector3(hole.w + 0.62, 0.17, 0.035), BuildingParts.CUT_WOOD * [0.62, 0.52][i], brush.at.basis * turn)


static func _piece(brush: HouseBrush, middle: Vector3, size: Vector3, tone: Color) -> void:
	tone.a = 0.0
	brush.base.box(brush.at * middle, size, tone, brush.at.basis, MeshSketch.NO_BACK)
	if brush.far != null and size.x * size.y > HouseBrush.FAR_PIECE:
		brush.far.box(brush.at * middle, size, tone, brush.at.basis, MeshSketch.FRONT_ONLY)
