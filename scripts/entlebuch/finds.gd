extends Node3D
## Small things beside the ways that reward whoever leaves the road: a gold
## washer's place at the Rotbach, a lookout, logs that wait for the flood, a
## spring, a boundary stone. Places that do not lie in this square are left out.

## Where they are, in metres of the place; INF = not here. The gold washer and
## the logs look for the gravel of the river nearest to their point.
@export var gold_washer := Vector2.INF
@export var logs := Vector2.INF
@export var lookout := Vector2.INF
## The lookout looks this way, degrees, 0 = south, 90 = east.
@export var lookout_turn: float = -70.0
@export var spring := Vector2.INF
@export var boundary_stone := Vector2.INF
@export var stone_men: Array[Vector2] = []

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1433
	add_child(_body)
	if gold_washer != Vector2.INF:
		_build_gold_washer(_on_gravel(gold_washer, 1.4))
	if logs != Vector2.INF:
		_build_logs(_on_gravel(logs, 5.0))
	if lookout != Vector2.INF:
		_build_lookout()
	if spring != Vector2.INF:
		_build_spring()
	if boundary_stone != Vector2.INF:
		_build_boundary_stone()
	for at: Vector2 in stone_men:
		_build_stone_man(at)
	if not _sketch.is_empty():
		BuildingParts.add_mesh(self, _sketch)


## Goes from a point in the river to the bank that lies towards `from`.
func _on_gravel(from: Vector2, beside: float) -> Transform3D:
	var shores: ShoreMap = (_shape as TrueShape).shores
	var best: Vector2 = from
	var least: float = INF
	for i: int in 400:
		var at: Vector2 = from + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6
		var off: float = absf(shores.river_at(at.x, at.y).x - beside) + at.distance_to(from) * 0.03
		if off < least and not _shape.is_wet(at.x, at.y, -0.02):
			least = off
			best = at
	var flows: Vector2 = shores.current_at(best.x, best.y)
	return Transform3D(Basis(Vector3.UP, atan2(flows.x, flows.y)), _shape.on_ground(best))


## Gold was washed in the Entlebuch from the 15th century on (HLS 008569).
## z runs with the water: a sluice of boards on two trestles, a pan, a shovel,
## heaps of washed gravel and a roof of branches to sleep under.
func _build_gold_washer(place: Transform3D) -> void:
	var wood: Color = BuildingParts.OLD_LOG
	var tilt := Basis(Vector3.RIGHT, 0.16)
	var board: Vector3 = Vector3(0, 0.62, 0)
	_sketch.box(place * board, Vector3(0.52, 0.04, 2.3), BuildingParts.PLANK, place.basis * tilt)
	for side: float in [-1.0, 1.0]:
		_sketch.box(place * (board + Vector3(side * 0.27, 0.07, 0)), Vector3(0.035, 0.18, 2.3), wood, place.basis * tilt)
		for end: float in [-0.85, 0.85]:
			var top: Vector3 = board + Vector3(side * 0.24, -0.02 - end * 0.16, end)
			_sketch.stick(place * Vector3(side * 0.34, -0.25, end), place * top, 0.04, 0.035, 6, wood)
	# Ribs hold back the heavy grains.
	for i: int in 9:
		var z: float = -0.95 + i * 0.24
		_sketch.box(place * (board + Vector3(0, 0.035 - z * 0.16, z)), Vector3(0.48, 0.03, 0.035), wood, place.basis * tilt)
	for i: int in 26:
		var out := Vector3(_rng.randfn(1.3, 0.35), 0.0, _rng.randfn(1.3, 0.45))
		var spot: Vector3 = place * out
		spot = _shape.on_ground(Vector2(spot.x, spot.z), maxf(0.30 - Vector2(out.x - 1.3, out.z - 1.3).length() * 0.35, 0.0))
		_sketch.box(spot, Vector3(0.16, 0.10, 0.13) * _rng.randf_range(0.6, 1.4), BuildingParts.shade(BuildingParts.STONE, _rng, 0.3), Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, 0.2)))
	# The pan, with a little water and dark sand in it.
	var pan: Vector3 = place * Vector3(-0.75, 0.06, 0.4)
	_sketch.stick(pan, pan + Vector3.UP * 0.09, 0.17, 0.27, 12, BuildingParts.PLANK)
	_sketch.disc(pan + Vector3.UP * 0.075, Vector3.UP, 0.23, 12, Color(0.03, 0.035, 0.035, 0.0))
	var shovel: Vector3 = place * Vector3(0.45, 0.0, -1.3)
	_sketch.stick(shovel, shovel + place.basis * Vector3(0.18, 1.15, 0.1), 0.022, 0.02, 6, BuildingParts.CUT_WOOD)
	_sketch.box(shovel + Vector3.UP * 0.03, Vector3(0.19, 0.30, 0.025), wood, place.basis * Basis(Vector3.RIGHT, 0.15))
	BuildingParts.add_box(_body, place * Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 2.3), place.basis)
	_build_lean_to(_hut_place(place))


