extends Node3D
## Stalls, barrels and a fountain on the squares; landing stages on
## the shore.

## Stalls: x, z, direction in degrees.
const STALLS: Array[Vector3] = [Vector3(-120, -101, 10), Vector3(-114, -103, 10), Vector3(-104, -103, -8), Vector3(-122, -90, 95), Vector3(-101, -90, -95),
	Vector3(-40, -83, 8), Vector3(-30, -84, 8), Vector3(-26, -76, -80), Vector3(8, -88, 5), Vector3(52, 88, 180), Vector3(60, 90, 180), Vector3(-108, 86, 180)]
## Things on the squares, away from the ways people walk: x, z, direction.
const CARTS: Array[Vector3] = [Vector3(-126, -96, 40), Vector3(-41, -76, 100), Vector3(66, 80, -30), Vector3(-97, 88, 20), Vector3(207, -187, 60)]
const HAY: Array[Vector2] = [Vector2(-125, -99.5), Vector2(-43, -79), Vector2(203, -180)]
const PILES: Array[Vector2] = [Vector2(-117, -104), Vector2(-107.5, -104.5), Vector2(-123.5, -93), Vector2(-99.5, -93.5), Vector2(-35.5, -85.5), Vector2(55.5, 91), Vector2(-111, 88), Vector2(12, -90), Vector2(209, -184)]
const WELLS: Array[Vector3] = [Vector3(216, -170, 25), Vector3(20, -88.5, 10)]
const FOUNTAINS: Array[Vector2] = [Vector2(-112, -94), Vector2(-34, -77), Vector2(-104, 80)]
## Landing stages: from x, z to x, z.
const STAGES: Array[Vector4] = [Vector4(68, 80, 74, 58), Vector4(66, -70, 68, -50), Vector4(-60, -50, -62, -38)]

## What stands where; another town brings its own lists.
var stalls: Array[Vector3] = STALLS
var carts: Array[Vector3] = CARTS
var hay: Array[Vector2] = HAY
var piles: Array[Vector2] = PILES
var wells: Array[Vector3] = WELLS
var fountains: Array[Vector2] = FOUNTAINS
var stages: Array[Vector4] = STAGES

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 24
	add_child(_body)
	for stall: Vector3 in stalls:
		_build_stall(_shape.on_ground(Vector2(stall.x, stall.y)), Basis(Vector3.UP, deg_to_rad(stall.z)))
	for at: Vector2 in fountains:
		_build_fountain(_shape.on_ground(at))
	for stage: Vector4 in stages:
		_build_stage(Vector2(stage.x, stage.y), Vector2(stage.z, stage.w))
	for cart: Vector3 in carts:
		var place := _place(Vector2(cart.x, cart.y), cart.z)
		StreetProps.handcart(_sketch, place, _rng)
		BuildingParts.add_box(_body, place.origin + Vector3.UP * 0.5, Vector3(1.1, 1.2, 1.5), place.basis)
	for at: Vector2 in hay:
		StreetProps.hay(_sketch, _place(at), _rng)
		BuildingParts.add_box(_body, _shape.on_ground(at, 0.4), Vector3(1.4, 1.0, 1.4))
	for at: Vector2 in piles:
		_build_pile(_place(at, _rng.randf() * 360.0))
	for spot: Vector3 in wells:
		var place := _place(Vector2(spot.x, spot.y), spot.z)
		StreetProps.well(_sketch, place, _rng, TownParts.STONE)
		BuildingParts.add_box(_body, place.origin + Vector3.UP * 0.6, Vector3(2.0, 1.6, 1.8), place.basis)
	BuildingParts.add_mesh(self, _sketch)


func _place(at: Vector2, degrees: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), _shape.on_ground(at))


## Goods that wait to be sold or carried home.
func _build_pile(place: Transform3D) -> void:
	StreetProps.crate(_sketch, place, _rng)
	StreetProps.crate(_sketch, place * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.05, 0.52, 0.02)), _rng)
	StreetProps.sacks(_sketch, place * Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.95, 0, 0.1)), _rng)
	StreetProps.basket(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(-0.1, 0, 0.65)), _rng)
	StreetProps.basket(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0.75)), _rng)
	BuildingParts.add_box(_body, place * Vector3(0.3, 0.5, 0.1), Vector3(1.5, 1.0, 0.8), place.basis)


