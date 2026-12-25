extends Node3D
## The wide road bridge over the outlet of the lake: Schwanenplatz to the station.
## Low arches of stone; breadth, number of piers, railing and lamps are guesses.

@export var arches: int = 5
@export var bay: float = 6.0
@export var lamp_high: float = 4.6
@export var railing_reach: float = 260.0

## In front of the deck, or both fight for the same place.
const FACE: float = 0.06
const DECK: float = 0.7

var _stone := MeshSketch.new()
var _iron := MeshSketch.new()
var _body := StaticBody3D.new()
var _line: PackedVector2Array = QuayPlan.seebruecke()


func _ready() -> void:
	add_child(_body)
	var bays: int = roundi(_line[0].distance_to(_line[1]) / bay)
	for i: int in bays:
		_bay(i, float(i) / bays, float(i + 1) / bays)
	for k: int in range(1, arches):
		var foot: Vector3 = _level(float(k) / arches)
		var turn := Basis.looking_at(_level(1.0) - _level(0.0))
		var pier := Vector3(foot.x, -2.4, foot.z)
		_stone.box(pier, Vector3(QuayPlan.BRIDGE_WIDE + 1.4, 6.0, 2.6), ModernParts.STONE * Color(0.8, 0.84, 0.75), turn)
		_stone.box(Vector3(foot.x, 0.68, foot.z), Vector3(QuayPlan.BRIDGE_WIDE + 1.8, 0.24, 3.0), FrontHouse.LIGHT, turn)
		BuildingParts.add_box(_body, pier, Vector3(QuayPlan.BRIDGE_WIDE + 1.4, 6.0, 2.6), turn)
	ModernParts.add_mesh(self, _stone)
	ModernParts.add_mesh(self, _iron, Vector3.ZERO, railing_reach)


func _level(share: float) -> Vector3:
	var at: Vector2 = _line[0].lerp(_line[1], share)
	return Vector3(at.x, QuayPlan.bridge_level(share), at.y)


func _bay(i: int, from: float, to: float) -> void:
	var wide: float = QuayPlan.BRIDGE_WIDE
	var path: float = QuayPlan.BRIDGE_PAVEMENT
	var a: Vector3 = _level(from)
	var b: Vector3 = _level(to)
	var turn := Basis.looking_at(b - a)
	var middle: Vector3 = (a + b) * 0.5
	var part: float = a.distance_to(b) + 0.02
	_stone.box(middle - turn.y * DECK * 0.5, Vector3(wide, DECK, part), ModernParts.ASPHALT, turn, MeshSketch.ALL_FACES - 3)
	BuildingParts.add_box(_body, middle - turn.y * DECK * 0.5, Vector3(wide, DECK, part + 0.04), turn)
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = turn.x * side
		_stone.box(middle + edge * (wide - path) * 0.5 + turn.y * 0.06, Vector3(path, 0.14, part), ModernParts.SLABS, turn)
		BuildingParts.add_box(_body, middle + edge * (wide - path) * 0.5 + turn.y * 0.05, Vector3(path, 0.14, part), turn)
		_stone.box(middle + edge * (wide * 0.5 - path) + turn.y * 0.05, Vector3(0.24, 0.18, part), ModernParts.GRANITE * Color(1.3, 1.3, 1.3), turn)
		# Cornice, railing of iron, and a post of stone with a lamp at every third bay.
		_stone.box(middle + edge * (wide * 0.5 + 0.02) + turn.y * 0.05, Vector3(0.62, 0.30, part), FrontHouse.LIGHT, turn)
		var out: Vector3 = edge * (wide * 0.5 - 0.10) + Vector3.UP * 0.2
		StreetParts.railing(_iron, a + out, b + out, 1.0, ModernParts.IRON, 0.22)
		BuildingParts.add_box(_body, middle + edge * (wide * 0.5 - 0.10) + turn.y * 0.7, Vector3(0.16, 1.3, part), turn)
		if i % 3 == 0:
			_stone.box(a + out + Vector3.UP * 0.5, Vector3(0.62, 1.25, 0.62), FrontHouse.LIGHT, turn)
			_stone.box(a + out + Vector3.UP * 1.16, Vector3(0.76, 0.12, 0.76), FrontHouse.LIGHT, turn)
			StreetParts.lamp(_iron, a + out + Vector3.UP * 1.2, lamp_high - 1.2)
		_arch(from, to, side)


## Face of the bridge down to the curve of its arches, with a ring of lighter stones.
func _arch(from: float, to: float, side: float) -> void:
	const PARTS: int = 4
	const RING: float = 0.42
	for k: int in PARTS:
		var tops: Array[Vector3] = []
		var lows: Array[Vector3] = []
		for t: float in [lerpf(from, to, float(k) / PARTS), lerpf(from, to, float(k + 1) / PARTS)]:
			var at: Vector3 = _level(t)
			var way: Vector3 = _level(1.0) - _level(0.0)
			var right: Vector3 = way.cross(Vector3.UP).normalized() * side * (QuayPlan.BRIDGE_WIDE * 0.5 + FACE)
			var low: float = lerpf(-0.6, at.y - 0.95, sqrt(maxf(1.0 - pow(fposmod(t * arches, 1.0) * 2.0 - 1.0, 2.0), 0.0)))
			tops.append(at + right)
			lows.append(Vector3(at.x + right.x, low, at.z + right.z))
		var up := Vector3.UP * RING
		var under: Vector3 = (tops[0] - _level(lerpf(from, to, float(k) / PARTS))) * -0.12
		if side > 0.0:
			_stone.quad(lows[0] + up, tops[0], tops[1], lows[1] + up, ModernParts.STONE)
			_stone.quad(lows[0], lows[0] + up, lows[1] + up, lows[1], FrontHouse.LIGHT)
			_stone.quad(lows[0] + under, lows[0], lows[1], lows[1] + under, ModernParts.STONE * Color(0.55, 0.55, 0.5))
		else:
			_stone.quad(lows[1] + up, tops[1], tops[0], lows[0] + up, ModernParts.STONE)
			_stone.quad(lows[1], lows[1] + up, lows[0] + up, lows[0], FrontHouse.LIGHT)
			_stone.quad(lows[1] + under, lows[1], lows[0], lows[0] + under, ModernParts.STONE * Color(0.55, 0.55, 0.5))
