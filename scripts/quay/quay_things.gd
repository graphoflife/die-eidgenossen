extends Node3D
## Furniture of the promenade that every year shares: benches that look at the
## lake, lamps, flower beds, the music pavilion, and what closes the streets and
## both ends. Which lamps: `lamps` of the year in data/lucerne_quay.json.

@export var bench_gap: float = 16.8     ## metres, two trees apart
@export var lamp_gap: float = 33.6
@export var bed_gap: float = 50.4
@export var reach: float = 190.0
@export var lamp_high: float = 4.2
@export var pavilion_radius: float = 5.2

const HEDGE_GREEN := Color(0.052, 0.115, 0.026, 0.9)
const EARTH := Color(0.085, 0.055, 0.034, 0.9)
const BLOSSOMS: Array[Color] = [Color(0.72, 0.045, 0.030, 0.3), Color(0.85, 0.47, 0.030, 0.3), Color(0.75, 0.68, 0.60, 0.3), Color(0.46, 0.09, 0.32, 0.3)]

var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _last: float = QuayPlan.along_at(QuayPlan.LAST_X)


func _ready() -> void:
	_rng.seed = 1860
	add_child(_body)
	var pavilion: float = QuayPlan.PLAN.data.pavilion
	const PART: float = 100.8
	for part: int in ceili(_last / PART):
		var near := MeshSketch.new()
		var from: float = part * PART
		var middle: Vector2 = QuayPlan.spot(from + PART * 0.5, 0.0)
		var origin := Vector3(middle.x, 0, middle.y)
		for i: int in int(PART / bench_gap):
			var along: float = from + (i + 0.25) * bench_gap
			if along < _last - 6.0 and along > 32.0 and absf(along - pavilion) > 14.0:
				_bench(near, origin, along)
		for i: int in int(PART / lamp_gap):
			var along: float = from + (i + 0.5) * lamp_gap
			if along < _last - 4.0 and absf(along - pavilion) > 8.0:
				_lamp(near, origin, along)
		for i: int in int(PART / bed_gap):
			var along: float = from + (i + 0.62) * bed_gap
			if along < _last - 8.0 and along > 40.0 and absf(along - pavilion) > 18.0:
				_bed(near, origin, along)
		ModernParts.add_mesh(self, near, origin, reach)
	_pavilion(pavilion)
	_ends()


func _place(along: float, inland: float, turned: float = 0.0) -> Transform3D:
	var spot: Vector2 = QuayPlan.spot(along, inland)
	return Transform3D(Basis(Vector3.UP, QuayPlan.turn(along) + turned), Vector3(spot.x, QuayShape.QUAY + 0.05, spot.y))


func _solid(place: Transform3D, middle: Vector3, size: Vector3) -> void:
	BuildingParts.add_box(_body, place * middle, size, place.basis)


## Between the trees of the row at the water, with the view of the lake.
func _bench(sketch: MeshSketch, origin: Vector3, along: float) -> void:
	var place: Transform3D = _place(along, 4.3)
	var at := Transform3D(place.basis, place.origin - origin)
	StreetParts.bench(sketch, at)
	_solid(place, Vector3(0, 0.22, -0.02), Vector3(1.9, 0.46, 0.5))
	_solid(place, Vector3(0, 0.6, -0.28), Vector3(1.9, 0.8, 0.12))


func _lamp(sketch: MeshSketch, origin: Vector3, along: float) -> void:
	var place: Transform3D = _place(along, 12.0)
	StreetParts.lamp(sketch, place.origin - origin, lamp_high)
	_solid(place, Vector3(0, 1.5, 0), Vector3(0.2, 3.0, 0.2))


