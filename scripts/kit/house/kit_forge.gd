class_name KitForge
extends RefCounted
## Behind the open gate of a smithy: a sooty room one can step into, with hearth and
## tools. In coordinates of the front wall; its volumes belong to the house.

const DEEP: float = 2.7
const SPARE: float = 0.75             ## wider than the gate on each side
const SOOT := Color(0.115, 0.095, 0.078, 1.0)

## The room: from left to right, from back to wall, and its height.
var left: float
var right: float
var back: float
var front: float
var high: float
var gate: WallHole
var fire: Vector3
## Anvil, and where the smith stands behind it, looking out of the gate.
var anvil: Vector3
var smith: Vector3


func _init(hole: WallHole, z: float, look: KitLook) -> void:
	gate = hole
	left = maxf(hole.left() - SPARE, -look.width * 0.5 + 0.35)
	right = minf(hole.right() + SPARE, look.width * 0.5 - 0.35)
	front = z - 0.30
	back = z - 0.30 - DEEP
	high = hole.top() + 0.06
	fire = Vector3(right - 0.72, 0.80, back + 0.62)
	anvil = Vector3(maxf(gate.x - 0.80, left + 0.55), 0, front - 0.85)
	smith = anvil + Vector3(0, 0, -0.70)


func draw(brush: HouseBrush, look: KitLook) -> void:
	var base: MeshSketch = brush.base
	var wood: Color = look.boards * Color(0.45, 0.42, 0.40, 1.0)
	wood.a = 0.0
	brush.face(base, Vector3(left, 0.03, back), Vector3(right, 0.03, back), Vector3(right, 0.03, front + 0.3), Vector3(left, 0.03, front + 0.3), Vector3.UP, SOOT * Color(1.2, 1.1, 1.0, 1.0))
	brush.face(base, Vector3(left, high, back), Vector3(right, high, back), Vector3(right, high, front), Vector3(left, high, front), Vector3.DOWN, wood)
	brush.face(base, Vector3(left, 0, back), Vector3(right, 0, back), Vector3(right, high, back), Vector3(left, high, back), Vector3.BACK, SOOT)
	brush.face(base, Vector3(left, 0, back), Vector3(left, 0, front), Vector3(left, high, front), Vector3(left, high, back), Vector3.RIGHT, SOOT)
	brush.face(base, Vector3(right, 0, back), Vector3(right, 0, front), Vector3(right, high, front), Vector3(right, high, back), Vector3.LEFT, SOOT)
	for part: Vector2 in [Vector2(left, gate.left()), Vector2(gate.right(), right)]:
		brush.face(base, Vector3(part.x, 0, front), Vector3(part.y, 0, front), Vector3(part.y, high, front), Vector3(part.x, high, front), Vector3.FORWARD, SOOT)
	for i: int in 3:
		brush.slab(Vector3((left + right) * 0.5, high - 0.07, back + 0.4 + i * 0.95), Vector3(right - left, 0.14, 0.14), look.beam * 0.7)
	# The leaves of the gate stand open against the walls inside.
	var leaf: Color = look.boards
	leaf.a = 0.0
	for way: float in [-1.0, 1.0]:
		var x: float = (left + 0.06) if way < 0.0 else (right - 0.06)
		for i: int in 4:
			brush.block(Vector3(x, gate.h * 0.5 + 0.04, front - 0.16 - i * 0.27), Vector3(0.05, gate.h - 0.1, 0.26), brush.shade(leaf, 0.14))
	_hearth(brush)
	_tools(brush)
	_anvil(brush)


func _hearth(brush: HouseBrush) -> void:
	var foot: Vector3 = Vector3(fire.x, 0, fire.z)
	StoneWork.hearth(brush.near, brush.at * foot, Vector3(1.30, 0.78, 1.10), brush.rng)
	brush.solid(foot + Vector3.UP * 0.42, Vector3(1.35, 0.84, 1.15))
	# A hood that takes the smoke, and the bellows.
	var clay := Color(0.20, 0.15, 0.115, 1.0)
	for i: int in 4:
		var share: float = i / 4.0
		brush.near.box(brush.at * (foot + Vector3(0.08 * share, 1.72 + (high - 1.72) * (share + 0.125), -0.08 * share)), Vector3(lerpf(1.25, 0.55, share), (high - 1.72) * 0.26, lerpf(1.05, 0.5, share)), clay, brush.at.basis)
	var bag: Vector3 = foot + Vector3(-1.05, 0.72, -0.10)
	brush.thing(bag, Vector3(0.62, 0.05, 0.42), BuildingParts.OLD_LOG)
	brush.thing(bag + Vector3(0, 0.13, 0), Vector3(0.54, 0.20, 0.36), Color(0.13, 0.065, 0.035, 0.35), Basis(Vector3.BACK, 0.10))
	brush.thing(bag + Vector3(0, 0.27, 0), Vector3(0.62, 0.05, 0.42), BuildingParts.OLD_LOG, Basis(Vector3.BACK, 0.18))
	brush.stick(bag + Vector3(0.25, 0.08, 0), foot + Vector3(-0.40, 0.82, 0), 0.035, ShopGoods.IRON)
	for x: float in [-0.22, 0.22]:
		brush.thing(bag + Vector3(x, -0.38, 0), Vector3(0.07, 0.72, 0.34), BuildingParts.OLD_LOG)
	brush.solid(bag + Vector3(0, -0.2, 0), Vector3(0.62, 1.05, 0.42))


