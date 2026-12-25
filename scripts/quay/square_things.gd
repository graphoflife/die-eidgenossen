extends Node3D
## What stands on Schwanenplatz and on the square before the station: pavements
## along the houses and the river, an island for those who wait, kiosk, lamps,
## parked cars and bicycles. All of it invented in the spirit of about 1950.

@export var lamp_high: float = 4.6
@export var reach: float = 260.0
@export var kerb_high: float = 0.14
## Houses of `blocks` with a pavement before them.
@export var paved_blocks: int = 4

const TOP: float = QuayShape.QUAY + 0.06
## Middle, half length, half breadth, direction in degrees.
const ISLANDS: Array[Vector4] = [Vector4(-409, 58, 13.0, 4.2), Vector4(-292, 262, 15.0, 4.6)]
const ISLAND_TURNS: Array[float] = [12.0, 0.0]
## Place and direction in degrees of parked cars: [x, z, turn, paint].
const CARS: Array[Array] = [[-426, 39.5, 98, 0], [-419, 38.6, 98, 3], [-406.5, 36.9, 98, 1], [-447, 66, 58, 4], [-453, 62, 58, 2],
	[-330, 244, 4, 1], [-326.6, 244, 4, 0], [-323.2, 244, 4, 4], [-250, 246, -3, 2], [-246.6, 246, -3, 0], [-243.2, 246, -3, 3]]

var _ground := MeshSketch.new()
var _things := MeshSketch.new()
var _cars := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	QuayPlan.raised.clear()
	add_child(_body)
	_pavements()
	_river_side()
	for i: int in ISLANDS.size():
		_island(ISLANDS[i], deg_to_rad(ISLAND_TURNS[i]), i == 0)
	for one: Array in CARS:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(one[2])), Vector3(one[0], TOP, one[1]))
		StreetParts.car(_cars, place, StreetParts.PAINTS[one[3]])
		BuildingParts.add_box(_body, place * Vector3(0, 0.7, 0), Vector3(1.75, 1.45, 4.3), place.basis)
	_station_front()
	# On the pavement of the promenade, two more by the big hotel.
	for one: Vector3 in [Vector3(88, 21.4, 2), Vector3(94, 21.4, 0), Vector3(171, 21.4, 0), Vector3(177, 21.4, 4), Vector3(300, 21.4, 3), Vector3(332, 21.4, 1), Vector3(530, 21.4, 0), Vector3(536, 21.4, 2)]:
		var spot: Vector2 = QuayPlan.spot(one.x, one.y)
		var place := Transform3D(Basis(Vector3.UP, QuayPlan.turn(one.x) + PI * 0.5), Vector3(spot.x, QuayShape.QUAY + 0.04, spot.y))
		StreetParts.car(_cars, place, StreetParts.PAINTS[int(one.z)])
		BuildingParts.add_box(_body, place * Vector3(0, 0.7, 0), Vector3(1.75, 1.45, 4.3), place.basis)
	ModernParts.add_mesh(self, _ground, Vector3.ZERO, 0.0, false)
	ModernParts.add_mesh(self, _things, Vector3.ZERO, reach)
	ModernParts.add_mesh(self, _cars, Vector3.ZERO, reach * 1.6)


## A raised slab with a kerb of granite around it; `i` keeps neighbours from fighting for the same height.
func _slab(place: Transform3D, size: Vector2, i: int) -> void:
	var up: float = kerb_high + i * 0.004
	QuayPlan.raised.append([Transform2D(-place.basis.get_euler().y, Vector2(place.origin.x, place.origin.z)), size * 0.5, place.origin.y + up])
	_ground.box(place * Vector3(0, up - 0.2, 0), Vector3(size.x, 0.4, size.y), ModernParts.SLABS, place.basis)
	for side: float in [-1.0, 1.0]:
		_ground.box(place * Vector3(0, up - 0.196, side * size.y * 0.5), Vector3(size.x + 0.24, 0.4, 0.24), ModernParts.GRANITE * Color(1.35, 1.35, 1.35), place.basis)
		_ground.box(place * Vector3(side * size.x * 0.5, up - 0.198, 0), Vector3(0.24, 0.4, size.y), ModernParts.GRANITE * Color(1.35, 1.35, 1.35), place.basis)
	BuildingParts.add_box(_body, place * Vector3(0, up - 0.2, 0), Vector3(size.x + 0.2, 0.4, size.y + 0.2), place.basis)


