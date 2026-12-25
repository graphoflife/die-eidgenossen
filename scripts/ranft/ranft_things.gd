extends SiteBuilder
## What stands around the houses in the Ranft: chapel and cell, two bridges,
## the hollow rock and the spring in the Moesli, a log to wait on.

## Trunks to sit on: x, z, direction in degrees. The first is for those who wait.
const LOGS: Array[Vector3] = [Vector3(-28.3, -14.0, 90), Vector3(-243.0, -300.0, 20), Vector3(42.0, 80.0, 40), Vector3(-152.0, -246.0, 32)]
## The trunk at the sunny wall of the yard.
const SUNNY_SEAT := Vector2(-27.9, -5.2)
const ROCK_SIZE := Vector3(5.6, 3.4, 4.6)
const GREY := Color(0.215, 0.210, 0.190, 1.0)


func _ready() -> void:
	_chapel_and_cell()
	for ends: Array[Vector2] in [RanftPlan.BRIDGE, RanftPlan.UPPER_BRIDGE]:
		var bridge := PlankBridge.new()
		bridge.from = ends[0]
		bridge.to = ends[1]
		bridge.width = 1.25
		bridge.arch = 0.25
		bridge.pile_from = 30.0
		add_child(bridge)
	for log_place: Vector3 in LOGS:
		var turn: float = deg_to_rad(log_place.z)
		_log(Vector2(log_place.x, log_place.y), turn)
		_seat(Vector2(log_place.x, log_place.y), turn)
	_log(SUNNY_SEAT, PI * 0.5)
	_yard_wall()
	_moesli_rock()
	_spring(RanftPlan.SPRING)
	YardParts.wayside_cross(at(RanftPlan.DOWN[8]), RanftPlan.DOWN[8] + Vector2(-2.6, -1.5), deg_to_rad(-40.0))
	show_all()


## The upper room of the cell lies level with the floor of the chapel.
func _chapel_and_cell() -> void:
	var chapel := RanftChapel.new()
	chapel.size = RanftPlan.CHAPEL.size
	chapel.position = Vector3(RanftPlan.CHAPEL.at.x, (_shape.hamlet as RanftPlan).yard_level, RanftPlan.CHAPEL.at.y)
	chapel.rotation_degrees.y = RanftPlan.CHAPEL.facing
	chapel.name = "Chapel"
	add_child(chapel)
	var cell := RanftCell.new()
	cell.position = Vector3(RanftPlan.HERMITAGE.at.x, (_shape.hamlet as RanftPlan).cell_level, RanftPlan.HERMITAGE.at.y)
	cell.floor_height = chapel.position.y + RanftChapel.BASE - cell.position.y
	cell.name = "Cell"
	add_child(cell)


## Dry stones hold the cut on the hill side; at both ends the wall sinks into the bank.
func _yard_wall() -> void:
	const PIECE: float = 2.0
	var yard: Rect2 = RanftPlan.YARD
	var site: SiteSketch = at(Vector2(yard.position.x, yard.get_center().y))
	var feet := PackedVector3Array()
	for i: int in ceili(yard.size.y / PIECE) + 1:
		var z: float = minf(yard.position.y + i * PIECE, yard.end.y)
		feet.append(Vector3(yard.position.x - 0.42, (_shape.hamlet as RanftPlan).yard_level, z))
	YardParts.wall(site, feet, RanftPlan.WALL_HIGH + 0.12, 0.95)


## One can sit down on it, looking the way the slope falls.
func _seat(spot: Vector2, turn: float) -> void:
	var view := Vector2(-sin(turn), cos(turn))
	if _shape.height_at(spot.x + view.x * 6.0, spot.y + view.y * 6.0) > _shape.height_at(spot.x - view.x * 6.0, spot.y - view.y * 6.0):
		view = -view
	add_child(RestSeat.new(_shape.on_ground(spot), Vector3(view.x, 0, view.y), 1.9, 0.45))


func _log(spot: Vector2, turn: float) -> void:
	var site: SiteSketch = at(spot)
	var along := Vector2(cos(turn), sin(turn)) * 1.15
	var a: Vector3 = _shape.on_ground(spot - along, 0.22)
	var b: Vector3 = _shape.on_ground(spot + along, 0.22)
	site.base.cut_log(a - site.origin, b - site.origin, 0.23, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 10)
	site.solid((a + b) * 0.5, Vector3(2.3, 0.44, 0.44), Basis(Vector3.UP, -turn) * Basis(Vector3.BACK, atan2(b.y - a.y, 2.3)))


