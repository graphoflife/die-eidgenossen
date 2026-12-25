class_name WaldemmePlan
extends HamletPlan
## The invented hamlet on the terrace above the Waldemme, 1478. Farms stand
## singly in the meadows, as the sources describe the valley; only inn, chapel
## and four houses are close together at the road. See docs/ENTLEBUCH_1478.md.

const P := FieldMosaic.Kind.PASTURE
const H := FieldMosaic.Kind.HAY
const G := FieldMosaic.Kind.GRAIN
## Pieces of land: point, and what grows there. Pasture lies round the farms,
## hay further out, and grain only on a few small fields (documented: little grain).
const LAND: Array[Array] = [
	[Vector2(-162, 14), P], [Vector2(-160, 58), P], [Vector2(-160, 126), P], [Vector2(-184, 92), H], [Vector2(-118, 38), H],
	[Vector2(-122, 100), H], [Vector2(-142, 84), G], [Vector2(-190, -24), H], [Vector2(-146, -8), H], [Vector2(-92, -28), P],
	[Vector2(-126, -30), G], [Vector2(-186, -74), P], [Vector2(-134, -78), H], [Vector2(-74, -80), H], [Vector2(-44, -34), H],
	[Vector2(-64, 26), H], [Vector2(-70, 60), P], [Vector2(-14, 34), P], [Vector2(-22, 82), H], [Vector2(8, -18), H], [Vector2(44, 32), H],
	[Vector2(-76, 124), H], [Vector2(-30, 146), P], [Vector2(20, 116), H], [Vector2(74, 168), P], [Vector2(40, 146), G], [Vector2(30, 196), H],
	[Vector2(-128, 158), H], [Vector2(-82, 182), H], [Vector2(-34, 204), H], [Vector2(-172, 184), G], [Vector2(-150, 212), P], [Vector2(-96, 238), P], [Vector2(-40, 254), H],
	[Vector2(-152, 262), H], [Vector2(-166, 316), P], [Vector2(-116, 306), H], [Vector2(-196, 346), H],
	[Vector2(-240, 62), P], [Vector2(-242, 20), P], [Vector2(-246, -26), H], [Vector2(-250, -76), P], [Vector2(-238, 132), P], [Vector2(-236, 184), H], [Vector2(-246, 230), P], [Vector2(-240, 286), H],
	[Vector2(-190, 232), H], [Vector2(-186, 276), P],
	# Beyond the Rotbach: large common pasture and wild hay.
	[Vector2(24, -132), H], [Vector2(92, -128), P], [Vector2(158, -130), H], [Vector2(226, -132), P], [Vector2(296, -124), H],
	[Vector2(-6, -196), P], [Vector2(62, -202), H], [Vector2(128, -196), P], [Vector2(196, -204), H], [Vector2(262, -198), H], [Vector2(324, -190), P],
	[Vector2(150, -262), H], [Vector2(222, -266), P], [Vector2(290, -258), H], [Vector2(-54, -236), H],
]
## Numbers of two pieces above with a hedge between them.
const HEDGES: Array[Vector2i] = [
	Vector2i(1, 4), Vector2i(0, 4), Vector2i(2, 5), Vector2i(0, 8), Vector2i(7, 11), Vector2i(8, 12), Vector2i(9, 14), Vector2i(9, 13), Vector2i(4, 15), Vector2i(16, 15), Vector2i(16, 18),
	Vector2i(17, 18), Vector2i(17, 20), Vector2i(21, 22), Vector2i(22, 23), Vector2i(24, 26), Vector2i(23, 25), Vector2i(27, 31), Vector2i(28, 32), Vector2i(32, 33), Vector2i(27, 28),
	Vector2i(31, 34), Vector2i(34, 36), Vector2i(35, 36), Vector2i(39, 40), Vector2i(40, 41), Vector2i(42, 43), Vector2i(43, 44), Vector2i(46, 47), Vector2i(6, 5), Vector2i(38, 39), Vector2i(48, 49), Vector2i(50, 51), Vector2i(49, 55), Vector2i(56, 57), Vector2i(51, 57), Vector2i(53, 54),
]


