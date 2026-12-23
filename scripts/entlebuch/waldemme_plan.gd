class_name WaldemmePlan
extends HamletPlan
## The invented hamlet on the terrace above the Waldemme, 1478. Farms stand
## singly in the meadows, as the sources describe the valley; only inn, chapel
## and three houses are close together at the road. See docs/ENTLEBUCH_1478.md.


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
		# Single farms further out.
		&"bridge_farm": {at = Vector2(-96.0, -26.0), size = Vector2(7.4, 7.0), facing = -28.0, like = &"brook_farm"},
		&"bridge_barn": {at = Vector2(-78.0, -14.0), size = Vector2(6.4, 8.5), facing = -70.0, like = &"brook_barn"},
		&"high_farm": {at = Vector2(66.0, 160.0), size = Vector2(6.8, 7.0), facing = -36.0, like = &"slope_farm"},
		&"high_barn": {at = Vector2(86.0, 174.0), size = Vector2(6.0, 8.0), facing = -60.0, like = &"hut_barn"},
		&"south_farm": {at = Vector2(-168.0, 318.0), size = Vector2(6.8, 7.0), facing = -78.0, like = &"slope_farm"},
		&"south_barn": {at = Vector2(-150.0, 304.0), size = Vector2(6.0, 7.5), facing = -50.0, like = &"slope_barn"},
		# Hay barns in the meadows.
		&"hay_barn_1": {at = Vector2(-40.0, 190.0), size = Vector2(5.0, 5.6), facing = -60.0, like = &"slope_barn"},
		&"hay_barn_2": {at = Vector2(-92.0, 246.0), size = Vector2(5.0, 5.6), facing = 20.0, like = &"slope_barn"},
	}
	trough = Vector2(-200.4, 88.0)
	gardens = [
		{at = Vector2(-219.5, 91.6), size = Vector2(7.0, 4.2), facing = 0.0},
		{at = Vector2(-186.4, 131.4), size = Vector2(4.6, 3.2), facing = 16.0},
		{at = Vector2(-184.0, 50.4), size = Vector2(4.6, 3.6), facing = 4.0},
		{at = Vector2(-104.6, -32.0), size = Vector2(4.6, 3.6), facing = -28.0},
		{at = Vector2(57.4, 166.0), size = Vector2(4.6, 3.2), facing = -36.0},
	]
	# The road and the path to the pass come from data/land/roads.json.
	lanes = [
		[CART, [Vector2(-204.5, 78), Vector2(-209, 78), Vector2(-213.5, 78)]],
		[FOOT, [Vector2(-216, 24), Vector2(-207, 17), Vector2(-199, 11), Vector2(-191.5, 5.5)]],
		[CART, [Vector2(-196, 97), Vector2(-184, 88), Vector2(-175, 78)]],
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
		[FOOT, [Vector2(60, 172), Vector2(72, 204), Vector2(58, 246), Vector2(66, 292), Vector2(46, 330), Vector2(54, 372), Vector2(38, 408)]],
	]
	fences = [
		PackedVector2Array([Vector2(-196, 34), Vector2(-178, 32), Vector2(-160, 40), Vector2(-150, 58), Vector2(-152, 82)]),
		PackedVector2Array([Vector2(-197, 108), Vector2(-178, 108), Vector2(-160, 114), Vector2(-150, 132), Vector2(-156, 158)]),
		PackedVector2Array([Vector2(-212, 40), Vector2(-226, 42), Vector2(-233, 56), Vector2(-234, 72)]),
		PackedVector2Array([Vector2(-215, 176), Vector2(-232, 178), Vector2(-244, 168), Vector2(-246, 146)]),
		PackedVector2Array([Vector2(-116, -44), Vector2(-92, -46), Vector2(-66, -36), Vector2(-60, -14), Vector2(-70, 4)]),
		PackedVector2Array([Vector2(46, 176), Vector2(66, 190), Vector2(96, 192), Vector2(106, 172), Vector2(94, 154)]),
		PackedVector2Array([Vector2(-196, 330), Vector2(-164, 336), Vector2(-138, 326), Vector2(-134, 300)]),
	]
	carts = [Vector3(-211.6, 68.0, 60), Vector3(-181.4, 71.0, -20), Vector3(-85.0, -22.0, 100)]
	hay = [Vector2(-221.8, 145.4), Vector2(-181.6, 137.6), Vector2(77.4, 163.0), Vector2(-160.4, 312.6)]
	washing = [Vector4(-193.6, 51.4, -190.0, 47.0), Vector4(-193.0, 114.0, -188.4, 112.4), Vector4(-102.0, -38.0, -96.0, -39.4)]
	meadows = [Vector2(-120, 60), Vector2(-60, 160), Vector2(-140, 200), Vector2(10, 110)]
	yards = [Vector2(-196, 118), Vector2(-206, 62)]
	meeting_points = [Vector2(-201.5, 82.5), Vector2(-209.4, 70.6)]
	add_up()
