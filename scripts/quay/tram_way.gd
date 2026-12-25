extends Node3D
## Two pairs of rails in a strip of setts, with wire and poles, from the station
## over the bridge to Luzernerhof. That trams ran there in 1950 is documented,
## the exact course is not (docs/LUCERNE_1950.md). Only for years with `tram`.

@export var gauge: float = 1.0          ## metres, documented
@export var apart: float = 3.0          ## between the middles of the two tracks
@export var wire_high: float = 5.7
@export var pole_gap: float = 32.0

const POLE := Color(0.060, 0.090, 0.075, 0.3)


func _ready() -> void:
	if not QuayPlan.of_year(TerrainShape.place).get("tram", false):
		return
	var line: PackedVector2Array = QuayPlan.tram_line()
	var ground := MeshSketch.new()
	var wires := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var next_pole: float = 8.0
	var walked: float = 0.0
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var side_a: Vector2 = _aside(line, i)
		var side_b: Vector2 = _aside(line, i + 1)
		_band(ground, a, b, side_a, side_b, -apart * 0.5 - 1.15, apart * 0.5 + 1.15, 0.012, ModernParts.SETTS)
		for track: float in [-0.5, 0.5]:
			for rail: float in [-0.5, 0.5]:
				var off: float = track * apart + rail * gauge
				_band(ground, a, b, side_a, side_b, off - 0.032, off + 0.032, 0.024, ModernParts.STEEL)
				_band(ground, a, b, side_a, side_b, off + 0.032, off + 0.062, 0.020, Color(0.015, 0.015, 0.015, 0.3))
			var over := Vector3.UP * wire_high
			wires.stick(_floor(a + side_a * track * apart) + over, _floor(b + side_b * track * apart) + over, 0.011, 0.011, 3, POLE)
		walked += a.distance_to(b)
		if walked > next_pole:
			next_pole += pole_gap
			_pole(wires, body, b, side_b)
	ModernParts.add_mesh(self, ground, Vector3.ZERO, 0.0, false)
	ModernParts.add_mesh(self, wires, Vector3.ZERO, 240.0)


static func _aside(line: PackedVector2Array, i: int) -> Vector2:
	var way: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
	return Vector2(-way.y, way.x)


## A little above square, road or bridge.
static func _floor(at: Vector2) -> Vector3:
	var bridge: PackedVector2Array = QuayPlan.seebruecke()
	var way: Vector2 = bridge[1] - bridge[0]
	var share: float = (at - bridge[0]).dot(way) / way.length_squared()
	return Vector3(at.x, QuayPlan.bridge_level(share) if share > 0.0 and share < 1.0 else QuayShape.QUAY + 0.08, at.y)


func _band(sketch: MeshSketch, a: Vector2, b: Vector2, side_a: Vector2, side_b: Vector2, from: float, to: float, up: float, color: Color) -> void:
	var lift := Vector3.UP * up
	sketch.quad(_floor(a + side_a * to) + lift, _floor(a + side_a * from) + lift, _floor(b + side_b * from) + lift, _floor(b + side_b * to) + lift, color)


## A pole of iron at the kerb, an arm over both tracks.
func _pole(sketch: MeshSketch, body: StaticBody3D, at: Vector2, side: Vector2) -> void:
	# On the bridge and the square further out than on the road; always on the side of the water.
	var out: float = 7.3
	var share_line: PackedVector2Array = QuayPlan.seebruecke()
	if at.distance_to(Geometry2D.get_closest_point_to_segment(at, share_line[0], share_line[1])) > 1.0:
		out = 5.9
	var to_water: float = 1.0 if side.dot(Vector2(0.4, 1.0)) > 0.0 else -1.0
	var foot: Vector3 = _floor(at + side * to_water * out)
	sketch.stick(foot, foot + Vector3.UP * 1.1, 0.13, 0.10, 8, POLE)
	sketch.stick(foot + Vector3.UP * 1.1, foot + Vector3.UP * (wire_high + 0.9), 0.085, 0.06, 8, POLE)
	sketch.stick(foot + Vector3.UP * (wire_high + 0.9), foot + Vector3.UP * (wire_high + 1.2), 0.09, 0.01, 8, POLE)
	var tip: Vector3 = _floor(at - side * to_water * apart * 0.6) + Vector3.UP * (wire_high + 0.12)
	sketch.stick(foot + Vector3.UP * (wire_high + 0.12), tip, 0.035, 0.025, 6, POLE)
	sketch.stick(foot + Vector3.UP * (wire_high + 0.85), foot.lerp(tip, 0.6) * Vector3(1, 0, 1) + Vector3.UP * (tip.y), 0.012, 0.012, 4, POLE)
	BuildingParts.add_box(body, foot + Vector3.UP * 1.5, Vector3(0.24, 3.0, 0.24))