## A boulder that came down the slope; under its lower side one can lie dry.
## "Almost as if hewn out of the stone", says Bonstetten.
func _moesli_rock() -> void:
	var spot: Vector2 = RanftPlan.MOESLI_ROCK
	var site: SiteSketch = at(spot)
	var foot: Vector3 = _shape.on_ground(spot) - site.origin
	var rng: RandomNumberGenerator = site.rng
	# The roof stone leans on two others and leaves a hollow to the west.
	StoneWork.boulder(site.base, Transform3D(Basis.from_euler(Vector3(0.10, 0.4, 0.20)), foot + Vector3(0.4, 2.3, 0)), ROCK_SIZE * Vector3(1.0, 0.62, 1.0), rng, GREY)
	StoneWork.boulder(site.base, Transform3D(Basis(Vector3.UP, 1.1), foot + Vector3(1.3, 0.7, -1.6)), Vector3(3.4, 2.6, 2.2), rng, GREY * Color(0.9, 0.92, 0.9))
	StoneWork.boulder(site.base, Transform3D(Basis(Vector3.UP, 2.3), foot + Vector3(1.2, 0.7, 1.7)), Vector3(3.2, 2.5, 2.0), rng, GREY * Color(0.92, 0.95, 0.88))
	StoneWork.boulder(site.base, Transform3D(Basis(Vector3.UP, 0.2), foot + Vector3(2.4, 0.9, 0.0)), Vector3(2.4, 3.0, 4.0), rng, GREY * Color(0.8, 0.8, 0.8))
	# Dry leaves where he slept.
	for i: int in 40:
		var from := Vector3(rng.randf_range(-0.9, 0.7), 0.05 + rng.randf() * 0.08, rng.randf_range(-0.6, 0.6))
		site.near.stick(foot + from, foot + from + Vector3(rng.randf_range(-0.3, 0.3), 0.03, rng.randf_range(-0.3, 0.3)), 0.014, 0.008, 4, Color(0.300, 0.185, 0.070, 0.0))
	for box: Array in [[Vector3(0.4, 2.35, 0), Vector3(4.6, 1.5, 3.8)], [Vector3(1.4, 0.8, -1.7), Vector3(2.4, 2.0, 1.4)], [Vector3(1.3, 0.8, 1.8), Vector3(2.4, 2.0, 1.4)], [Vector3(2.5, 1.0, 0), Vector3(1.4, 2.4, 3.0)]]:
		site.solid(site.origin + foot + box[0], box[1])
	# Altar table beside the entrance: a slab on a block, a small cross.
	var altar: Vector3 = foot + Vector3(-1.9, 0, -2.2)
	altar.y = _shape.on_ground(spot + Vector2(-1.9, -2.2)).y - site.origin.y
	site.base.box(altar + Vector3(0, 0.40, 0), Vector3(0.7, 0.9, 0.5), StoneWork.tone(GREY, rng, 0.1))
	site.base.box(altar + Vector3(0, 0.88, 0), Vector3(1.0, 0.10, 0.66), StoneWork.tone(GREY * 1.15, rng, 0.1))
	site.near.box(altar + Vector3(0, 1.16, -0.12), Vector3(0.035, 0.46, 0.035), BuildingParts.DARK)
	site.near.box(altar + Vector3(0, 1.26, -0.12), Vector3(0.24, 0.035, 0.035), BuildingParts.DARK)
	site.solid(site.origin + altar + Vector3(0, 0.45, 0), Vector3(1.0, 0.95, 0.66))


## Water from a wooden pipe into a hollow trunk; a spring rises here, says Waldheim.
func _spring(spot: Vector2) -> void:
	var site: SiteSketch = at(spot)
	var foot: Vector3 = _shape.on_ground(spot) - site.origin
	for i: int in 16:
		var turn: float = site.rng.randf_range(-0.6, 1.9)
		var out: Vector2 = Vector2(sin(turn), cos(turn)) * site.rng.randf_range(0.7, 1.4)
		var stone: Vector3 = _shape.on_ground(spot + out, 0.1) - site.origin
		StoneWork.boulder(site.near, Transform3D(Basis(Vector3.UP, turn * 3.0), stone), Vector3(0.44, 0.34, 0.38) * site.rng.randf_range(0.7, 1.3), site.rng, StoneWork.tone(GREY, site.rng, 0.2))
	site.near.stick(foot + Vector3(0.9, 0.80, 0), foot + Vector3(-0.05, 0.62, 0), 0.055, 0.05, 7, BuildingParts.OLD_LOG)
	site.near.stick(foot + Vector3(-0.05, 0.61, 0), foot + Vector3(-0.15, 0.32, 0), 0.02, 0.028, 5, Color(0.28, 0.33, 0.35, 0.0))
	site.base.box(foot + Vector3(-0.42, 0.16, 0), Vector3(1.35, 0.40, 0.60), BuildingParts.OLD_LOG)
	site.near.box(foot + Vector3(-0.42, 0.365, 0), Vector3(1.15, 0.012, 0.44), Color(0.02, 0.035, 0.035, 0.0))
	site.solid(site.origin + foot + Vector3(-0.42, 0.2, 0), Vector3(1.35, 0.5, 0.6))
	var sound: AudioStreamPlayer3D = Sounds.player_3d(self, &"brook", -14.0, 1.6, Sounds.OUTSIDE, true)
	sound.position = site.origin + foot + Vector3.UP * 0.4
	sound.max_distance = 26.0
	sound.play()