func _anvil(brush: HouseBrush) -> void:
	brush.near.cut_log(brush.at * (anvil + Vector3.DOWN * 0.05), brush.at * (anvil + Vector3.UP * 0.52), 0.27, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	brush.thing(anvil + Vector3.UP * 0.62, Vector3(0.24, 0.20, 0.20), ShopGoods.IRON)
	brush.thing(anvil + Vector3.UP * 0.76, Vector3(0.52, 0.10, 0.22), ShopGoods.IRON * 1.5)
	brush.near.stick(brush.at * (anvil + Vector3(0.25, 0.77, 0)), brush.at * (anvil + Vector3(0.52, 0.78, 0)), 0.06, 0.015, 7, ShopGoods.IRON * 1.5)
	# The work: a bar of iron.
	brush.thing(anvil + Vector3(-0.12, 0.825, 0), Vector3(0.52, 0.025, 0.03), ShopGoods.IRON)
	brush.solid(anvil + Vector3.UP * 0.4, Vector3(0.55, 0.85, 0.50))


## Hammers and tongs on the back wall, a tub of water, iron leaning in the corner.
func _tools(brush: HouseBrush) -> void:
	var bar_from: float = left + 0.25
	var bar_to: float = fire.x - 1.45
	if bar_to - bar_from > 0.4:
		brush.thing(Vector3((bar_from + bar_to) * 0.5, 1.72, back + 0.04), Vector3(bar_to - bar_from, 0.08, 0.06), BuildingParts.OLD_LOG)
		var count: int = int((bar_to - bar_from) / 0.17)
		for i: int in count:
			var top := Vector3(lerpf(bar_from, bar_to, (i + 0.5) / count), 1.70, back + 0.09)
			var long: float = 0.34 + 0.09 * (i % 3)
			if i % 2 == 0:
				brush.stick(top, top + Vector3.DOWN * long, 0.014, BuildingParts.CUT_WOOD * 0.6)
				brush.thing(top + Vector3.DOWN * long, Vector3(0.12, 0.05, 0.05), ShopGoods.IRON)
			else:
				for side: float in [-0.02, 0.02]:
					brush.stick(top + Vector3(side * 0.4, 0, 0), top + Vector3(side * 1.4, -long, 0), 0.007, ShopGoods.IRON, 4)
	var tub := Vector3(left + 0.48, 0, back + 0.52)
	brush.near.stick(brush.at * tub, brush.at * (tub + Vector3.UP * 0.55), 0.30, 0.34, 10, brush.shade(BuildingParts.PLANK * 0.8))
	brush.near.disc(brush.at * (tub + Vector3.UP * 0.47), Vector3.UP, 0.32, 10, Color(0.02, 0.03, 0.03, 0.0))
	brush.solid(tub + Vector3.UP * 0.28, Vector3(0.60, 0.56, 0.60))
	for i: int in 4:
		brush.stick(Vector3(left + 0.35 + i * 0.07, 0.03, front - 1.45 - i * 0.05), Vector3(left + 0.10 + i * 0.03, 1.35 + 0.1 * (i % 2), front - 1.50), 0.012, ShopGoods.IRON * 1.2, 4)


## The house around the hollow, up to a height.
func boxes(look: KitLook, up_to: float) -> Array[Array]:
	var w: float = look.width * 0.5
	var d: float = look.depth * 0.5
	var found: Array[Array] = [
		KitRoom._box(-w, left, 0.0, up_to, -d, d), KitRoom._box(right, w, 0.0, up_to, -d, d),
		KitRoom._box(left, right, 0.0, up_to, -d, back), KitRoom._box(left, right, high, up_to, back, d),
		KitRoom._box(left, gate.left(), 0.0, high, front, d), KitRoom._box(gate.right(), right, 0.0, high, front, d)]
	return found


func add_to(house: Node3D) -> void:
	var burning := HearthFire.new()
	burning.position = fire + Vector3.UP * 0.02
	burning.flame_size = Vector2(0.55, 0.60)
	burning.light_energy = 3.4
	burning.light_range = 8.0
	house.add_child(burning)
	var size := Vector3(right - left, high, front - back)
	var heart := Vector3((left + right) * 0.5, high * 0.5, (front + back) * 0.5)
	var zone := RoomZone.new()
	zone.size = size + Vector3(0.1, 0.1, 0.1)
	zone.position = heart
	house.add_child(zone)
	var light := RoomLight.new()
	light.room = zone.size
	light.share = 0.30
	light.position = heart
	house.add_child(light)
