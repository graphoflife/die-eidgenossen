class_name BenchPlan
extends HamletPlan
## Houses, trails and meadows around a bench, out of its card.

func _init(card: BenchCard) -> void:
	center = card.bench
	reach = 60.0
	var far: float = 0.0
	for house: Dictionary in card.each("houses"):
		var place: Vector2 = card.spot(house.point)
		sites[StringName(house.id)] = {at = place, size = Vector2(house.size[0], house.size[1]), facing = float(house.facing)}
		center = place if sites.size() == 1 else center
		far = maxf(far, place.distance_to(center))
	reach += far
	for lane: Dictionary in card.each("lanes"):
		lanes.append([FOOT, Array(card.line(lane.points)), float(lane.get("tread", -0.5))])
	for point: Array in card.each("bells"):
		meadows.append(card.spot(point))
	lived_in.assign(card.fields.get("lived_in", ["spring", "summer", "autumn"]))
	farmed = false
	add_up()
