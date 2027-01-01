extends Node3D
## The way in for the watch: a passage of boards on piles from the chapel bridge
## to the water tower, under a roof that grows out of the roof of the bridge,
## and a lower shed that leans against it, as on the woodcut of 1507.

@export var width: float = 3.0
## Height of the walkway of the bridge over the water.
@export var deck: float = 2.7
@export var shed := Vector2(2.7, 4.2)
@export var bridge_width: float = 3.2

## The passage reaches the stone of the tower here, from its middle.
const TOWER_WALL: float = 5.65
const EAVES_OUT: float = 0.45

var _sketch := MeshSketch.new()
var _rng := RandomNumberGenerator.new()
var _place: Transform3D
var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1507
	var tower: Vector2 = Plan1478.site("wasserturm")
	var line: PackedVector2Array = Plan1478.bridge("kapellbruecke")
	var near := Vector2.INF
	for i: int in line.size() - 1:
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(tower, line[i], line[i + 1])
		if spot.distance_to(tower) < near.distance_to(tower):
			near = spot
	var way: Vector2 = (tower - near).normalized()
	var water: float = _shape.water_line()
	# Local z runs from the middle of the bridge to the tower.
	_place = Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), Vector3(near.x, water + deck, near.y))
	_sketch.begin_house(water, 0.6)
	var body := StaticBody3D.new()
	add_child(body)
	var from: float = bridge_width * 0.5 + 0.12
	var to: float = near.distance_to(tower) - TOWER_WALL
	var steep: float = TrestleBridge.STEEP
	# A hand lower than the ridge of the bridge, so that its roof runs into the other.
	var ridge: float = TrestleBridge.ROOF_FOOT + bridge_width * 0.5 * steep - 0.22
	var plate: float = ridge - width * 0.5 * steep
	_room(Vector2(-width, width) * 0.5, Vector2(from, to), Vector2(plate, plate))
	for side: float in [-1.0, 1.0]:
		var out: float = width * 0.5 + EAVES_OUT
		var low: float = ridge - out * steep
		# So far from the middle of the bridge its roof is as high as this one.
		var meets := Vector2(maxf((0.22 + out * steep) / steep - 0.05, 0.0), 0.2)
		_roof(Vector3(side * out, low, meets.x), Vector3(side * out, low, to + 0.1), Vector3(0, ridge, to + 0.1), Vector3(0, ridge, meets.y))
	BuildingParts.add_box(body, _place * Vector3(0, (plate - 0.9) * 0.5, (from + to) * 0.5), Vector3(width, plate + 0.9, to - from), _place.basis)
	# The lower shed.
	var x: float = width * 0.5
	var start: float = to - shed.y
	_room(Vector2(x, x + shed.x), Vector2(start, to), Vector2(2.15, 1.25))
	_roof(Vector3(x + shed.x + 0.4, 1.12, start - 0.25), Vector3(x + shed.x + 0.4, 1.12, to + 0.1), Vector3(x - 0.05, 2.22, to + 0.1), Vector3(x - 0.05, 2.22, start - 0.25))
	BuildingParts.add_box(body, _place * Vector3(x + shed.x * 0.5, 0.17, (start + to) * 0.5), Vector3(shed.x, 2.16, shed.y), _place.basis)
	_piles(-x + 0.25, x + shed.x - 0.25, start, to)
	RoofSolid.add(body, _sketch)
	BuildingParts.add_mesh(self, _sketch)


## Walls of upright boards between x.x and x.y, z.x and z.y. high = of the walls at both x.
func _room(x: Vector2, z: Vector2, high: Vector2) -> void:
	for end: float in [z.x, z.y]:
		_boards(Vector3(x.x, 0, end), Vector3(x.y, 0, end), high)
	_boards(Vector3(x.x, 0, z.x), Vector3(x.x, 0, z.y), Vector2(high.x, high.x))
	_boards(Vector3(x.y, 0, z.x), Vector3(x.y, 0, z.y), Vector2(high.y, high.y))
	_sketch.set_gloom(0.4)
	_sketch.box(_place * Vector3((x.x + x.y) * 0.5, -0.24, (z.x + z.y) * 0.5), Vector3(x.y - x.x + 0.35, 0.30, z.y - z.x + 0.1), TrestleBridge.HEAVY, _place.basis)
	for corner: Vector2 in [Vector2(x.x, z.x), Vector2(x.y, z.x), Vector2(x.x, z.y), Vector2(x.y, z.y)]:
		var up: float = high.x if corner.x == x.x else high.y
		_sketch.set_gloom(0.15)
		_sketch.box(_place * Vector3(corner.x, up * 0.5, corner.y), Vector3(0.20, up, 0.20), TrestleBridge.HEAVY * 1.2, _place.basis)


