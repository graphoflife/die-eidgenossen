class_name KitHouseExtras
extends RefCounted
## What tells the trade of a house from afar: the sign of the inn and of the
## smithy, the wheel of the mill.

const GOLD := Color(0.560, 0.330, 0.060, 0.0)
const RED := Color(0.400, 0.045, 0.025, 0.0)
const WHEEL_WIDE: float = 0.95

var brush: HouseBrush
var look: KitLook


func _init(on: HouseBrush, with: KitLook) -> void:
	brush = on
	look = with


## Hangs over the front, beside the door. z = the wall there.
func sign_at(x: float, y: float, z: float) -> void:
	var place: Transform3D = brush.at * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	if look.kind.sign == "smithy":
		ShopGoods.hang_sign(brush.near, place, ShopGoods.Trade.SMITH)
		return
	# The inn: a round board in a wreath, large enough to find in the rain.
	var sketch: MeshSketch = brush.near
	sketch.stick(place * Vector3.ZERO, place * Vector3(0, 0, 1.55), 0.035, 0.025, 5, ShopGoods.IRON)
	sketch.stick(place * Vector3(0, -0.75, 0), place * Vector3(0, -0.02, 1.0), 0.022, 0.018, 4, ShopGoods.IRON)
	for hang: float in [0.72, 1.32]:
		sketch.stick(place * Vector3(0, 0, hang), place * Vector3(0, -0.28, hang), 0.012, 0.012, 3, ShopGoods.IRON)
	var middle := Vector3(0, -0.72, 1.02)
	sketch.stick(place * (middle - Vector3(0.035, 0, 0)), place * (middle + Vector3(0.035, 0, 0)), 0.46, 0.46, 18, RED, true)
	sketch.stick(place * (middle - Vector3(0.05, 0, 0)), place * (middle + Vector3(0.05, 0, 0)), 0.30, 0.30, 16, GOLD, true)
	# A jug on it, dark on gold.
	for face: float in [-0.06, 0.06]:
		sketch.box(place * (middle + Vector3(face, -0.03, 0)), Vector3(0.02, 0.28, 0.17), look.beam, place.basis)
		sketch.box(place * (middle + Vector3(face, 0.02, 0.13)), Vector3(0.02, 0.14, 0.05), look.beam, place.basis)


## The wheel of the mill turns around x of its own node.
static func wheel_mesh(radius: float, wood: Color, rng: RandomNumberGenerator) -> MeshSketch:
	var sketch := MeshSketch.new()
	const SPOKES: int = 8
	const PADDLES: int = 24
	sketch.stick(Vector3(-WHEEL_WIDE * 0.5 - 0.5, 0, 0), Vector3(WHEEL_WIDE * 0.5 + 0.22, 0, 0), 0.17, 0.17, 10, wood * 0.8, true)
	for side: float in [-1.0, 1.0]:
		var x: float = side * WHEEL_WIDE * 0.5
		for i: int in SPOKES:
			var turn := Basis(Vector3.RIGHT, TAU * i / SPOKES)
			sketch.box(turn * Vector3(x, radius * 0.5, 0), Vector3(0.09, radius, 0.13), BuildingParts.shade(wood, rng, 0.12), turn)
		for i: int in PADDLES:
			var turn := Basis(Vector3.RIGHT, TAU * (i + 0.5) / PADDLES)
			sketch.box(turn * Vector3(x, radius - 0.12, 0), Vector3(0.08, 0.30, TAU * radius / PADDLES + 0.03), BuildingParts.shade(wood * 1.1, rng, 0.14), turn)
	for i: int in PADDLES:
		var turn := Basis(Vector3.RIGHT, TAU * i / PADDLES) * Basis(Vector3.RIGHT, 0.35)
		sketch.box(Basis(Vector3.RIGHT, TAU * i / PADDLES) * Vector3(0, radius - 0.10, 0), Vector3(WHEEL_WIDE, 0.34, 0.045), BuildingParts.shade(wood, rng, 0.18), turn)
	return sketch


## Wooden channel on posts that brings the water over the wheel. Seen from the
## side of the wheel: z out of the wall.
func channel(top: float, z: float, from: float, to: float, land: Callable) -> void:
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	var middle: float = (from + to) * 0.5
	var long: float = absf(to - from)
	brush.block(Vector3(middle, top, z), Vector3(long, 0.07, 0.72), brush.shade(look.boards * 0.8))
	for side: float in [-1.0, 1.0]:
		brush.block(Vector3(middle, top + 0.20, z + side * 0.36), Vector3(long, 0.42, 0.07), brush.shade(look.boards, 0.12))
	brush.block(Vector3(middle, top + 0.24, z), Vector3(long - 0.04, 0.02, 0.62), Color(0.10, 0.21, 0.23, 0.7))
	for x: float in [from, lerpf(from, to, 0.5)]:
		for side: float in [-1.0, 1.0]:
			var low: float = land.call(x, z + side * 0.42) - 0.4
			brush.block(Vector3(x, (top + low) * 0.5, z + side * 0.44), Vector3(0.14, top - low, 0.14), brush.shade(look.beam * 1.2))
