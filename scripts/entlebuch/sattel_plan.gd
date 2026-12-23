class_name SattelPlan
extends HamletPlan
## The invented alp below the Sattel, 1478: a herders' hut, a stable and a
## small store for cheese, lived in from June to September.


func _init() -> void:
	lived_in = [&"summer", &"autumn"]
	center = Vector2(-285.0, -10.0)
	reach = 90.0
	sites = {
		&"hut": {at = Vector2(-300.0, -12.0), size = Vector2(6.4, 6.6), facing = -96.0},
		&"hut_barn": {at = Vector2(-292.0, -36.0), size = Vector2(6.0, 8.0), facing = -72.0},
		&"cheese_store": {at = Vector2(-316.0, 14.0), size = Vector2(3.4, 3.8), facing = 160.0, like = &"slope_barn"},
	}
	trough = Vector2(-287.0, -4.0)
	lanes = [
		[FOOT, [Vector2(-272, -10), Vector2(-280, -9), Vector2(-292, -10), Vector2(-303, -8), Vector2(-311, 6)]],
		# To the spring behind the shelter.
		[FOOT, [Vector2(43, 71), Vector2(50, 90), Vector2(40, 108), Vector2(34, 122)]],
		[FOOT, [Vector2(-262, -20), Vector2(-272, -28), Vector2(-284, -33)]],
	]
	fences = [
		PackedVector2Array([Vector2(-276, -46), Vector2(-292, -54), Vector2(-312, -52), Vector2(-324, -38), Vector2(-324, -16)]),
	]
	hay = [Vector2(-284.6, -41.0)]
	meadows = [Vector2(-250, 20), Vector2(-200, -50), Vector2(-150, 40)]
	meeting_points = [Vector2(-290.0, 1.5)]
	add_up()