## Away from the water, on higher ground.
func _hut_place(beside: Transform3D) -> Transform3D:
	var best: Vector3 = beside.origin
	var foot := Vector2(best.x, best.z)
	for i: int in 24:
		var at: Vector2 = foot + Vector2.from_angle(i * TAU / 24.0) * 8.5
		var found: Vector3 = _shape.on_ground(at)
		if found.y > best.y and _shape.is_free(at.x, at.y, 1.5) and _shape.normal_at(at.x, at.y).y > 0.9:
			best = found
	var out := Vector2(beside.origin.x - best.x, beside.origin.z - best.z)
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), best)


## Open towards +z. Poles, branches and bark, a bed of straw, a cold fire.
func _build_lean_to(place: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		_sketch.stick(place * Vector3(side * 1.25, -0.3, 0.7), place * Vector3(side * 1.25, 1.65, 0.7), 0.06, 0.05, 6, BuildingParts.LOG)
		_sketch.stick(place * Vector3(side * 1.25, 1.62, 0.8), place * Vector3(side * 1.3, -0.15, -1.6), 0.05, 0.05, 6, BuildingParts.LOG)
	_sketch.stick(place * Vector3(-1.45, 1.62, 0.7), place * Vector3(1.45, 1.66, 0.7), 0.055, 0.045, 6, BuildingParts.LOG)
	for i: int in 17:
		var x: float = -1.35 + i * 0.17
		var skew: float = _rng.randf_range(-0.08, 0.08)
		_sketch.box(place * Vector3(x, 0.80, -0.42), Vector3(0.19, 0.035, 2.95), BuildingParts.shade(BuildingParts.SHINGLE, _rng, 0.35), place.basis * Basis(Vector3.RIGHT, -0.63) * Basis(Vector3.UP, skew))
	for i: int in 34:
		var from := Vector3(_rng.randf_range(-1.0, 0.9), 0.05 + _rng.randf() * 0.10, _rng.randf_range(-0.9, 0.3))
		_sketch.stick(place * from, place * (from + Vector3(_rng.randf_range(-0.4, 0.4), 0.02, _rng.randf_range(-0.3, 0.3))), 0.014, 0.008, 4, Color(0.42, 0.32, 0.12, 0.0))
	BuildingParts.add_box(_body, place * Vector3(0, 0.6, -0.9), Vector3(2.6, 1.2, 0.5), place.basis)
	_build_fireplace(place * Vector3(0.2, 0.0, 2.0))


func _build_fireplace(at: Vector3) -> void:
	for i: int in 10:
		var turn: float = i * TAU / 10.0
		var spot: Vector3 = at + Vector3(sin(turn), 0, cos(turn)) * 0.46
		_sketch.box(_shape.on_ground(Vector2(spot.x, spot.z), 0.05), Vector3(0.24, 0.17, 0.18) * _rng.randf_range(0.8, 1.2), BuildingParts.shade(BuildingParts.STONE * 0.8, _rng), Basis(Vector3.UP, turn + 0.2))
	for i: int in 5:
		var turn: float = _rng.randf() * TAU
		var arm := Vector3(sin(turn), 0, cos(turn)) * 0.30
		_sketch.stick(_shape.on_ground(Vector2(at.x, at.z), 0.05) - arm, _shape.on_ground(Vector2(at.x, at.z), 0.12) + arm, 0.035, 0.03, 6, BuildingParts.DARK)


## Trunks without bark, stacked beside the river until high water takes them.
func _build_logs(place: Transform3D) -> void:
	const HIGH: Array[int] = [5, 4, 3, 1]
	for row: int in HIGH.size():
		for i: int in HIGH[row]:
			var x: float = (i - (HIGH[row] - 1) * 0.5) * 0.47
			var y: float = 0.22 + row * 0.40
			var slip: float = _rng.randf_range(-0.35, 0.35)
			_sketch.cut_log(place * Vector3(x, y, -2.3 + slip), place * Vector3(x, y, 2.3 + slip), 0.225, BuildingParts.shade(BuildingParts.CUT_WOOD * 0.75, _rng), BuildingParts.CUT_WOOD, 9)
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.4, 1.4]:
			_sketch.stick(place * Vector3(side * 1.32, -0.4, z), place * Vector3(side * 1.36, 0.9, z), 0.06, 0.05, 6, BuildingParts.LOG)
	BuildingParts.add_box(_body, place * Vector3(0, 0.7, 0), Vector3(2.3, 1.5, 4.9), place.basis)


