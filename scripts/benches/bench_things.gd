class_name BenchThings
extends SiteBuilder
## Puts up what the BenchCard of the place names: benches, fences, signs,
## boulders, houses and small things. What they look like is guessed.

const LOOKS: Dictionary[String, Dictionary] = {
	"hay_barn": {wall_height = 2.7, roof_rise = 1.5, base_height = 0.45, dressed = false, old = true, gate = 1.5},
	"alp_hut": {wall_height = 2.6, roof_rise = 1.5, base_height = 0.6, dressed = false, old = true, windows = 2, door = true},
	"pigsty": {wall_height = 1.7, roof_rise = 0.8, base_height = 0.3, dressed = false, old = true, gate = 0.9},
	"farmhouse": {wall_height = 4.6, roof_rise = 2.4, base_height = 1.0, dressed = true, old = false, windows = 4, upper = 3, door = true, eaves = 1.3},
	"inn": {wall_height = 4.4, roof_rise = 1.9, base_height = 0.8, dressed = true, old = false, windows = 4, upper = 4, door = true, eaves = 1.2}}

var _card: BenchCard


func _ready() -> void:
	_card = (_shape as BenchShape).card
	_seat(_card.bench, _card.out, _card.fields.get("seat", {}))
	for fence: Dictionary in _card.each("fences"):
		if fence.get("kind", "wire") == "split":
			TodayProps.split_fence(at, _card.line(fence.points))
		else:
			TodayProps.wire_fence(at, _card.line(fence.points))
	for sign_post: Dictionary in _card.each("signs"):
		var arms: Array[Array] = []
		arms.assign(sign_post.arms)
		var spot: Vector2 = _card.spot(sign_post.point)
		TodayProps.hiking_sign(self, at(spot), spot, sign_post.name, arms)
	for stone: Array in _card.each("boulders"):
		_boulder(_card.spot(stone[0]), Vector3(stone[1][0], stone[1][1], stone[1][2]))
	for field: Array in _card.each("rubble"):
		_rubble(_card.spot(field[0]), field[1], field[2], field[3])
	for house: Dictionary in _card.each("houses"):
		_house(house)
	for thing: Dictionary in _card.each("things"):
		_thing(thing)
	show_all()
	if not _card.each("falls").is_empty():
		add_child(BenchFalls.new(_shape))
	add_child(BenchSounds.new(_card))


func _seat(spot: Vector2, out: Vector2, seat: Dictionary) -> void:
	var foot: Vector3 = _shape.on_ground(spot)
	BenchMaker.build(at(spot), foot, out, seat)
	add_child(RestSeat.new(foot, Vector3(out.x, 0, out.y), BenchMaker.width_of(seat), TodayProps.BENCH_HIGH + 0.005))


func _boulder(spot: Vector2, size: Vector3) -> void:
	var site: SiteSketch = at(spot)
	var foot: Vector3 = _shape.on_ground(spot, size.y * 0.10)
	var turn := Basis(Vector3.UP, site.rng.randf() * TAU)
	StoneWork.boulder(site.base, Transform3D(turn, foot - site.origin), size * 0.55, site.rng, StoneWork.tone(Color(0.36, 0.35, 0.33, 1.0), site.rng, 0.12))
	site.solid(foot, Vector3(size.x, size.y, size.z) * 0.72, turn)


## Stones the frost has broken off, more of them in the middle. Too low to stop anybody.
func _rubble(around: Vector2, radius: float, many: int, largest: float) -> void:
	var site: SiteSketch = at(around)
	for i: int in many:
		var spot: Vector2 = around + Vector2.from_angle(site.rng.randf() * TAU) * radius * site.rng.randf()
		if spot.distance_to(_card.bench) < 2.2 or _shape.is_wet(spot.x, spot.y, 0.3) or not _shape.is_free(spot.x, spot.y, 0.2):
			continue
		var side: float = largest * lerpf(0.22, 1.0, pow(site.rng.randf(), 3.0))
		var size := Vector3(side, side * site.rng.randf_range(0.4, 0.75), side * site.rng.randf_range(0.6, 1.0))
		var foot: Vector3 = _shape.on_ground(spot, size.y * 0.08)
		StoneWork.boulder(site.base, Transform3D(Basis(Vector3.UP, site.rng.randf() * TAU), foot - site.origin), size * 0.55, site.rng, StoneWork.tone(Color(0.34, 0.34, 0.33, 1.0), site.rng, 0.16))


