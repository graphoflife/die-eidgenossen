class_name KitHomeThings
extends Node3D
## Table, benches, stove, bed, chest and shelf in the room of a kit house.
## Origin: middle of the floor, +z is the door side. Small things block nobody.

const CLAY := Color(0.095, 0.040, 0.022, 0.35)
const LINEN := Color(0.66, 0.60, 0.48, 0.35)
const RED_WOOL := Color(0.32, 0.09, 0.06, 0.35)
const SHELF_X: float = -0.88
const BED := Vector3(1.15, 0.46, 2.0)

var room := Vector3(7.0, 2.3, 7.0)
var door_at: float = 0.0
## -1 or 1: the side of the room where the table stands.
var table_side: float = 1.0
## home = somebody lives here; inn = only the bed of the guests, behind boards.
## laid = the table is set for five, all is cared for, the stove is cold;
## cleared = the same, but bed, chest, shoes and curtains are gone; one = set for one.
var kind: String = "home"
var cloth := Color(0.10, 0.20, 0.22, 0.35)
## Front windows, for curtains.
var windows: Array[WallHole] = []

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 31
	cloth.a = 0.35
	add_child(_body)
	var at: Dictionary = spots(kind, room, table_side)
	if kind == "inn":
		_bed(at.bed, true)
	else:
		_table(Transform3D(table_turn(kind), at.table * Vector3(1, 0, 1)))
		_stove(at.stove * Vector3(1, 0, 1))
		_shelf(Vector3(SHELF_X, 0, -room.z * 0.5 + 0.16))
	if at.has("chest") and kind != "inn":
		_bed(at.bed, false)
		_chest(at.chest * Vector3(1, 0, 1))
	if at.has("shoes"):
		_shoes(at.shoes)
		for hole: WallHole in windows:
			_curtains(hole)
	if kind == "home":
		_rug(Vector3(signf(door_at) * 0.9, 0, 0.3))
	BuildingParts.add_mesh(self, _sketch)


## In a waiting house the table stands lengthwise behind the window, so that it is seen
## from outside.
static func table_turn(what: String) -> Basis:
	return Basis(Vector3.UP, PI * 0.5) if what in KitRoom.WAITING else Basis.IDENTITY


## Where things stand, from the middle of the floor. One side gets the table, the back
## corners get stove and bed; chest and shelf stand between.
static func spots(what: String, inside: Vector3, side: float) -> Dictionary:
	var found: Dictionary = {"bed": Vector3(side * (inside.x * 0.5 - BED.x * 0.5 - 0.05), 0, -inside.z * 0.5 + BED.z * 0.5 + 0.05)}
	if what == "inn":
		return found
	var table := Vector3(side * (inside.x * 0.5 - KitTable.LONG * 0.5 - 0.35), KitTable.HIGH, inside.z * 0.5 - 1.85)
	if what in KitRoom.WAITING:
		table = Vector3(side * (inside.x * 0.5 - KitTable.WIDE * 0.5 - 0.12), KitTable.HIGH, inside.z * 0.5 - KitTable.LONG * 0.5 - 0.30)
	found.table = table
	found.bread = table + table_turn(what) * KitTable.BREAD
	found.stove = Vector3(-side * (inside.x * 0.5 - 0.75), 0.8, -inside.z * 0.5 + 0.8)
	if what == "cleared":
		found.erase("bed")
		return found
	found.chest = Vector3(SHELF_X, 0.5, -inside.z * 0.5 + 0.34)
	if what != "home":
		found.shoes = found.stove + Vector3(side * 0.95, -0.8, 0.55)
	return found


func _wood(tone: Color = BuildingParts.PLANK) -> Color:
	return BuildingParts.shade(tone, _rng)


func _table(at: Transform3D) -> void:
	var table := KitTable.new()
	table.transform = at
	table.places = 5 if kind in ["laid", "cleared"] else 1
	table.linen = kind in KitRoom.WAITING
	table.with_candle = kind == "home"
	add_child(table)


## Masonry stove, whitewashed, with a warm ledge to sit on.
func _stove(at: Vector3) -> void:
	var lime := Color(0.62, 0.56, 0.45, 1.0)
	_sketch.box(at + Vector3(0, 0.62, 0), Vector3(1.3, 1.24, 1.35), lime)
	_sketch.box(at + Vector3(0, 1.28, 0), Vector3(1.42, 0.10, 1.47), lime * Color(0.86, 0.84, 0.80, 1.0))
	_sketch.box(at + Vector3(0, (room.y + 1.33) * 0.5, -0.3), Vector3(0.7, room.y - 1.33, 0.6), lime)
	_sketch.box(at + Vector3(0, 0.21, 0.86), Vector3(1.3, 0.42, 0.38), lime * Color(0.9, 0.88, 0.84, 1.0))
	_sketch.box(at + Vector3(0, 0.44, 0.86), Vector3(1.36, 0.05, 0.44), _wood())
	# The mouth of the oven, shut by an iron door.
	_sketch.box(at + Vector3(0, 0.80, 0.685), Vector3(0.46, 0.40, 0.03), BuildingParts.DARK * 0.8)
	_sketch.box(at + Vector3(0.13, 0.80, 0.71), Vector3(0.09, 0.03, 0.03), BuildingParts.DARK * 2.0)
	BuildingParts.add_box(_body, at + Vector3(0, room.y * 0.5, -0.05), Vector3(1.4, room.y, 1.45))
	BuildingParts.add_box(_body, at + Vector3(0, 0.23, 0.86), Vector3(1.36, 0.46, 0.44))
	add_child(RestSeat.new(at + Vector3(0, 0, 0.86), Vector3.BACK, 1.1, 0.465))


