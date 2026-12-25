extends Node3D
## The building place of the chapel bridge, about 1360: single piles in the
## lake, a raft with a pile driver, scaffolds. The men pull the ram up and let
## it fall. All of it is a guess; no source was looked up for this work.

@export var ram_high: float = 6.4
@export var seconds_per_blow: float = 5.0

## Set by the bridge: its course, the share where the last legs stand, its width.
var line := PackedVector2Array()
var share: float = 0.66
var width: float = 3.2

const LOG := Color(0.330, 0.205, 0.105, 0.0)
const ROPE := Color(0.330, 0.250, 0.135, 0.0)

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _ram: MeshInstance3D
var _low: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1356
	add_child(_body)
	var steps: PackedVector2Array = GradedWay.even_steps(line, 2.6)
	var first: int = int(steps.size() * share)
	var sketch := MeshSketch.new()
	# The next piles stand alone, each higher or lower.
	for i: int in range(first + 1, mini(first + 14, steps.size() - 2), 3):
		var way: Vector2 = (steps[i + 1] - steps[i]).normalized()
		for side: float in [-1.0, 1.0]:
			for end: float in [-1.0, 1.0]:
				if _rng.randf() < 0.25 + (i - first) * 0.045:
					continue
				var at: Vector2 = steps[i] + way.orthogonal() * side * (width * 0.47 + 0.4) + way * end * 1.1
				var bed: float = _shape.height_at(at.x, at.y)
				if bed < _shape.water_line() - 0.8:
					sketch.stick(Vector3(at.x, bed - 0.6, at.y), Vector3(at.x, _shape.water_line() + _rng.randf_range(2.0, 4.2), at.y), 0.24, 0.20, 7, BuildingParts.shade(LOG, _rng))
	_scaffold(sketch, steps, int(steps.size() * share) - 6)
	var here: int = mini(first + 10, steps.size() - 3)
	_raft(sketch, steps[here], steps[here + 1] - steps[here])
	BuildingParts.add_mesh(self, sketch)


## Poles, planks and ladders on both sides of the youngest trestles.
func _scaffold(sketch: MeshSketch, steps: PackedVector2Array, middle: int) -> void:
	var from: Vector2 = steps[middle - 4]
	var to: Vector2 = steps[middle + 4]
	var way: Vector2 = (to - from).normalized()
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.y))
	for side: float in [-1.0, 1.0]:
		var out: Vector2 = way.orthogonal() * side * (width * 0.5 + 1.7)
		for i: int in 7:
			var at: Vector2 = from.lerp(to, i / 6.0) + out
			var bed: float = _shape.height_at(at.x, at.y)
			sketch.stick(Vector3(at.x, bed - 0.4, at.y), Vector3(at.x, _shape.water_line() + _rng.randf_range(4.6, 5.6), at.y), 0.09, 0.06, 5, BuildingParts.shade(LOG, _rng))
		var center: Vector2 = (from + to) * 0.5 + out
		for y: float in [1.5, 3.3]:
			var deck := Vector3(center.x, _shape.water_line() + y, center.y)
			for board: int in 3:
				sketch.box(deck + turn.x * (board - 1) * 0.3 + turn.z * _rng.randf_range(-0.3, 0.3), Vector3(0.27, 0.05, from.distance_to(to) + 0.8), BuildingParts.shade(LOG * 1.15, _rng), turn)
			sketch.stick(deck + turn.z * from.distance_to(to) * 0.5 + turn.x * 0.5 + Vector3.UP * 0.95, deck - turn.z * from.distance_to(to) * 0.5 + turn.x * 0.5 + Vector3.UP * 0.95, 0.05, 0.05, 4, LOG)
		StreetProps.ladder(sketch, Vector3(center.x, _shape.water_line() + 1.5, center.y), Vector3(center.x, _shape.water_line() + 3.9, center.y) + turn.z * 0.9, turn.x)