func _house(values: Dictionary) -> void:
	var look: Dictionary = LOOKS[values.look]
	var house := LogHouse.new()
	var site: Dictionary = _shape.hamlet.sites[StringName(values.id)]
	house.size = site.size
	house.wood = BuildingParts.OLD_LOG if look.old else BuildingParts.LOG
	for key: String in ["wall_height", "roof_rise", "base_height", "dressed", "eaves"]:
		if look.has(key):
			house.set(key, look[key])
	house.build_seed = int(values.get("seed", String(values.id).hash() % 1000))
	house.openings.assign(_openings(look, site.size))
	house.position = _shape.on_ground(site.at)
	house.rotation_degrees.y = site.facing
	add_child(house)


func _openings(look: Dictionary, size: Vector2) -> Array[Dictionary]:
	var holes: Array[Dictionary] = []
	if look.has("gate"):
		holes.append({side = LogHouse.Wall.FRONT, at = 0.2, width = look.gate, bottom = 0.0, height = 1.9 if look.gate > 1.0 else 1.2, kind = "gate"})
	if look.get("door", false):
		holes.append({side = LogHouse.Wall.LEFT, at = size.y * 0.2, width = 1.0, bottom = 0.0, height = 1.95, kind = "door"})
	for row: Array in [["windows", 0.85], ["upper", 3.05]]:
		var count: int = look.get(row[0], 0)
		for i: int in count:
			holes.append({side = LogHouse.Wall.FRONT, at = (float(i) + 0.5 - count * 0.5) * minf(size.x / (count + 0.3), 1.9), width = 0.75, bottom = row[1], height = 0.75,
					kind = "lit" if i == 1 else "window"})
	return holes


func _thing(values: Dictionary) -> void:
	var spot: Vector2 = _card.spot(values.point)
	var foot: Vector3 = _shape.on_ground(spot)
	var facing: float = -deg_to_rad(values.get("facing", 0.0))
	match values.kind:
		"shelter":
			TodayProps.picnic_shelter(at(spot), foot, facing)
		"table":
			TodayProps.picnic_table(at(spot), foot, facing)
		"box":
			TodayProps.bag_box(at(spot), foot, facing)
		"plate":
			_boulder(spot, Vector3(0.9, 1.1, 0.6))
		"cairn":
			for k: int in 4:
				_boulder(spot + Vector2(sin(k * 2.0), cos(k * 2.0)) * 0.12, Vector3.ONE * (0.55 - k * 0.09))
		"bench":
			_seat(spot, BenchCard.towards(values.facing), values.get("seat", {}))
		"stone_seat":
			_stone_seat(spot, BenchCard.towards(values.facing))


## A flat slab at the shore, just high enough to sit on.
func _stone_seat(spot: Vector2, out: Vector2) -> void:
	const HIGH: float = 0.42
	var site: SiteSketch = at(spot)
	var foot: Vector3 = _shape.on_ground(spot)
	var turn := Basis(Vector3.UP, atan2(out.x, out.y))
	StoneWork.boulder(site.base, Transform3D(turn, foot - site.origin - Vector3.UP * 0.05), Vector3(1.10, 1.0, 0.72), site.rng, Color(0.36, 0.35, 0.33, 1.0))
	site.solid(foot + Vector3.UP * HIGH * 0.5, Vector3(1.3, HIGH, 0.7), turn)
	add_child(RestSeat.new(foot, Vector3(out.x, 0, out.y), 1.1, HIGH + 0.005))