## Round bed with a rim of stone; red in the middle, light at the edge.
func _bed(sketch: MeshSketch, origin: Vector3, along: float) -> void:
	const RADIUS := Vector2(2.6, 0.95)
	var place: Transform3D = _place(along, 6.6)
	var at := Transform3D(place.basis, place.origin - origin)
	sketch.box(at * Vector3(0, 0.06, 0), Vector3(RADIUS.x * 2.0, 0.24, RADIUS.y * 2.0), ModernParts.GRANITE * Color(1.3, 1.3, 1.2), at.basis)
	sketch.box(at * Vector3(0, 0.12, 0), Vector3(RADIUS.x * 2.0 - 0.3, 0.2, RADIUS.y * 2.0 - 0.3), EARTH, at.basis)
	for i: int in 90:
		var spot := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		var edge: bool = maxf(absf(spot.x), absf(spot.y)) > 0.66
		var tall: float = 0.20 if edge else 0.34
		var foot: Vector3 = at * Vector3(spot.x * (RADIUS.x - 0.25), 0.2, spot.y * (RADIUS.y - 0.25))
		sketch.stick(foot, foot + Vector3.UP * tall, 0.10, 0.03, 4, HEDGE_GREEN)
		if Season.current != &"winter":
			sketch.box(foot + Vector3.UP * (tall + 0.03), Vector3(0.13, 0.07, 0.13), BLOSSOMS[2 if edge and i % 3 else (1 if edge else i % 2 * 3)], Basis(Vector3.UP, i * 1.3))
	_solid(place, Vector3(0, 0.12, 0), Vector3(RADIUS.x * 2.0, 0.3, RADIUS.y * 2.0))


## Eight thin columns under a wide roof, open on all sides.
func _pavilion(along: float) -> void:
	var sketch := MeshSketch.new()
	var place: Transform3D = _place(along, 7.0)
	var r: float = pavilion_radius
	var up := Vector3.UP
	TownParts.prism(sketch, -up * 0.3, r + 0.4, 0.9, 8, ModernParts.STONE)
	for i: int in 8:
		var a := Basis(up, TAU * i / 8.0) * Vector3.BACK
		var b := Basis(up, TAU * (i + 1) / 8.0) * Vector3.BACK
		var floor_up: Vector3 = up * 0.6
		sketch.triangle(floor_up, a * (r + 0.4) + floor_up, b * (r + 0.4) + floor_up, [up, up, up], [ModernParts.SLABS, ModernParts.SLABS, ModernParts.SLABS])
		sketch.stick(a * r + floor_up, a * r + up * 4.4, 0.11, 0.09, 8, ModernParts.WHITE)
		sketch.box((a + b) * r * 0.5 + up * 4.5, Vector3(a.distance_to(b) * r + 0.1, 0.4, 0.16), ModernParts.WHITE, Basis(up, TAU * (i + 0.5) / 8.0))
		if i % 8 != 0:
			sketch.box((a + b) * r * 0.5 + up * 1.4, Vector3(a.distance_to(b) * r, 0.05, 0.05), ModernParts.IRON, Basis(up, TAU * (i + 0.5) / 8.0))
	var roof: Array[Vector2] = [Vector2(r + 1.1, 4.6), Vector2(r * 0.62, 5.9), Vector2(r * 0.42, 7.1), Vector2(0.12, 8.0)]
	for k: int in roof.size() - 1:
		for i: int in 8:
			var a := Basis(up, TAU * i / 8.0) * Vector3.BACK
			var b := Basis(up, TAU * (i + 1) / 8.0) * Vector3.BACK
			sketch.quad(a * roof[k].x + up * roof[k].y, a * roof[k + 1].x + up * roof[k + 1].y, b * roof[k + 1].x + up * roof[k + 1].y, b * roof[k].x + up * roof[k].y, ModernParts.COPPER)
			if k == 0:
				sketch.triangle(a * roof[0].x + up * 4.6, b * roof[0].x + up * 4.6, up * 5.0, [-up, -up, -up], [ModernParts.WHITE, ModernParts.WHITE, ModernParts.WHITE])
	var stand: MeshInstance3D = ModernParts.add_mesh(self, sketch, place.origin)
	stand.basis = place.basis
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = r + 0.3
	floor_shape.height = 1.2
	var solid := CollisionShape3D.new()
	solid.shape = floor_shape
	solid.position = place.origin
	_body.add_child(solid)
	for i: int in 8:
		var a: Vector3 = place * (Basis(up, TAU * i / 8.0) * Vector3.BACK * r)
		BuildingParts.add_box(_body, a + up * 2.4, Vector3(0.24, 3.8, 0.24))