## Half a trunk to sit on, a fire long cold.
func _build_lookout() -> void:
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(lookout_turn)), _shape.on_ground(lookout))
	_sketch.cut_log(place * Vector3(-1.15, 0.24, 0), place * Vector3(1.15, 0.24, 0), 0.24, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	BuildingParts.add_box(_body, place * Vector3(0, 0.2, 0), Vector3(2.3, 0.5, 0.45), place.basis)
	_build_fireplace(place * Vector3(0.3, 0, 1.7))


## Water runs from a wooden pipe between stones into a hollow trunk.
func _build_spring() -> void:
	var foot: Vector3 = _shape.on_ground(spring)
	for i: int in 22:
		var turn: float = _rng.randf_range(PI * 0.5, PI * 1.5)
		var away: float = _rng.randf_range(0.7, 1.5)
		var at: Vector2 = spring + Vector2(sin(turn), cos(turn)) * away
		_sketch.box(_shape.on_ground(at, _rng.randf_range(0.0, 0.45)), Vector3(0.42, 0.26, 0.34) * _rng.randf_range(0.7, 1.3), BuildingParts.shade(BuildingParts.STONE, _rng, 0.3), Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), turn, 0.1)))
	_sketch.stick(foot + Vector3(0, 0.75, -0.9), foot + Vector3(0, 0.62, 0.05), 0.055, 0.05, 7, BuildingParts.LOG)
	_sketch.stick(foot + Vector3(0, 0.61, 0.05), foot + Vector3(0, 0.33, 0.16), 0.02, 0.028, 5, Color(0.28, 0.33, 0.35, 0.0))
	_sketch.box(foot + Vector3(0, 0.16, 0.45), Vector3(0.60, 0.36, 1.35), BuildingParts.OLD_LOG)
	_sketch.box(foot + Vector3(0, 0.345, 0.45), Vector3(0.44, 0.012, 1.15), Color(0.02, 0.035, 0.035, 0.0))
	BuildingParts.add_box(_body, foot + Vector3(0, 0.2, 0.3), Vector3(0.7, 0.5, 1.7))
	var sound: AudioStreamPlayer3D = Sounds.player_3d(self, &"brook", -14.0, 1.6, Sounds.OUTSIDE, true)
	sound.position = foot + Vector3.UP * 0.4
	sound.max_distance = 26.0
	sound.autoplay = true


## A rough stone with a cross cut into both sides. Invented; the border
## between Lucerne and Obwalden runs over this saddle today.
func _build_boundary_stone() -> void:
	var foot: Vector3 = _shape.on_ground(boundary_stone)
	var turn := Basis.from_euler(Vector3(0.03, 1.5, -0.05))
	_sketch.box(foot + Vector3.UP * 0.35, Vector3(0.46, 1.1, 0.26), BuildingParts.STONE, turn)
	_sketch.box(foot + Vector3.UP * 0.93, Vector3(0.36, 0.14, 0.22), BuildingParts.STONE * 1.05, turn)
	for side: float in [-1.0, 1.0]:
		var face: Vector3 = foot + Vector3.UP * 0.6 + turn * Vector3(0, 0, side * 0.131)
		_sketch.box(face, Vector3(0.035, 0.26, 0.004), BuildingParts.STONE * 0.35, turn)
		_sketch.box(face + Vector3.UP * 0.03, Vector3(0.20, 0.035, 0.004), BuildingParts.STONE * 0.35, turn)
	BuildingParts.add_box(_body, foot + Vector3.UP * 0.4, Vector3(0.5, 1.2, 0.4), turn)


func _build_stone_man(at: Vector2) -> void:
	var foot: Vector3 = _shape.on_ground(at, -0.06)
	var up: float = 0.0
	var high: float = _rng.randf_range(0.7, 1.15)
	while up < high:
		var share: float = 1.0 - up / high
		var size := Vector3(lerpf(0.17, 0.58, share), _rng.randf_range(0.08, 0.14), lerpf(0.15, 0.46, share))
		_sketch.box(foot + Vector3(_rng.randf_range(-0.03, 0.03), up + size.y * 0.5, _rng.randf_range(-0.03, 0.03)), size, BuildingParts.shade(BuildingParts.STONE, _rng, 0.3), Basis(Vector3.UP, _rng.randf() * TAU))
		up += size.y * 0.93
	BuildingParts.add_box(_body, foot + Vector3.UP * high * 0.5, Vector3(0.5, high, 0.45))