## Table with goods under a sagging striped cloth.
func _build_stall(foot: Vector3, turn: Basis) -> void:
	const STRIPS: int = 7
	const WIDE: float = 3.0
	var wood: Color = BuildingParts.PLANK
	var place := Transform3D(turn, foot)
	for i: int in 4:
		_sketch.box(place * Vector3(0, 0.88, (i - 1.5) * 0.27), Vector3(2.6, 0.07, 0.26), BuildingParts.shade(wood, _rng), turn)
	for i: int in 9:
		_sketch.box(place * Vector3((i - 4) * 0.28, 0.45, 0.46), Vector3(0.265, 0.76, 0.04), BuildingParts.shade(wood, _rng, 0.2), turn)
	BuildingParts.add_box(_body, foot + turn * Vector3(0, 0.6, 0), Vector3(2.7, 1.6, 1.2), turn)
	for x: float in [-1.3, 1.3]:
		for z: float in [-0.8, 0.95]:
			_sketch.stick(place * Vector3(x, -0.3, z), place * Vector3(x, 2.62 if z < 0.0 else 2.12, z), 0.05, 0.04, 6, BuildingParts.OLD_LOG)
	var cloth: Color = BuildingParts.shade(TownGroundFloor.CLOTHS[_rng.randi() % TownGroundFloor.CLOTHS.size()], _rng, 0.1)
	var pale := Color(0.70, 0.56, 0.33, 0.35)
	var rows: Array[Vector2] = [Vector2(-1.0, 2.62), Vector2(-0.35, 2.36), Vector2(0.4, 2.17), Vector2(1.25, 2.06), Vector2(1.27, 1.80)]
	for i: int in STRIPS:
		var x0: float = (float(i) / STRIPS - 0.5) * WIDE
		var x1: float = (float(i + 1) / STRIPS - 0.5) * WIDE
		var tone: Color = cloth if i % 2 == 0 else pale
		for k: int in rows.size() - 1:
			var a: Vector3 = place * Vector3(x0, rows[k].y, rows[k].x)
			var b: Vector3 = place * Vector3(x1, rows[k].y, rows[k].x)
			var c: Vector3 = place * Vector3(x1, rows[k + 1].y, rows[k + 1].x)
			var d: Vector3 = place * Vector3(x0, rows[k + 1].y, rows[k + 1].x)
			_sketch.quad(a, b, c, d, tone)
			_sketch.quad(b, a, d, c, tone * Color(0.6, 0.6, 0.6, 1.0))
	var trade: ShopGoods.Trade = (_rng.randi() % ShopGoods.Trade.size()) as ShopGoods.Trade
	ShopGoods.lay_out(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(0, 0.92, 0.18)), 2.5, trade, _rng)
	ShopGoods.lay_out(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(0, 0.92, -0.30)), 2.3, trade, _rng)
	for i: int in 5:
		var top: Vector3 = place * Vector3((i - 2) * 0.5, 2.12, 0.92)
		_sketch.stick(top, top - Vector3.UP * 0.22, 0.008, 0.008, 3, BuildingParts.DARK)
		StreetProps.pot(_sketch, top - Vector3.UP * 0.42, _rng, 0.95)
	for i: int in _rng.randi_range(1, 3):
		var barrel: Transform3D = place * Transform3D(Basis.IDENTITY, Vector3(1.9 + i * 0.1, 0, -0.6 + i * 0.7))
		StreetProps.barrel(_sketch, barrel, _rng)
		BuildingParts.add_box(_body, barrel * Vector3(0, 0.4, 0), Vector3(0.52, 0.9, 0.52), turn)
	StreetProps.basket(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(-0.9, 0, 0.85)), _rng)
	StreetProps.basket(_sketch, place * Transform3D(Basis.IDENTITY, Vector3(-0.2, 0, 0.92)), _rng)