func _bed(at: Vector3, screened: bool) -> void:
	for side: float in [-1.0, 1.0]:
		_sketch.box(at + Vector3(side * BED.x * 0.5, 0.30, 0), Vector3(0.06, 0.34, BED.z), _wood())
	for end: float in [-1.0, 1.0]:
		var high: float = 1.0 if end < 0.0 else 0.62
		_sketch.box(at + Vector3(0, high * 0.5, end * BED.z * 0.5), Vector3(BED.x + 0.08, high, 0.07), _wood())
	_sketch.box(at + Vector3(0, 0.38, 0), Vector3(BED.x - 0.07, 0.16, BED.z - 0.08), LINEN)
	_sketch.box(at + Vector3(0, 0.45, 0.28), Vector3(BED.x - 0.05, 0.14, BED.z * 0.66), RED_WOOL if screened else cloth)
	_sketch.box(at + Vector3(0, 0.51, -BED.z * 0.5 + 0.28), Vector3(BED.x * 0.7, 0.13, 0.36), LINEN * Color(1.15, 1.15, 1.15, 1.0), Basis(Vector3.RIGHT, 0.12))
	BuildingParts.add_box(_body, at + Vector3(0, 0.27, 0), Vector3(BED.x, 0.54, BED.z))
	if screened:
		# Boards keep the light of the hearth from the guest.
		var z: float = at.z + BED.z * 0.5 + 0.18
		for i: int in 5:
			_sketch.box(Vector3(at.x + (i - 2) * 0.25, 0.57, z), Vector3(0.235, 1.14, 0.04), _wood())
		BuildingParts.add_box(_body, Vector3(at.x, 0.57, z), Vector3(1.25, 1.14, 0.08))


func _chest(at: Vector3) -> void:
	_sketch.box(at + Vector3(0, 0.25, 0), Vector3(1.0, 0.42, 0.52), _wood())
	_sketch.box(at + Vector3(0, 0.49, 0), Vector3(1.06, 0.07, 0.58), _wood())
	for x: float in [-0.3, 0.3]:
		_sketch.box(at + Vector3(x, 0.28, 0), Vector3(0.05, 0.50, 0.55), BuildingParts.DARK)
	BuildingParts.add_box(_body, at + Vector3(0, 0.26, 0), Vector3(1.04, 0.52, 0.56))


## A small pair, side by side.
func _shoes(at: Vector3) -> void:
	for side: float in [-0.055, 0.055]:
		var foot: Vector3 = at + Vector3(side, 0, 0)
		_sketch.box(foot + Vector3(0, 0.012, 0), Vector3(0.062, 0.018, 0.165), ShopGoods.LEATHER * 0.6)
		_sketch.stick(foot + Vector3(0, 0.035, 0.075), foot + Vector3(0, 0.045, -0.02), 0.026, 0.034, 8, ShopGoods.LEATHER, true)
		_sketch.stick(foot + Vector3(0, 0.02, -0.045), foot + Vector3(0, 0.095, -0.05), 0.036, 0.033, 8, ShopGoods.LEATHER)
		_sketch.disc(foot + Vector3(0, 0.094, -0.05), Vector3.UP, 0.029, 8, BuildingParts.DARK * 0.5)


## Woven from old cloth, in stripes.
func _rug(at: Vector3) -> void:
	for i: int in 11:
		var tone: Color = [RED_WOOL * Color(0.55, 0.6, 0.6, 1.0), LINEN * Color(0.42, 0.40, 0.36, 1.0), cloth * Color(0.5, 0.5, 0.5, 1.0), LINEN * Color(0.40, 0.29, 0.16, 1.0)][_rng.randi() % 4]
		_sketch.box(at + Vector3((i - 5) * 0.16, 0.008, _rng.randf_range(-0.015, 0.015)), Vector3(0.16, 0.016, 1.15), BuildingParts.shade(tone, _rng, 0.1))


func _shelf(at: Vector3) -> void:
	for y: float in [1.25, 1.62]:
		_sketch.box(at + Vector3(0, y, 0), Vector3(1.3, 0.04, 0.28), _wood())
		for i: int in 5:
			var foot: Vector3 = at + Vector3(-0.54 + i * 0.27, y + 0.02, 0)
			var tone: Color = CLAY if _rng.randf() < 0.4 else BuildingParts.CUT_WOOD * 0.6
			_sketch.stick(foot, foot + Vector3.UP * _rng.randf_range(0.07, 0.2), 0.05, _rng.randf_range(0.06, 0.1), 8, BuildingParts.shade(tone, _rng))


## Two cloths beside a window that leave a gap in the middle.
func _curtains(hole: WallHole) -> void:
	var z: float = room.z * 0.5 - 0.05
	var top: float = hole.top() + 0.12
	_sketch.stick(Vector3(hole.left() - 0.2, top, z), Vector3(hole.right() + 0.2, top, z), 0.012, 0.012, 5, BuildingParts.DARK)
	var wide: float = hole.w * 0.10 + 0.14
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			var x: float = hole.x + side * (hole.w * 0.5 + 0.12 - wide * (i + 0.5) / 3.0)
			var fold: float = 1.0 if i % 2 == 0 else -1.0
			_sketch.box(Vector3(x, (top + hole.y) * 0.5 - 0.08, z + fold * 0.018), Vector3(wide / 3.0 + 0.01, top - hole.y + 0.16, 0.02), LINEN, Basis(Vector3.UP, 0.25 * fold))
