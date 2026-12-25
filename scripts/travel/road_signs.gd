extends Node3D
## In the open land: signposts at the road to the nearest modelled places of
## the year, one on each side of the road.

@export var most_signs: int = 2
## Nobody puts up a sign for a place farther away than a long day, metres.
@export var farthest: float = 32000.0


func _ready() -> void:
	var shape := TerrainShape.shared() as TrueShape
	var road: GradedWay = _road(shape)
	if road == null:
		return
	var spot: int = _nearest_to_middle(road)
	var at: Vector2 = road.line[spot]
	var along: Vector2 = (road.line[mini(spot + 1, road.line.size() - 1)] - road.line[maxi(spot - 1, 0)]).normalized()
	var here: Vector2 = shape.to_swiss(at.x, at.y)
	var places: Array[Dictionary] = Regions.valid().filter(func(region: Dictionary) -> bool: return here.distance_to(region.middle) < farthest)
	places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_squared_to(a.middle) < here.distance_squared_to(b.middle))
	for i: int in mini(places.size(), most_signs):
		var way: Vector2 = shape.from_swiss(places[i].middle) - at
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var post := preload("res://scripts/travel/signpost.gd").new()
		post.leads_to = StringName(places[i].id)
		post.text = tr("Walk to %s, %d km") % [Words.of(places[i], "name"), maxi(roundi(way.length() / 1000.0), 1)]
		post.points_to = rad_to_deg(atan2(-way.x, -way.y))
		post.beside_road = 0.9
		var foot: Vector2 = at + along.orthogonal() * side * (road.half + 0.9) + along * side * 3.0
		post.position = Vector3(foot.x, 0.0, foot.y)
		add_child(post)


## The widest road; paths come after.
func _road(shape: TrueShape) -> GradedWay:
	var best: GradedWay = null
	for way: GradedWay in shape.ways:
		if way.line.size() > 1 and (best == null or way.half > best.half or (way.half == best.half and way.line.size() > best.line.size())):
			best = way
	return best


func _nearest_to_middle(road: GradedWay) -> int:
	var best: int = 0
	for i: int in road.line.size():
		if road.line[i].length_squared() < road.line[best].length_squared():
			best = i
	return best
