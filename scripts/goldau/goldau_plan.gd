class_name GoldauPlan
extends HamletPlan
## Goldau before the slide of 1806. Only data. The road, the bridge, the chapel
## and the fork follow Karl Zay's map of 1807; which house stood where in 1478
## nobody knows. See docs/GOLDAU.md. x = east, y of Vector2 = south.

enum Build { FARM, BIG_FARM, COTTAGE, BARN, STORE }

const SIZES: Dictionary = {Build.FARM: Vector2(7.4, 7.6), Build.BIG_FARM: Vector2(9.2, 8.8), Build.COTTAGE: Vector2(6.2, 6.4), Build.BARN: Vector2(6.6, 8.6), Build.STORE: Vector2(3.6, 3.8)}

const CHAPEL := {at = Vector2(31.0, 49.0), size = Vector2(5.4, 8.0), facing = -148.0}
## From bank to bank of the Aa.
const BRIDGE: PackedVector2Array = [Vector2(-114.0, -31.0), Vector2(-97.5, -26.5)]

const ROAD_FROM_ARTH: PackedVector2Array = [Vector2(-438, -510), Vector2(-392, -450), Vector2(-334, -382), Vector2(-278, -312), Vector2(-228, -238), Vector2(-182, -160), Vector2(-150, -92), Vector2(-130, -42), Vector2(-114, -31)]
const ROAD: PackedVector2Array = [Vector2(-97.5, -26.5), Vector2(-74, -20), Vector2(-46, -9), Vector2(-22, 10), Vector2(4, 28), Vector2(34, 35), Vector2(66, 54), Vector2(92, 80), Vector2(122, 93), Vector2(152, 100), Vector2(180, 122), Vector2(212, 150), Vector2(246, 160), Vector2(282, 176), Vector2(312, 206), Vector2(352, 228), Vector2(398, 238), Vector2(446, 264), Vector2(510, 290)]
const WAYS: Array[Array] = [
	# To Steinen and Schwyz along the foot of the Rossberg.
	[CART, [Vector2(180, 122), Vector2(206, 122), Vector2(250, 114), Vector2(312, 98), Vector2(388, 70), Vector2(458, 42), Vector2(510, 20)]],
	# Up to the alps of the Rigi.
	[FOOT, [Vector2(41, 38.5), Vector2(42, 54), Vector2(36, 80), Vector2(37, 106), Vector2(52, 138), Vector2(78, 190), Vector2(92, 260), Vector2(108, 330), Vector2(132, 400), Vector2(152, 460), Vector2(166, 510)]],
	# Through the meadows to the Rossberg.
	[FOOT, [Vector2(-88, -23.5), Vector2(-85, -44), Vector2(-66, -112), Vector2(-24, -190), Vector2(12, -290), Vector2(62, -400), Vector2(108, -510)]],
	# To the chapel door.
	[FOOT, [Vector2(16, 31.5), Vector2(27.6, 40.5)]],
]

