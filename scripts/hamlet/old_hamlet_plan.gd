class_name OldHamletPlan
extends HamletPlan
## The hamlet of the old, invented valley (EntlebuchShape).


func _init() -> void:
	center = Vector2(-218.0, 28.0)
	## Nothing of the hamlet lies further from the centre.
	reach = 135.0
	## facing: direction of the front in degrees, 0 = south, 90 = east.
	sites = {
		&"inn": {at = Vector2(-229.0, 34.0), size = Vector2(10.0, 9.0), facing = 90.0},
		&"chapel": {at = Vector2(-195.0, -30.0), size = Vector2(5.4, 8.0), facing = -62.0},
		&"hut": {at = Vector2(-196.0, 62.0), size = Vector2(6.4, 6.6), facing = -62.0},
		&"hut_barn": {at = Vector2(-201.0, 90.0), size = Vector2(6.0, 8.0), facing = -100.0},
		&"brook_farm": {at = Vector2(-240.0, -4.0), size = Vector2(7.4, 7.0), facing = 62.0},
		&"brook_barn": {at = Vector2(-250.0, -21.0), size = Vector2(6.4, 8.5), facing = 25.0},
		&"slope_farm": {at = Vector2(-202.0, 13.0), size = Vector2(6.8, 7.0), facing = -82.0},
		&"slope_barn": {at = Vector2(-198.0, 32.0), size = Vector2(6.0, 7.5), facing = -98.0},
	}
	trough = Vector2(-219.5, 20.0)
	## Kitchen gardens beside the houses.
	gardens = [
		{at = Vector2(-229.5, 43.4), size = Vector2(7.0, 4.2), facing = 0.0},
		{at = Vector2(-246.6, -0.6), size = Vector2(4.6, 3.6), facing = 62.0},
		{at = Vector2(-194.4, 56.0), size = Vector2(4.6, 3.2), facing = 28.0},
	]
	## Kind and course of each lane. They follow the slope with bends instead of
	## climbing straight up. Later ones join the earlier ones at their height.
	lanes = [
		# Through the hamlet and along the lake to the signpost.
		[CART, [Vector2(-214, 124), Vector2(-214, 108), Vector2(-213.5, 94), Vector2(-212, 78), Vector2(-213, 58), Vector2(-215, 38), Vector2(-216, 18),
			Vector2(-220, -6), Vector2(-228, -28), Vector2(-240, -46), Vector2(-254, -60), Vector2(-265, -74), Vector2(-271, -92), Vector2(-271, -108),
			Vector2(-271, -124), Vector2(-273.5, -142), Vector2(-277, -160), Vector2(-279, -182), Vector2(-278, -206), Vector2(-279, -232), Vector2(-284, -262)]],
		# To the shore of the lake, to the inn, both farms and both barns.
		[CART, [Vector2(-271, -90), Vector2(-277, -97), Vector2(-283.5, -101)]],
		[CART, [Vector2(-215, 32), Vector2(-223, 31.4)]],
		[CART, [Vector2(-215, 35), Vector2(-209, 34.5), Vector2(-203, 32.5)]],
		[FOOT, [Vector2(-216, 15), Vector2(-211, 13), Vector2(-207, 13.5)]],
		[FOOT, [Vector2(-220.4, -7), Vector2(-226, -5), Vector2(-234, -1)]],
		[CART, [Vector2(-228.5, -29), Vector2(-236, -25), Vector2(-246, -14)]],
		# Up to the barn and the hut along the terrace, and the short way with steps.
		[CART, [Vector2(-214, 113), Vector2(-209, 104), Vector2(-206.5, 96), Vector2(-206, 88), Vector2(-203, 80), Vector2(-201.8, 72), Vector2(-201.3, 66)]],
		[FOOT, [Vector2(-212.8, 63), Vector2(-207, 65.5), Vector2(-201.8, 65)]],
		# Around the hill to the chapel, where the path to the pass begins.
		[FOOT, [Vector2(-217, 6), Vector2(-212, -1), Vector2(-203, -4.5), Vector2(-194, -6.5), Vector2(-187, -11), Vector2(-184.5, -17.5), Vector2(-189, -22.5),
			Vector2(-196, -21.5), Vector2(-201, -26.5)]],
	]
	fences = [
		PackedVector2Array([Vector2(-219, 47), Vector2(-222, 53), Vector2(-235, 54)]),
		PackedVector2Array([Vector2(-207, 4), Vector2(-198, 1), Vector2(-190, 6), Vector2(-188, 18)]),
		PackedVector2Array([Vector2(-245, 5), Vector2(-252, -2), Vector2(-258, -14), Vector2(-257, -28)]),
		PackedVector2Array([Vector2(-205, 55), Vector2(-199, 50), Vector2(-190, 52), Vector2(-186, 61)]),
		PackedVector2Array([Vector2(-218.5, 62), Vector2(-218, 74), Vector2(-217, 88)]),
	]
	carts = [Vector3(-222.6, 26.6, 60), Vector3(-203.3, 36.6, -20)]
	hay = [Vector2(-245.0, -23.2), Vector2(-200.6, 95.4)]
	washing = [Vector4(-208.5, 6.2, -202.5, 4.6), Vector4(-202.0, 58.0, -199.0, 53.0)]
	meadows = [Vector2(-120, 60), Vector2(-150, -40), Vector2(-90, 130)]
	yards = [Vector2(-204, 50), Vector2(-234, 14)]
	add_up()