## Eight-sided basin with a column, water runs from four pipes.
func _build_fountain(foot: Vector3) -> void:
	TownParts.prism(_sketch, foot - Vector3.UP * 0.4, 1.95, 1.25, 8, TownParts.STONE * 1.15)
	TownParts.prism(_sketch, foot + Vector3.UP * 0.78, 2.05, 0.14, 8, TownParts.STONE * 1.3)
	for i: int in 8:
		var a := Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0))
		var b := Vector3(sin(TAU * (i + 1) / 8.0), 0, cos(TAU * (i + 1) / 8.0))
		_sketch.quad(foot + a * 1.7 + Vector3.UP * 0.92, foot + a * 2.05 + Vector3.UP * 0.92, foot + b * 2.05 + Vector3.UP * 0.92, foot + b * 1.7 + Vector3.UP * 0.92, TownParts.STONE * 1.3)
		_sketch.triangle(foot + Vector3.UP * 0.74, foot + b * 1.72 + Vector3.UP * 0.74, foot + a * 1.72 + Vector3.UP * 0.74, [Vector3.UP, Vector3.UP, Vector3.UP],
				[Color(0.05, 0.05, 0.02, 0.7), Color(0.05, 0.05, 0.02, 0.7), Color(0.05, 0.05, 0.02, 0.7)])
	_sketch.stick(foot, foot + Vector3.UP * 2.7, 0.30, 0.22, 8, TownParts.STONE * 1.2)
	# Carved head: a crown of small points around a slender spire.
	_sketch.stick(foot + Vector3.UP * 2.6, foot + Vector3.UP * 2.95, 0.26, 0.44, 8, TownParts.STONE * 1.25)
	_sketch.stick(foot + Vector3.UP * 2.95, foot + Vector3.UP * 3.1, 0.46, 0.46, 8, TownParts.STONE * 1.3)
	_sketch.stick(foot + Vector3.UP * 3.1, foot + Vector3.UP * 4.5, 0.24, 0.03, 8, TownParts.STONE * 1.25)
	for i: int in 8:
		var out: Vector3 = Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0)) * 0.36 + Vector3.UP * 3.1
		_sketch.stick(foot + out, foot + out + Vector3.UP * 0.55, 0.07, 0.01, 4, TownParts.STONE * 1.3)
	for i: int in 4:
		var out := Vector3(sin(TAU * i / 4.0), 0, cos(TAU * i / 4.0))
		_sketch.stick(foot + Vector3.UP * 1.65, foot + out * 0.62 + Vector3.UP * 1.6, 0.03, 0.03, 5, BuildingParts.DARK)
		_sketch.stick(foot + out * 0.62 + Vector3.UP * 1.6, foot + out * 0.85 + Vector3.UP * 0.74, 0.018, 0.03, 5, Color(0.34, 0.40, 0.42, 0.0))
	var basin := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 2.4
	basin.shape = shape
	basin.position = foot + Vector3.UP * 0.6
	_body.add_child(basin)


func _build_stage(from: Vector2, to: Vector2) -> void:
	var start: Vector3 = _shape.on_ground(from, 0.05)
	var end := Vector3(to.x, _shape.water_line() + 0.55, to.y)
	var turn := Basis.looking_at(end - start)
	var long: float = start.distance_to(end)
	var boards: int = int(long / 0.3)
	for i: int in boards:
		_sketch.box(start.lerp(end, (i + 0.5) / boards) - Vector3.UP * 0.05, Vector3(1.9, 0.07, long / boards - 0.02), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.25), turn)
	BuildingParts.add_box(_body, (start + end) * 0.5 - Vector3.UP * 0.13, Vector3(1.9, 0.25, long), turn)
	# From the ground onto the boards, at the end and from both sides.
	var out: Vector3 = (start - end).normalized()
	for way: Array in [[start, out, 1.9], [start - out * 2.5 + turn.x * 0.95, turn.x, 5.0], [start - out * 2.5 - turn.x * 0.95, -turn.x, 5.0]]:
		var ramp: Array = CoveredBridge.ramp_down(way[0], way[1], way[2])
		BuildingParts.add_box(_body, (ramp[0] as Transform3D).origin, ramp[1], (ramp[0] as Transform3D).basis)
	for i: int in range(1, int(long / 3.0) + 1):
		var at: Vector3 = start.lerp(end, minf(i * 3.0 / long, 1.0))
		for side: float in [-0.9, 0.9]:
			var p: Vector3 = at + turn.x * side
			_sketch.stick(Vector3(p.x, _shape.height_at(p.x, p.z) - 0.5, p.z), p + Vector3.UP * 0.5, 0.11, 0.10, 7, BuildingParts.shade(BuildingParts.OLD_LOG * 0.8, _rng))
