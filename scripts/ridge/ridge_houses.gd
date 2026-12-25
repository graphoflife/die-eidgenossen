class_name RidgeHouses
extends RefCounted
## Alp hut on Furggeli, mountain inn on the Fronalpstock with its terrace, and
## the top stations of two chairlifts with their cables. All forms are guessed.

const PLASTER := Color(0.620, 0.590, 0.530, 1.0)
const BOARDS := Color(0.235, 0.140, 0.075, 0.0)
const CONCRETE := Color(0.400, 0.395, 0.380, 1.0)
const SHEET_ROOF := Color(0.150, 0.155, 0.160, 0.305)
## Down to the valley of Stoos: [top, where the cable leads, metres of it that are built].
const LIFTS: Array[Array] = [[RidgeShape.LIFT_EAST, Vector2(520, -560), 900.0], [Vector2(-1370, -768), Vector2(-250, -1250), 900.0]]
const PYLON_GAP: float = 120.0
const PYLON_HIGH: float = 10.0
const CHAIR_GAP: float = 40.0

var _things: SiteBuilder
var _shape: TerrainShape = TerrainShape.shared()


func _init(things: SiteBuilder) -> void:
	_things = things


func build() -> void:
	_hut()
	_inn()
	for lift: Array in LIFTS:
		_lift(lift[0], lift[1], lift[2])


func _hut() -> void:
	var hut := LogHouse.new()
	hut.size = Vector2(6.4, 8.0)
	hut.wood = BuildingParts.OLD_LOG
	hut.wall_height = 2.5
	hut.roof_rise = 1.6
	hut.base_height = 0.6
	hut.dressed = false
	hut.build_seed = 1732
	hut.openings.assign([{side = LogHouse.Wall.FRONT, at = 0.0, width = 1.0, bottom = 0.0, height = 1.9, kind = "door"}])
	hut.position = _shape.on_ground(RidgeShape.HUT)
	hut.rotation_degrees.y = 200.0
	_things.add_child(hut)


## Two floors, a low roof, a row of windows towards the lake, a terrace.
func _inn() -> void:
	var site: SiteSketch = _things.at(RidgeShape.INN)
	var foot: Vector3 = _shape.on_ground(RidgeShape.INN)
	var turn := Basis(Vector3.UP, deg_to_rad(-62.0))
	var put := func(spot: Vector3, size: Vector3, color: Color) -> void: site.block(foot + turn * spot, size, color, turn)
	put.call(Vector3(0, 1.2, 0), Vector3(20, 3.6, 10), PLASTER)
	put.call(Vector3(0, 4.3, 0), Vector3(20.2, 2.6, 10.2), BOARDS)
	site.solid(foot + turn * Vector3(0, 2.8, 0), Vector3(20.2, 6.4, 10.2), turn)
	var corner := func(x: float, y: float, z: float) -> Vector3: return foot + turn * Vector3(x, y, z)
	for side: float in [-1.0, 1.0]:
		site.quad(corner.call(-11, 7.5, 0), corner.call(11, 7.5, 0), corner.call(11, 5.3, 6.4 * side), corner.call(-11, 5.3, 6.4 * side), turn * Vector3(0, 1, 0.3 * side), SHEET_ROOF)
		site.quad(corner.call(-11, 7.42, 0), corner.call(11, 7.42, 0), corner.call(11, 5.18, 6.4 * side), corner.call(-11, 5.18, 6.4 * side), turn * Vector3(0, -1, -0.3 * side), BOARDS)
		site.gable(corner.call(10.1 * side, 5.6, -5.1), corner.call(10.1 * side, 5.6, 5.1), corner.call(10.1 * side, 7.35, 0), turn * Vector3(side, 0, 0), BOARDS)
		for k: int in 7:
			for floor_y: float in [1.7, 4.4]:
				site.pane(corner.call(-8.4 + k * 2.8, floor_y, (5.0 if floor_y < 3.0 else 5.1) * side + 0.03 * side), Vector2(1.7, 1.3), turn if side > 0.0 else turn * Basis(Vector3.UP, PI))
	# The terrace looks to the south-west, over the lake.
	put.call(Vector3(0, 0.05, 8.6), Vector3(20, 0.5, 7.2), CONCRETE)
	site.solid(foot + turn * Vector3(0, 0.05, 8.6), Vector3(20, 0.5, 7.2), turn)
	for k: int in 11:
		site.post(corner.call(-10 + k * 2.0, 0.3, 12.1), corner.call(-10 + k * 2.0, 1.35, 12.1), 0.025, TodayProps.STEEL)
	for high: float in [0.65, 1.0, 1.35]:
		site.post(corner.call(-10, high, 12.1), corner.call(10, high, 12.1), 0.018, TodayProps.STEEL)
	for k: int in 4:
		TodayProps.picnic_table(site, corner.call(-7.5 + k * 5.0, 0.3, 8.8), deg_to_rad(-62.0))