## Hedges and gates between the houses, a barrier in each street, garden gates at
## both ends: beyond is only an outline of the town.
func _ends() -> void:
	var sketch := MeshSketch.new()
	var fronts: Array = QuayPlan.PLAN.data.fronts
	var streets: Array = QuayPlan.PLAN.data.streets
	for i: int in fronts.size() - 1:
		var from: float = float(fronts[i][0]) + float(fronts[i][1])
		var to: float = float(fronts[i + 1][0])
		var is_street: bool = streets.any(func(street: Array) -> bool: return float(street[0]) < to and float(street[1]) > from)
		if to - from < 0.6:
			continue
		if is_street:
			_barrier(sketch, from, to, 40.0)
		else:
			_hedge(sketch, from, to, 30.6)
	_gate(sketch, _place(_last, 15.2, PI * 0.5), 30.0)
	_gate(sketch, Transform3D(Basis(Vector3.UP, PI * 0.5 - 0.40), Vector3(-584, QuayShape.QUAY + 0.05, 142)), 17.0)
	_gate(sketch, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-584, QuayShape.QUAY + 0.05, 270)), 22.0)
	ModernParts.add_mesh(self, sketch)


func _hedge(sketch: MeshSketch, from: float, to: float, inland: float) -> void:
	var parts: int = maxi(ceili((to - from) / 6.0), 1)
	for i: int in parts:
		var place: Transform3D = _place(lerpf(from, to, (i + 0.5) / parts), inland)
		var wide: float = (to - from) / parts + 0.3
		sketch.box(place * Vector3(0, 0.35, 0.5), Vector3(wide, 0.9, 0.4), ModernParts.STONE, place.basis)
		sketch.box(place * Vector3(0, 1.3, 0), Vector3(wide, 2.7, 1.0), HEDGE_GREEN, place.basis)
		_solid(place, Vector3(0, 2.0, 0.1), Vector3(wide, 5.0, 1.4))


## Boards on trestles, red and white: the street is being mended.
func _barrier(sketch: MeshSketch, from: float, to: float, inland: float) -> void:
	var middle: Transform3D = _place((from + to) * 0.5, inland)
	var wide: float = to - from + 2.0
	var parts: int = int(wide / 1.1)
	for i: int in parts:
		var x: float = ((i + 0.5) / parts - 0.5) * wide
		for high: float in [0.62, 1.05]:
			sketch.box(middle * Vector3(x, high, 0), Vector3(wide / parts, 0.24, 0.05), Color(0.62, 0.07, 0.04, 0.3) if i % 2 == 0 else ModernParts.WHITE, middle.basis)
		if i % 3 == 0:
			sketch.box(middle * Vector3(x, 0.55, 0.0), Vector3(0.09, 1.2, 0.5), Color(0.33, 0.21, 0.10, 0.3), middle.basis)
	for i: int in 70:
		var layer: int = 0 if i < 30 else (1 if i < 60 else 2)
		sketch.box(middle * Vector3(_rng.randf_range(-3.4, 3.4) * (1.0 - layer * 0.25), 0.1 + layer * 0.22, -2.6 + _rng.randf_range(-0.9, 0.9) * (1.0 - layer * 0.25)), Vector3(0.3, 0.22, 0.24), ModernParts.GRANITE, middle.basis * Basis(Vector3.UP, _rng.randf()))
	_solid(middle, Vector3(0, 2.0, 0), Vector3(wide, 5.0, 0.3))


## Iron garden gate between two posts of stone, with hedges to both sides. Local x runs along it.
func _gate(sketch: MeshSketch, place: Transform3D, wide: float) -> void:
	for side: float in [-1.0, 1.0]:
		sketch.box(place * Vector3(side * 2.1, 1.3, 0), Vector3(0.7, 3.0, 0.7), ModernParts.STONE * Color(1.3, 1.28, 1.2), place.basis)
		sketch.box(place * Vector3(side * (wide * 0.25 + 1.2), 1.3, 0), Vector3(wide * 0.5 - 2.4, 2.8, 1.0), HEDGE_GREEN, place.basis)
	for i: int in 18:
		var foot: Vector3 = place * Vector3((i / 17.0 - 0.5) * 3.5, 0.1, 0)
		sketch.stick(foot, foot + Vector3.UP * (2.0 + 0.4 * sin(i / 17.0 * PI)), 0.022, 0.012, 5, ModernParts.IRON)
	for high: float in [0.35, 1.8]:
		sketch.box(place * Vector3(0, high, 0), Vector3(3.6, 0.06, 0.05), ModernParts.IRON, place.basis)
	_solid(place, Vector3(0, 2.0, 0), Vector3(wide, 5.0, 1.0))