## Along the road from the bridge: metres on the way, metres beside it
## (positive = south), what stands there, degrees it is turned from the road.
const ROW: Array[Array] = [
	[24, -13, Build.FARM, 6], [31, 15, Build.COTTAGE, -8], [52, -15, Build.BIG_FARM, -5], [56, 31, Build.BARN, 20], [66, 13, Build.FARM, 4],
	[84, -14, Build.COTTAGE, 10], [88, -38, Build.BARN, -14], [98, 14, Build.FARM, -10], [112, -16, Build.FARM, 3], [119, 34, Build.STORE, 8],
	[150, -13, Build.BIG_FARM, -4], [129, 15, Build.COTTAGE, 12], [174, -34, Build.STORE, 30], [184, -15, Build.FARM, 7], [196, 16, Build.FARM, -6], [206, 40, Build.BARN, 15],
	[216, -14, Build.COTTAGE, -9], [234, 14, Build.BIG_FARM, 5], [240, -36, Build.BARN, 24], [252, -17, Build.FARM, -3], [268, 15, Build.FARM, 9], [290, -13, Build.COTTAGE, -12],
	[318, 17, Build.FARM, 2], [334, 42, Build.BARN, -20], [366, 16, Build.FARM, -7], [388, -15, Build.FARM, 10], [396, -40, Build.STORE, -5], [424, 17, Build.COTTAGE, 4], [470, -18, Build.FARM, -8], [486, -44, Build.BARN, 12],
]
## Barns out in the meadows: x, z, direction.
const BARNS: Array[Vector3] = [Vector3(-216, -330, 140), Vector3(120, -190, 200), Vector3(262, -70, 170), Vector3(-6, -330, 190), Vector3(330, 20, 160), Vector3(180, 230, 10), Vector3(400, 350, -10), Vector3(20, 180, -20)]
## Kitchen gardens beside houses of ROW: number of the house, metres to its right.
const GARDENS: Array[Vector2i] = [Vector2i(0, 8), Vector2i(2, -9), Vector2i(7, 8), Vector2i(10, -9), Vector2i(14, 8), Vector2i(17, 9), Vector2i(20, -8), Vector2i(24, 8), Vector2i(28, 8)]
const GARDEN := Vector2(5.4, 3.8)
## Fenced orchards behind the houses, corners.
const ORCHARDS: Array[PackedVector2Array] = [
	[Vector2(-58, -36), Vector2(-22, -44), Vector2(-14, -92), Vector2(-54, -98)], [Vector2(76, 18), Vector2(118, 40), Vector2(140, -12), Vector2(96, -34)], [Vector2(108, 128), Vector2(150, 146), Vector2(136, 194), Vector2(96, 184)],
]
const TROUGH := Vector2(52.0, 51.5)
## Rails along the road: from, to.
const RAILS: Array[Vector4] = [Vector4(-88, -15, -58, 0), Vector4(134, 90, 164, 108), Vector4(136, 104, 158, 116), Vector4(254, 159, 288, 180), Vector4(262, 178, 292, 196), Vector4(-168, -146, -206, -214), Vector4(-150, -124, -138, -66)]
## Wooden cross at the fork.
const CROSS := Vector2(188.0, 117.5)

const NAMES: Dictionary = {Build.FARM: "farm", Build.BIG_FARM: "big_farm", Build.COTTAGE: "cottage", Build.BARN: "barn", Build.STORE: "store"}


func _init() -> void:
	center = Vector2(110.0, 20.0)
	reach = 520.0
	for row: Array in ROW:
		var on_road: Array[Vector2] = along_road(row[0])
		# South lies to the right of someone walking east.
		var spot: Vector2 = on_road[0] + Vector2(-on_road[1].y, on_road[1].x) * float(row[1])
		var to_road: Vector2 = (on_road[0] - spot).normalized()
		_add(spot, rad_to_deg(atan2(to_road.x, to_road.y)) + float(row[3]), row[2])
	for barn: Vector3 in BARNS:
		_add(Vector2(barn.x, barn.y), barn.z, Build.BARN)
	for garden: Vector2i in GARDENS:
		var house: Dictionary = sites.values()[garden.x]
		gardens.append({at = (house.at as Vector2) + Vector2.RIGHT.rotated(-deg_to_rad(house.facing)) * float(garden.y), size = GARDEN, facing = house.facing})
	sites[&"chapel"] = CHAPEL
	trough = TROUGH
	lanes = [[CART, ROAD_FROM_ARTH], [CART, ROAD]]
	lanes.append_array(WAYS)
	for orchard: PackedVector2Array in ORCHARDS:
		var around: PackedVector2Array = orchard.duplicate()
		around.append(orchard[0])
		fences.append(around)
	for rail: Vector4 in RAILS:
		fences.append(PackedVector2Array([Vector2(rail.x, rail.y), Vector2(rail.z, rail.w)]))
	meadows = [Vector2(-60, 60), Vector2(130, 180), Vector2(230, 60), Vector2(20, -120), Vector2(340, 130)]
	yards = [Vector2(-52, 8), Vector2(74, 72), Vector2(170, 130), Vector2(262, 184)]
	meeting_points = [Vector2(44, 46), Vector2(176, 113), Vector2(-40, 2)]
	add_up()


func _add(at: Vector2, facing: float, build: Build) -> void:
	sites[StringName("%s_%d" % [NAMES[build], sites.size()])] = {at = at, size = SIZES[build], facing = facing, build = build}


## Point on the road and its direction, so many metres after the bridge.
static func along_road(metres: float) -> Array[Vector2]:
	for i: int in ROAD.size() - 1:
		var long: float = ROAD[i].distance_to(ROAD[i + 1])
		if metres <= long or i == ROAD.size() - 2:
			return [ROAD[i].lerp(ROAD[i + 1], metres / long), (ROAD[i + 1] - ROAD[i]) / long]
		metres -= long
	return []