func _pavements() -> void:
	var blocks: Array = QuayPlan.PLAN.data.blocks
	for i: int in paved_blocks:
		var block: Array = blocks[i]
		var turn := Basis(Vector3.UP, deg_to_rad(block[4]))
		var place := Transform3D(turn, Vector3(block[0], TOP, block[1]) + turn * Vector3(0, 0, float(block[3]) * 0.5 + 2.2))
		_slab(place, Vector2(float(block[2]) + 0.8, 4.6), i)
		for side: float in [-0.32, 0.32]:
			_lamp(place * Vector3(side * float(block[2]), kerb_high, 1.7))
		if i == 1:
			StreetParts.poster_pillar(_things, place * Vector3(9.0, kerb_high, 1.0))
			BuildingParts.add_box(_body, place * Vector3(9.0, 1.8, 1.0), Vector3(1.2, 3.4, 1.2), place.basis)
		if i == 0:
			_bicycles(place * Transform3D(Basis.IDENTITY, Vector3(-11.0, kerb_high, 1.2)), 7)


## Pavement and railing along the river from the chapel bridge to the road bridge.
func _river_side() -> void:
	var bank: PackedVector2Array = GradedWay.even_steps(QuayPlan.river_bank(), 3.0, true)
	var gate: Vector2 = QuayPlan.chapel_bridge()[0]
	for end: Vector2 in QuayPlan.chapel_bridge():
		if end.distance_to(Vector2(-440, 85)) < gate.distance_to(Vector2(-440, 85)):
			gate = end
	var road: Vector2 = QuayPlan.seebruecke()[0]
	var count: int = 0
	for i: int in bank.size() - 1:
		var middle: Vector2 = (bank[i] + bank[i + 1]) * 0.5
		if middle.x < -530.0 or middle.distance_to(road) < QuayPlan.BRIDGE_WIDE * 0.5 + 1.0 or middle.x > road.x:
			continue
		var way: Vector2 = (bank[i + 1] - bank[i]).normalized()
		var inland := Vector2(way.y, -way.x)
		var turn := Basis(Vector3.UP, atan2(-way.y, way.x))
		var foot := Vector3(middle.x, TOP, middle.y)
		if middle.distance_to(gate) > 5.5:
			var a: Vector2 = bank[i] + inland * 0.35
			var b: Vector2 = bank[i + 1] + inland * 0.35
			StreetParts.railing(_things, Vector3(a.x, TOP + 0.05, a.y), Vector3(b.x, TOP + 0.05, b.y), 1.02, ModernParts.IRON)
			BuildingParts.add_box(_body, foot + Vector3(inland.x, 0, inland.y) * 0.35 + Vector3.UP * 0.6, Vector3(bank[i].distance_to(bank[i + 1]) + 0.05, 1.25, 0.1), turn)
		_ground.box(foot + Vector3(inland.x, 0, inland.y) * 6.0 + Vector3.UP * 0.02, Vector3(bank[i].distance_to(bank[i + 1]) + 0.3, 0.12, 0.26), ModernParts.GRANITE * Color(1.35, 1.35, 1.35), turn)
		count += 1
		if count % 8 == 4 and middle.distance_to(gate) > 8.0:
			_lamp(foot + Vector3(inland.x, 0, inland.y) * 5.2)
		if count % 8 == 0 and middle.distance_to(gate) > 8.0:
			var seat := Transform3D(turn, foot + Vector3(inland.x, 0, inland.y) * 3.2)
			StreetParts.bench(_things, seat)
			BuildingParts.add_box(_body, seat * Vector3(0, 0.4, -0.05), Vector3(1.9, 0.8, 0.5), turn)


func _island(island: Vector4, turned: float, with_kiosk: bool) -> void:
	var place := Transform3D(Basis(Vector3.UP, turned), Vector3(island.x, TOP, island.y))
	_slab(place, Vector2(island.z * 2.0, island.w * 2.0), 0)
	var up := Vector3.UP * kerb_high
	for x: float in [-1.0, 1.0]:
		_lamp(place * (Vector3(x * (island.z - 1.0), 0, 0) + up))
		for z: float in [-1.0, 1.0]:
			StreetParts.bollard(_things, place * (Vector3(x * (island.z - 0.5), 0, z * (island.w - 0.5)) + up))
	if with_kiosk:
		StreetParts.kiosk(_things, place * Transform3D(Basis.IDENTITY, Vector3(-7.0, kerb_high, 0)))
		BuildingParts.add_box(_body, place * Vector3(-7.0, 1.6, 0), Vector3(3.6, 3.2, 2.8), place.basis)
		_word(place * Vector3(-7.0, kerb_high + 2.75, 1.42), place.basis, "KIOSK")
	_shelter(place * Transform3D(Basis.IDENTITY, Vector3(3.5 if with_kiosk else 0.0, kerb_high, 0)))