func _init() -> void:
	center = Vector2(-120.0, 90.0)
	reach = 330.0
	sites = {
		# At the edge of the terrace, with the river behind it.
		&"inn": {at = Vector2(-219.5, 78.0), size = Vector2(10.0, 9.0), facing = 90.0},
		&"chapel": {at = Vector2(-186.0, 4.0), size = Vector2(5.4, 8.0), facing = -72.0},
		&"slope_farm": {at = Vector2(-185.0, 60.0), size = Vector2(6.8, 7.0), facing = -86.0},
		&"slope_barn": {at = Vector2(-170.0, 76.0), size = Vector2(6.0, 7.5), facing = -78.0},
		&"hut": {at = Vector2(-188.0, 122.0), size = Vector2(6.4, 6.6), facing = -74.0},
		&"hut_barn": {at = Vector2(-179.0, 146.0), size = Vector2(6.0, 8.0), facing = -112.0},
		&"brook_farm": {at = Vector2(-219.0, 132.0), size = Vector2(7.4, 7.0), facing = 74.0},
		&"brook_barn": {at = Vector2(-228.0, 154.0), size = Vector2(6.4, 8.5), facing = 40.0},
		# The first house for whoever comes up the valley.
		&"gate_farm": {at = Vector2(-236.0, 21.0), size = Vector2(7.2, 7.6), facing = 82.0},
		&"gate_barn": {at = Vector2(-240.0, 4.0), size = Vector2(6.2, 7.8), facing = 106.0, like = &"brook_barn"},
		# Single farms further out.
		&"bridge_farm": {at = Vector2(-96.0, -26.0), size = Vector2(7.4, 7.0), facing = -28.0},
		&"bridge_barn": {at = Vector2(-78.0, -14.0), size = Vector2(6.4, 8.5), facing = -70.0, like = &"brook_barn"},
		&"high_farm": {at = Vector2(66.0, 160.0), size = Vector2(6.8, 7.0), facing = -36.0},
		&"high_barn": {at = Vector2(86.0, 174.0), size = Vector2(6.0, 8.0), facing = -60.0, like = &"hut_barn"},
		&"south_farm": {at = Vector2(-168.0, 318.0), size = Vector2(6.8, 7.0), facing = -78.0, like = &"slope_farm"},
		&"south_barn": {at = Vector2(-150.0, 304.0), size = Vector2(6.0, 7.5), facing = -50.0, like = &"slope_barn"},
		# Hay barns in the meadows.
		&"hay_barn_1": {at = Vector2(-40.0, 190.0), size = Vector2(5.0, 5.6), facing = -60.0, like = &"slope_barn"},
		&"hay_barn_2": {at = Vector2(-92.0, 246.0), size = Vector2(5.0, 5.6), facing = 20.0, like = &"slope_barn"},
	}
	gardens = [
		{at = Vector2(-219.5, 91.6), size = Vector2(7.0, 4.2), facing = 0.0},
		{at = Vector2(-186.4, 131.4), size = Vector2(4.6, 3.2), facing = 16.0},
		{at = Vector2(-184.0, 50.4), size = Vector2(4.6, 3.6), facing = 4.0},
		{at = Vector2(-104.6, -32.0), size = Vector2(4.6, 3.6), facing = -28.0},
		{at = Vector2(-226.4, 30.2), size = Vector2(5.4, 3.6), facing = 80.0},
		{at = Vector2(57.4, 166.0), size = Vector2(4.6, 3.2), facing = -36.0},
	]
	# The road and the path to the pass come from data/land/roads.json.
	lanes = [
		[CART, [Vector2(-204.5, 78), Vector2(-209, 78), Vector2(-213.5, 78)]],
		[FOOT, [Vector2(-216, 24), Vector2(-207, 17), Vector2(-199, 11), Vector2(-191.5, 5.5)]],
		[CART, [Vector2(-196, 97), Vector2(-184, 88), Vector2(-175, 78)]],
		[CART, [Vector2(-218, 14), Vector2(-224, 13), Vector2(-230, 11)]],
		[FOOT, [Vector2(-204, 60), Vector2(-196, 59.5), Vector2(-189.5, 60)]],
		[FOOT, [Vector2(-204, 121), Vector2(-198, 122), Vector2(-192.5, 121)]],
		[CART, [Vector2(-206, 140), Vector2(-196, 142), Vector2(-184, 144)]],
		[CART, [Vector2(-206, 128), Vector2(-211, 130), Vector2(-214, 131)]],
		[CART, [Vector2(-210, 166), Vector2(-217, 162), Vector2(-223, 159)]],
		# To the farm near the bridge, to the high farm, to the southern one.
		[CART, [Vector2(-227, -46), Vector2(-206, -45), Vector2(-186, -42), Vector2(-150, -34), Vector2(-122, -26), Vector2(-104, -16), Vector2(-84, -11)]],
		[CART, [Vector2(-90, 96), Vector2(-60, 116), Vector2(-20, 134), Vector2(24, 150), Vector2(47, 166), Vector2(60, 172), Vector2(78, 179)]],
		[CART, [Vector2(-219, 312), Vector2(-206, 316), Vector2(-190, 314), Vector2(-172, 313), Vector2(-156, 308)]],
		# From behind the inn down the terrace to the gravel of the river.
		[FOOT, [Vector2(-211, 98), Vector2(-226, 101), Vector2(-241, 108), Vector2(-254, 122), Vector2(-268, 126), Vector2(-288, 118)]],
		# Into the wood to the gold washer, and up to the lookout in the south.
		[FOOT, [Vector2(168, 97), Vector2(177, 88), Vector2(180, 78), Vector2(188, 70)]],
		[FOOT, [Vector2(60, 172), Vector2(72, 204), Vector2(58, 246), Vector2(66, 292), Vector2(80, 330), Vector2(94, 368), Vector2(108, 398), Vector2(120, 422)]],
	]
	fences = [
		PackedVector2Array([Vector2(-196, 34), Vector2(-178, 32), Vector2(-160, 40), Vector2(-150, 58), Vector2(-152, 82)]),
		PackedVector2Array([Vector2(-197, 108), Vector2(-178, 108), Vector2(-160, 114), Vector2(-150, 132), Vector2(-156, 158)]),
		PackedVector2Array([Vector2(-216, 42), Vector2(-228, 44), Vector2(-235, 56), Vector2(-234, 72)]),
		# Beside the road, where the hamlet begins.
		PackedVector2Array([Vector2(-222.6, -4), Vector2(-234, -8), Vector2(-247, -6), Vector2(-254, 8), Vector2(-252, 28), Vector2(-240, 36)]),
		PackedVector2Array([Vector2(-217.4, -5), Vector2(-204, -8), Vector2(-190, -10), Vector2(-176, -6), Vector2(-170, 6)]),
		PackedVector2Array([Vector2(-215, 176), Vector2(-232, 178), Vector2(-244, 168), Vector2(-246, 146)]),
		PackedVector2Array([Vector2(-116, -44), Vector2(-92, -46), Vector2(-66, -36), Vector2(-60, -14), Vector2(-70, 4)]),
		PackedVector2Array([Vector2(46, 176), Vector2(66, 190), Vector2(96, 192), Vector2(106, 172), Vector2(94, 154)]),
		PackedVector2Array([Vector2(-196, 330), Vector2(-164, 336), Vector2(-138, 326), Vector2(-134, 300)]),
	]
	carts = [Vector3(-226.6, 4.6, 24), Vector3(-212.4, 88.6, 60), Vector3(-181.4, 71.0, -20), Vector3(-85.0, -22.0, 100)]
	hay = [Vector2(-231.4, 2.4), Vector2(-216.6, 58.6), Vector2(-221.8, 145.4), Vector2(-181.6, 137.6), Vector2(77.4, 163.0), Vector2(-160.4, 312.6)]
	washing = [Vector4(-193.6, 51.4, -190.0, 47.0), Vector4(-193.0, 114.0, -188.4, 112.4), Vector4(-102.0, -38.0, -96.0, -39.4)]
	meadows = [Vector2(-120, 60), Vector2(-60, 160), Vector2(-140, 200), Vector2(10, 110)]
	yards = [Vector2(-196, 118), Vector2(-206, 62)]
	meeting_points = [Vector2(-202.4, 63.6), Vector2(-209.6, 81.4), Vector2(-211.6, 9.4)]
	gates = [Vector4(-217.4, -5.0, -222.6, -4.0)]
	# Beside the inn: a rail for horses, their trough and hay, and level ground in front of it.
	tying_rails = [Vector4(-215.6, 61.0, -215.0, 66.6)]
	trough = Vector2(-200.4, 88.0)
	more_troughs = [Vector2(-212.8, 69.6)]
	orchards = [[Vector2(-164, 48), 12.0, 3, 2], [Vector2(-163, 126), -14.0, 2, 3], [Vector2(-239, 134), 30.0, 2, 3], [Vector2(-86, -36), -30.0, 3, 2],
		[Vector2(84, 154), -36.0, 3, 2], [Vector2(-150, 324), 10.0, 3, 2], [Vector2(-247, 18), 8.0, 2, 3]]
	trees = [["lime_tree", Vector2(-194.5, 80.0), 0.95], ["pear", Vector2(-228.5, 90.0), 1.0], ["cherry", Vector2(-210.6, 22.0), 1.05], ["cherry", Vector2(-188.0, 38.0), 0.95],
		["apple", Vector2(-214.0, 108.0), 0.9], ["ash", Vector2(-180.0, 14.0), 0.95], ["maple", Vector2(-62.0, 88.0), 1.1], ["maple", Vector2(-128.0, 66.0), 1.1], ["oak", Vector2(-6.0, 50.0), 1.0]]
	add_orchards()
	mosaic = FieldMosaic.new()
	# Along the foot of the slope, as one ploughs.
	mosaic.along = Vector2(0.16, 0.987).normalized()
	for piece: Array in LAND:
		mosaic.spots.append(piece[0])
		mosaic.kinds.append(piece[1])
	mosaic.hedged.assign(HEDGES)
	add_up()
