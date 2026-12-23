extends "res://scripts/lucerne/townsfolk.gd"
## The same people, in the streets of the town in true size.


func _init() -> void:
	count = 76
	talking_groups = 8
	streets = []
	walked = []
	talked_in = [0, 1, 3, 4]
	for called: String in ["Weinmarktgasse", "Kapellgasse", "Furrengasse", "Vordere Muehlengasse", "Weggisgasse", "Krongasse", "Reussgasse", "Roessligasse", "Pfistergasse", "Burgergasse", "Barfuessergasse", "Kramgasse",
			"Theilinggasse", "Hertensteinstrasse", "Reusssteg", "Hof suburb"]:
		for street: Array in Plan1478.streets() + Plan1478.streets(true):
			if street[0] == called:
				streets.append([street[1], Array(street[2])])
				walked.append(streets.size() - 1)
	meeting_points = []
	for square: Vector3 in Plan1478.squares():
		meeting_points.append(Vector2(square.x, square.y) + Vector2(square.z * 0.45, square.z * 0.4))