## Roof on six thin posts, a glass wall at the back, two benches: for those who wait for the tram.
func _shelter(place: Transform3D) -> void:
	const HALF := Vector2(4.6, 1.5)
	var green := Color(0.045, 0.125, 0.085, 0.3)
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_things.stick(place * Vector3(x * (HALF.x - 0.3), 0, z * (HALF.y - 0.4)), place * Vector3(x * (HALF.x - 0.3), 2.7, z * (HALF.y - 0.4)), 0.06, 0.05, 8, green)
	_things.box(place * Vector3(0, 2.78, 0), Vector3(HALF.x * 2.0, 0.16, HALF.y * 2.0 + 0.4), green, place.basis)
	ModernParts.hipped(_things, place.basis, 0.0, HALF + Vector2(0.15, 0.3), Vector2(HALF.x - 1.4, 0.15), 0.55, ModernParts.COPPER, place * Vector3(0, 2.86, 0))
	for x: float in [-1.0, 1.0]:
		_things.box(place * Vector3(x * HALF.x * 0.5, 1.45, -HALF.y + 0.4), Vector3(HALF.x - 0.5, 1.5, 0.03), Color(0.05, 0.05, 0.03, 0.7), place.basis)
		_things.box(place * Vector3(x * HALF.x * 0.5, 0.45, -HALF.y + 0.4), Vector3(HALF.x - 0.5, 0.55, 0.06), green, place.basis)
		var seat := place * Transform3D(Basis.IDENTITY, Vector3(x * 2.2, 0, -HALF.y + 0.85))
		StreetParts.bench(_things, seat)
		BuildingParts.add_box(_body, seat * Vector3(0, 0.4, -0.2), Vector3(1.9, 0.8, 0.7), place.basis)
	BuildingParts.add_box(_body, place * Vector3(0, 1.3, -HALF.y + 0.4), Vector3(HALF.x * 2.0 - 0.4, 2.6, 0.1), place.basis)


func _station_front() -> void:
	var place := Transform3D(Basis.IDENTITY, Vector3(-288, TOP, 295))
	_slab(place, Vector2(128, 8.0), 1)
	for i: int in 9:
		_lamp(place * Vector3((i - 4) * 14.0, kerb_high, -3.0))
	_bicycles(place * Transform3D(Basis.IDENTITY, Vector3(24.0, kerb_high, 1.0)), 9)
	_bicycles(place * Transform3D(Basis.IDENTITY, Vector3(-34.0, kerb_high, 1.0)), 8)
	StreetParts.poster_pillar(_things, place * Vector3(-18.0, kerb_high, -1.0))
	BuildingParts.add_box(_body, place * Vector3(-18.0, 1.8, -1.0), Vector3(1.2, 3.4, 1.2))


func _bicycles(place: Transform3D, count: int) -> void:
	for i: int in count:
		StreetParts.bicycle(_things, place * Transform3D(Basis.IDENTITY, Vector3(i * 0.62, 0, 0.1 * sin(i * 2.6))), StreetParts.PAINTS[(i * 3 + 1) % 5])
	_things.stick(place * Vector3(-0.3, 0.42, -0.62), place * Vector3(count * 0.62, 0.42, -0.62), 0.025, 0.025, 6, ModernParts.IRON)
	BuildingParts.add_box(_body, place * Vector3((count - 1) * 0.31, 0.5, 0), Vector3(count * 0.62, 1.0, 1.7), place.basis)


func _lamp(foot: Vector3) -> void:
	StreetParts.lamp(_things, foot, lamp_high)
	BuildingParts.add_box(_body, foot + Vector3.UP * 1.5, Vector3(0.2, 3.0, 0.2))


func _word(at: Vector3, turn: Basis, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.006
	label.outline_size = 0
	label.modulate = Color(0.94, 0.86, 0.62)
	label.shaded = true
	label.double_sided = false
	label.transform = Transform3D(turn, at)
	label.visibility_range_end = 90.0
	add_child(label)