## Two barges side by side, planks across, and the frame of the ram.
func _raft(sketch: MeshSketch, at: Vector2, way: Vector2) -> void:
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.y))
	var spot: Vector2 = at + way.normalized().orthogonal() * (width * 0.5 + 4.4)
	var place := Transform3D(turn, Vector3(spot.x, _shape.water_line() + 0.12, spot.y))
	for side: float in [-1.0, 1.0]:
		BoatShape.draw(sketch, place * Vector3(side * 1.7, 0, 0), turn, Vector3(2.0, 0.8, 8.6), _rng)
	for i: int in 15:
		sketch.box(place * Vector3(0, 0.86, (i - 7) * 0.34), Vector3(5.6, 0.07, 0.32), BuildingParts.shade(LOG, _rng), turn)
	BuildingParts.add_box(_body, place * Vector3(0, 0.45, 0), Vector3(5.4, 0.95, 7.6), turn)
	# The frame stands over the edge, towards the bridge.
	var edge: float = -2.6 if (place * Vector3(-3, 0, 0)).distance_to(Vector3(at.x, 0, at.y)) < (place * Vector3(3, 0, 0)).distance_to(Vector3(at.x, 0, at.y)) else 2.6
	var back: float = -signf(edge)
	for z: float in [-0.42, 0.42]:
		sketch.box(place * Vector3(edge, 0.9 + ram_high * 0.5, z), Vector3(0.18, ram_high, 0.18), LOG, turn)
		sketch.stick(place * Vector3(edge + back * 2.6, 0.9, z * 2.4), place * Vector3(edge, 0.7 + ram_high, z), 0.10, 0.08, 6, LOG)
	sketch.box(place * Vector3(edge, 0.95 + ram_high, 0), Vector3(0.24, 0.24, 1.3), LOG, turn)
	StreetProps.wheel(sketch, place * Vector3(edge, 0.62 + ram_high, 0), turn.x, 0.26)
	for i: int in 5:
		var spread: float = (i - 2) * 0.55
		sketch.stick(place * Vector3(edge + back * 0.2, 0.75 + ram_high, 0), place * Vector3(edge + back * 3.4, 1.7, spread), 0.014, 0.014, 3, ROPE)
	var pile: Vector3 = place * Vector3(edge + signf(edge) * 0.42, 0, 0)
	_low = _shape.water_line() + 2.6
	sketch.stick(Vector3(pile.x, _shape.height_at(pile.x, pile.z) - 0.5, pile.z), Vector3(pile.x, _low, pile.z), 0.23, 0.21, 7, LOG)
	var block := MeshSketch.new()
	block.box(Vector3(0, 0.5, 0), Vector3(0.62, 1.0, 0.66), BuildingParts.shade(LOG * 0.6, _rng))
	block.box(Vector3(0, 0.12, 0), Vector3(0.68, 0.10, 0.72), BuildingParts.DARK)
	_ram = BuildingParts.add_mesh(self, block)
	_ram.position = Vector3(pile.x, _low, pile.z)
	_ram.rotation.y = turn.get_euler().y
	for i: int in 6:
		var man := Figure.new()
		man.look = TownPeople.dress(TownPeople.Kind.JOURNEYMAN if i % 2 == 0 else TownPeople.Kind.BOATMAN, _rng)
		man.motion_seed = _rng.randi()
		Talker.give(man, &"builder")
		Ahead.adopt(self, man)
		man.position = place * Vector3(edge + back * (3.5 + 0.7 * (i % 2)), 0.9, (i - 2.5) * 0.62)
		man.rotation.y = turn.get_euler().y + (PI * 0.5 if edge < 0.0 else -PI * 0.5)


## Slowly up by the arms of the men, then down at once.
func _process(delta: float) -> void:
	_time = fmod(_time + delta, seconds_per_blow)
	var up: float = _time / seconds_per_blow
	var high: float = smoothstep(0.0, 0.72, up) if up < 0.78 else maxf(1.0 - pow((up - 0.78) * seconds_per_blow, 2.0) * 9.81 * 0.5 / 2.4, 0.0)
	_ram.position.y = _low + high * 2.4
