class_name VillageShape
extends IslandShape
## Platform "Village street": houses of the building kit round a well, a chapel,
## gardens, and strips of grain and cabbage behind them. The recipe is
## data/lab/village.json; after a change open tools/make_lab_village.tscn, press F6.

const SEA_LEVEL_OF_ZERO: float = 640.0
const DECK := Rect2(11.0, 32.0, 9.0, 6.0)
const PLACES_FILE: String = "res://data/lab/village_places.json"
const WELL := Vector2(3.0, 2.0)
## Nobody builds nearer than this to the cut edge, metres.
const EDGE_ROOM: float = 1.8
const STREET: Array[Vector2] = [Vector2(15.5, 32.0), Vector2(14.0, 24.0), Vector2(9.5, 14.0), Vector2(3.0, 2.0), Vector2(-3.0, -8.0), Vector2(-10.0, -17.5), Vector2(-14.0, -25.0), Vector2(-15.5, -32.0)]
const LANE: Array[Vector2] = [Vector2(3.0, 2.0), Vector2(13.0, -2.5), Vector2(23.0, -4.0), Vector2(32.0, -3.0)]
const FIELD_WAY: Array[Vector2] = [Vector2(9.5, 14.0), Vector2(0.0, 15.0), Vector2(-12.0, 11.5), Vector2(-22.0, 6.0), Vector2(-32.0, 3.0)]
const STREET_HALF: float = 1.5
const LANE_HALF: float = 1.1
const POINTS: Dictionary[String, Vector2] = {"well": WELL, "inn": Vector2(-8.0, 1.0), "chapel": Vector2(17.0, -20.0), "smithy": Vector2(18.0, 12.0), "farm": Vector2(-20.0, -12.0), "barn": Vector2(-22.0, -24.0),
	"upper": Vector2(-1.0, -21.0), "lane": Vector2(24.0, 5.0)}
## Middle, direction of the strips in degrees, length, breadth, third, bend: see FieldsPlan.
const FIELDS: Array[Array] = [[Vector2(-14.5, 24.2), 4.0, 28.0, 12.6, FieldsPlan.Third.WINTER, 0.8], [Vector2(26.0, 24.2), 90.0, 12.0, 9.6, FieldsPlan.Third.PLOTS, 0.0]]
const TREES: Array[Array] = [["lime_tree", Vector2(8.4, 4.8), 0.75], ["apple", Vector2(27.5, -12.0), 1.0], ["pear", Vector2(27.0, -19.5), 1.05], ["cherry", Vector2(24.0, -27.5), 1.0], ["apple", Vector2(9.5, -28.0), 0.95], ["hazel", Vector2(-28.5, 13.0), 0.8],
	["oak", Vector2(-27.5, 8.8), 0.75], ["hazel", Vector2(2.0, 29.0), 0.75], ["apple", Vector2(28.5, 15.0), 0.85], ["maple", Vector2(-27.5, -29.0), 0.85]]

var _town := TownPlaces.new(PLACES_FILE)


func compute_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var height: float = 3.0 + 3.4 * smoothstep(20.0, -34.0, z + x * 0.25)
	height += _detail.get_noise_2d(x, z) * 0.55
	# Level round the well, at the height the slope has there: no mound, no pit.
	height = lerpf(4.0, height, smoothstep(5.0, 15.0, at.distance_to(WELL)))
	var to_deck: float = maxf(at.distance_to(Vector2(15.5, 33.0)) - 4.0, 0.0)
	return lerpf(deck_height() + 0.02, height, smoothstep(0.0, 9.0, to_deck))


func _shape_land() -> void:
	var grader := WayGrader.new(self)
	for one: Array in [[STREET, GradedWay.Kind.CART, STREET_HALF], [LANE, GradedWay.Kind.CART, LANE_HALF], [FIELD_WAY, GradedWay.Kind.CART, LANE_HALF]]:
		var course: Array[Vector2] = one[0]
		var way := GradedWay.new(PackedVector2Array(course), one[1], one[2])
		grader.grade(way)
		ways.append(way)
	fields = FieldMap.new(self, FIELDS, [] as Array[Array], [] as Array[Array], func(at: Vector2) -> float: return _town.distance(at))
	fields.wet = -INF
	fields.edge_room = 1.5
	fields.town_room = 1.5
	fields.lay_out()


## For tools/make_town.gd: names of the recipe.
func town_point(id: String) -> Vector2:
	return POINTS[id]


func town_line(id: String) -> PackedVector2Array:
	return PackedVector2Array({"street": STREET, "lane": LANE, "field_way": FIELD_WAY}[id])


## Beyond the edge the land seems to fall steeply, so no house is put there.
func town_land(at: Vector2) -> float:
	var beyond: float = maxf(absf(at.x), absf(at.y)) - (HALF - EDGE_ROOM)
	return height_at(at.x, at.y) - maxf(beyond, 0.0) * 40.0


func building_distance(x: float, z: float) -> float:
	return _town.distance(Vector2(x, z))


func _make_trodden_image() -> Image:
	var image: Image = Trodden.new().paint(ways, func(x: float, z: float) -> float: return _town.distance(Vector2(x, z), Trodden.REACH), Rect2(-HALF, -HALF, SIZE, SIZE))
	return _bare_edge(image)


func furnish(to: Node3D) -> void:
	var town := KitTown.new()
	town.places_file = PLACES_FILE
	town.name = "Town"
	to.add_child(town)


func sea_height(height: float) -> float:
	return SEA_LEVEL_OF_ZERO + height


func lone_tree_chance(_x: float, _z: float) -> float:
	return 0.0


func has_orchard(_x: float, _z: float) -> bool:
	return false


func planted_trees() -> Array[Array]:
	return TREES


func deck() -> Rect2:
	return DECK


func first_look() -> float:
	return 25.0


func places() -> Dictionary:
	return {"Deck": DECK.get_center(), "At the well": WELL + Vector2(2.6, 2.6), "By the field": Vector2(-12.0, 12.4), "Up the street": Vector2(-10.0, -17.5)}