func _lift(top: Vector2, valley: Vector2, long: float) -> void:
	var down: Vector2 = (valley - top).normalized()
	var across := Vector3(-down.y, 0, down.x)
	var turn := Basis(Vector3.UP, atan2(down.x, down.y))
	var foot: Vector3 = _shape.on_ground(top)
	var site: SiteSketch = _things.at(top)
	# The wheel under its roof, a small cabin for the one who watches.
	site.block(foot + Vector3.UP * 3.4, Vector3(4.6, 0.9, 7.0), SHEET_ROOF, turn)
	for side: float in [-1.0, 1.0]:
		site.block(foot + turn * Vector3(0, 1.4, 2.0 * side), Vector3(0.5, 3.4, 0.6), TodayProps.STEEL, turn)
	site.solid(foot + Vector3.UP * 1.5, Vector3(0.6, 3.0, 4.8), turn)
	site.block(foot + turn * Vector3(4.2, 1.1, -1.5), Vector3(2.2, 2.8, 2.6), BOARDS, turn)
	site.solid(foot + turn * Vector3(4.2, 1.1, -1.5), Vector3(2.2, 2.8, 2.6), turn)
	site.pane(foot + turn * Vector3(4.2, 1.6, -0.17), Vector2(1.5, 0.9), turn, 0.0)
	var from: Vector3 = foot + Vector3.UP * 3.0
	var walked: float = 0.0
	while walked < long:
		walked += PYLON_GAP
		var spot: Vector2 = top + down * walked
		var ground: Vector3 = _shape.on_ground(spot)
		var head: Vector3 = ground + Vector3.UP * PYLON_HIGH
		var there: SiteSketch = _things.at(spot)
		there.base.stick(ground - Vector3.UP - there.origin, head - there.origin, 0.36, 0.24, 8, TodayProps.STEEL_LIGHT)
		there.base.box(head - there.origin, Vector3(5.6, 0.28, 0.4), TodayProps.STEEL_LIGHT, turn)
		there.solid(ground + Vector3.UP * 1.5, Vector3(0.7, 3.0, 0.7), turn)
		for side: float in [-1.0, 1.0]:
			_cable(from + across * 2.3 * side, head + across * 2.3 * side, turn)
		from = head


func _cable(from: Vector3, to: Vector3, turn: Basis) -> void:
	const PIECES: int = 6
	var sag: float = from.distance_to(to) * 0.018
	var point := func(k: float) -> Vector3: return from.lerp(to, k / PIECES) - Vector3.UP * sag * 4.0 * (k / PIECES) * (1.0 - k / PIECES)
	for k: int in PIECES:
		var a: Vector3 = point.call(k)
		var site: SiteSketch = _things.at(Vector2(a.x, a.z))
		site.base.stick(a - site.origin, (point.call(k + 1) as Vector3) - site.origin, 0.022, 0.022, 4, TodayProps.STEEL)
		if k % 2 == 1:
			_chair(site, a, turn)


func _chair(site: SiteSketch, at: Vector3, turn: Basis) -> void:
	site.base.stick(at - site.origin, at + Vector3.DOWN * 2.2 - site.origin, 0.03, 0.03, 4, TodayProps.STEEL)
	site.block(at + Vector3.DOWN * 2.35, Vector3(2.0, 0.08, 0.5), TodayProps.STEEL, turn)
	site.block(at + turn * Vector3(0, -2.0, -0.25), Vector3(2.0, 0.6, 0.06), TodayProps.STEEL, turn)