func _boards(a: Vector3, b: Vector3, high: Vector2) -> void:
	var count: int = maxi(roundi(a.distance_to(b) / 0.29), 1)
	var way: Vector3 = _place.basis * (b - a).normalized()
	var turn := Basis(way, Vector3.UP, way.cross(Vector3.UP))
	for i: int in count:
		var t: float = (i + 0.5) / count
		var top: float = lerpf(high.x, high.y, t)
		var low: float = _rng.randf_range(-0.46, -0.34)
		_sketch.set_gloom(0.0, 0.55, _place.origin.y + top - 0.9, _place.origin.y + top)
		_sketch.box(_place * (a.lerp(b, t) + Vector3.UP * (top + low) * 0.5), Vector3(a.distance_to(b) / count - 0.014, top - low, 0.06), BuildingParts.shade(TrestleBridge.OLD_WOOD, _rng, 0.22), turn)


## a, b = eaves, c, d = ridge above b and a, all in the space of the passage.
func _roof(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var p: Array[Vector3] = [_place * a, _place * b, _place * c, _place * d]
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	n *= signf(n.y)
	var ns: Array[Vector3] = [n, n, n]
	const PARTS: int = 3
	for i: int in PARTS:
		var q: Array[Vector3] = [p[0].lerp(p[1], i / float(PARTS)), p[0].lerp(p[1], (i + 1) / float(PARTS)), p[3].lerp(p[2], (i + 1) / float(PARTS)), p[3].lerp(p[2], i / float(PARTS))]
		var t: Array[Color] = []
		for at: Vector3 in q:
			t.append(TrestleBridge._shingles_at(at))
		_sketch.set_gloom(0.0)
		TrestleBridge._facing(_sketch, q[0], q[1], q[2], ns, [t[0], t[1], t[2]] as Array[Color])
		TrestleBridge._facing(_sketch, q[0], q[2], q[3], ns, [t[0], t[2], t[3]] as Array[Color])
	var down: Vector3 = n * -0.13
	var dark: Color = TrestleBridge.HEAVY
	_sketch.set_gloom(0.6)
	TrestleBridge._facing(_sketch, p[0] + down, p[1] + down, p[2] + down, [-n, -n, -n] as Array[Vector3], [dark, dark, dark] as Array[Color])
	TrestleBridge._facing(_sketch, p[0] + down, p[2] + down, p[3] + down, [-n, -n, -n] as Array[Vector3], [dark, dark, dark] as Array[Color])
	_sketch.set_gloom(0.3)
	TrestleBridge._beam(_sketch, p[0] + down * 0.5, p[1] + down * 0.5, Vector2(0.05, 0.13), dark)
	TrestleBridge._beam(_sketch, p[0] + down * 0.5, p[3] + down * 0.5, Vector2(0.05, 0.13), dark)
	var fall: Vector3 = (p[0] - p[3]).slide((p[1] - p[0]).normalized()).normalized()
	var along: Vector3 = (p[1] - p[0]).normalized()
	var count: int = roundi(p[0].distance_to(p[1]) / 0.26)
	_sketch.set_gloom(0.0)
	for i: int in count:
		var at: Vector3 = p[0].lerp(p[1], (i + 0.5) / count)
		_sketch.box(at + fall * _rng.randf_range(-0.12, 0.0) + n * 0.015, Vector3(0.245, 0.035, 0.36), Color(BuildingParts.shade(TrestleBridge._shingles_at(at) * 0.8, _rng, 0.2), 0.0), Basis(along, n, along.cross(n)))


func _piles(left: float, right: float, from: float, to: float) -> void:
	var water: float = _shape.water_line()
	for x: float in [left, (left + right) * 0.5, right]:
		for z: float in [from + 0.3, to - 0.5]:
			var top: Vector3 = _place * Vector3(x, -0.3, z)
			var foot := Vector3(top.x + _rng.randf_range(-0.2, 0.2), _shape.height_at(top.x, top.z) - 0.6, top.z + _rng.randf_range(-0.2, 0.2))
			var wet: Vector3 = foot.lerp(top, inverse_lerp(foot.y, top.y, water + 0.4))
			_sketch.set_gloom(0.0)
			_sketch.stick(foot, wet, 0.22, 0.20, 7, TrestleBridge.WET)
			_sketch.set_gloom(0.1, 0.7, water + 0.4, top.y)
			_sketch.stick(wet, top, 0.20, 0.18, 7, BuildingParts.shade(TrestleBridge.HEAVY, _rng))
