class_name SledgeYard
extends Node3D
## Sledging in the test world: three loads at the top, a farmer who knows how it
## goes wrong, and a hay shed at the bottom where somebody counts.

const LOADS: Array[Array] = [
	[&"sledge_empty", HornSledge.Load.EMPTY, "Empty sledge", "Take the horns"],
	[&"sledge_hay", HornSledge.Load.HAY, "Hay", "Take down four bundles of hay"],
	[&"sledge_wood", HornSledge.Load.WOOD, "Wood", "Take down five logs"]]
## Within so many metres of the shed the load counts as brought.
const ARRIVES: float = 9.0

signal delivered(pieces: int, of: int, seconds: float)

var ground: PracticeGround
var farmer := CraftTeacher.new()
var ride: Sledging
var ride_sledge: HornSledge

var _shape: TerrainShape = TerrainShape.shared()
var _again := Interactable.new()
var _seconds: float = 0.0
var _counted: bool = false
var _board: Label3D
var _grooves := SnowTracks.new()


func _init(practice: PracticeGround) -> void:
	ground = practice


## Middle of the place before the shed.
static func goal() -> Vector2:
	return SledgeRun.at(SledgeRun.TO) + Vector2(0, 10.0)


func _ready() -> void:
	var top: Vector2 = SledgeRun.at(SledgeRun.FROM)
	for i: int in LOADS.size():
		var one: Array = LOADS[i]
		ground.add_station(one[0], top + Vector2(-6.0 + i * 3.4, -5.5), 0.0, one[2], one[3], func() -> void: start(one[1]))
	ground.add_station(&"sledge_lift", goal() + Vector2(5.5, 4.0), 200.0, "Up the hill", "To the top (only here)", _lift)
	var look := FigureLook.new()
	look.has_cloak = false
	look.armed = false
	look.feather = false
	look.slashed_sleeves = false
	look.garment = FigureLook.Garment.TUNIC
	look.age = 0.5
	look.face = &"man_3"
	look.hair_style = &"short"
	look.beard = 0.6
	look.hair = Color(0.20, 0.12, 0.06)
	look.headwear = FigureLook.Headwear.CAP
	look.main_color = Color(0.120, 0.075, 0.045)
	look.hose_left = Color(0.10, 0.10, 0.10)
	look.hose_right = Color(0.10, 0.10, 0.10)
	farmer.look = look
	farmer.position = _shape.on_ground(top + Vector2(3.2, -1.0))
	farmer.rotation_degrees.y = 60.0
	add_child(farmer)
	_mark_way()
	_build_shed()
	_grooves.pieces = 700
	add_child(_grooves)
	_grooves.remove_from_group(&"snow_tracks")
	Season.changed.connect(_press_grooves)
	_press_grooves()
	_again.text = "Take the horns"
	_again.radius = 2.6
	_again.enabled = false
	add_child(_again)
	_again.used.connect(func() -> void: _take(ride_sledge))


func start(what: HornSledge.Load) -> void:
	if Weather.snow_cover_at(ground.player().global_position.y) < 0.4:
		Season.use(&"winter")
	for piece: Node in get_tree().get_nodes_in_group(&"lost_loads"):
		piece.queue_free()
	if ride_sledge != null:
		ride_sledge.queue_free()
	ride_sledge = HornSledge.new(what)
	var player: Player = ground.player()
	player.global_position = _shape.on_ground(SledgeRun.at(SledgeRun.FROM), 0.05)
	(player.get_node("Body") as Node3D).rotation.y = PI
	player.get_node("CameraRig").set("yaw", PI)
	player.get_node("CameraRig").call("snap")
	_press_grooves()
	_seconds = 0.0
	_counted = false
	_take(ride_sledge)
	Lesson.start(ride, "sledge")


func _take(sledge: HornSledge) -> void:
	var player: Player = ground.player()
	if sledge.is_inside_tree():
		# Between the horns, as it stands.
		var ahead: Vector3 = -sledge.global_basis.z
		player.global_position = _shape.on_ground(Vector2(sledge.global_position.x, sledge.global_position.z) - Vector2(ahead.x, ahead.z) * SledgePose.WALKS_AT, 0.05)
		(player.get_node("Body") as Node3D).global_rotation.y = atan2(-ahead.x, -ahead.z)
	ride = Sledging.new(sledge)
	_again.enabled = false
	ride.ended.connect(func() -> void:
		_again.global_position = sledge.global_transform * Vector3(0, 0.5, -1.0)
		_again.start_cooling()
		_again.enabled = true)
	player.go_by(ride)


func _lift() -> void:
	var player: Player = ground.player()
	player.global_position = _shape.on_ground(SledgeRun.at(SledgeRun.FROM) + Vector2(-1.0, -3.0), 0.05)
	player.get_node("CameraRig").set("yaw", 0.0)
	player.get_node("CameraRig").call("snap")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(ride) or ground.player().other_way != ride:
		return
	_seconds += delta
	var at: Vector3 = ground.player().global_position
	if _counted or Vector2(at.x, at.z).distance_to(goal()) > ARRIVES or ride.speed > 1.6 or ride.state not in [Sledging.State.FOOT, Sledging.State.RIDE]:
		return
	_counted = true
	var there: int = ride.sledge.pieces.size()
	var full: int = ride.sledge.full()
	ride.did.emit(&"arrived")
	_board.text = tr("%d of %d, %d s") % [there, full, roundi(_seconds)] if full > 0 else "%d s" % roundi(_seconds)
	Lesson.remark("sledge_all" if there == full else ("sledge_some" if there > 0 else "sledge_none"), 6.0)
	delivered.emit(there, full, _seconds)


# --- Things -----------------------------------------------------------------------------

## Others have come down here before: two deep grooves in a trodden band.
func _press_grooves(_season: Variant = null) -> void:
	for layer: Vector3 in [Vector3(0, 1.9, 0.55), Vector3(-HornSledge.HALF_TRACK, 0.17, 1.0), Vector3(HornSledge.HALF_TRACK, 0.17, 1.0)]:
		var before := Vector3.INF
		var down: float = SledgeRun.FROM - 2.0
		while down < SledgeRun.TO + 8.0:
			# Short pieces where the ground bends.
			var bends: bool = SledgeRun.EDGES.any(func(edge: Vector2) -> bool: return absf(down - edge.x) < 5.0)
			down += 0.6 if bends else 2.0
			var here: Vector2 = SledgeRun.at(down)
			var across: Vector2 = (SledgeRun.at(down + 0.5) - SledgeRun.at(down - 0.5)).normalized().orthogonal()
			var now: Vector3 = _shape.on_ground(here - across * layer.x)
			if before != Vector3.INF:
				# Pieces lie end to end, or the seams would show.
				var gap: Vector3 = (now - before).normalized() * 0.012
				_grooves.add(before + gap, now - gap, layer.y, layer.z)
			before = now


## Willow rods on the outside of the bends and before each edge.
func _mark_way() -> void:
	var s := MeshSketch.new()
	for i: int in 14:
		var down: float = 14.0 + i * 16.0
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = _shape.on_ground(SledgeRun.at(down) + Vector2(side * (SledgeRun.HALF_WIDE + 1.3), 0))
			s.stick(foot - Vector3(0, 0.4, 0), foot + Vector3(0.04 * side, 1.25, 0.02), 0.015, 0.008, 6, BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(self, s)


## Four posts and a shingle roof with hay below.
func _build_shed() -> void:
	var at: Vector3 = _shape.on_ground(goal() + Vector2(-1.5, 9.5))
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	var s := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for x: float in [-2.2, 2.2]:
		for z: float in [-1.5, 1.5]:
			s.stick(Vector3(x, -0.5, z), Vector3(x, 2.5, z), 0.10, 0.085, 9, BuildingParts.OLD_LOG)
		s.stick(Vector3(x, 2.45, -1.9), Vector3(x, 2.47, 1.9), 0.085, 0.080, 8, BuildingParts.LOG, true)
		s.stick(Vector3(x, 2.5, 0), Vector3(x, 3.45, 0), 0.07, 0.06, 8, BuildingParts.OLD_LOG)
	# Back wall and sides of split logs, half high in front.
	for i: int in 9:
		s.stick(Vector3(-2.35, 0.14 + i * 0.26, 1.5), Vector3(2.35, 0.15 + i * 0.26, 1.5), 0.13, 0.12, 8, BuildingParts.shade(BuildingParts.LOG, rng), true)
		for x: float in [-2.2, 2.2]:
			s.stick(Vector3(x, 0.02 + i * 0.26, -1.7), Vector3(x, 0.03 + i * 0.26, 1.7), 0.13, 0.12, 8, BuildingParts.shade(BuildingParts.LOG, rng), true)
	s.stick(Vector3(-2.6, 3.5, 0), Vector3(2.6, 3.5, 0), 0.08, 0.08, 8, BuildingParts.OLD_LOG, true)
	# Boards in rows, weighed down with poles.
	for side: float in [-1.0, 1.0]:
		var slope := Vector3(0, -1.12, side * 2.15)
		for row: int in 5:
			for k: int in 13:
				var x: float = -2.64 + k * 0.44
				var up: Vector3 = Vector3(x, 3.60 + 0.02 * (row % 2), 0) + slope * (row / 5.0)
				var turn := Basis(Vector3.RIGHT, atan2(1.12, 2.15) * side)
				s.box(up + slope * 0.115, Vector3(0.43, 0.030, 0.62), BuildingParts.shade(BuildingParts.SHINGLE, rng), turn * Basis(Vector3.RIGHT, -0.05 * side))
		for row: float in [0.42, 0.86]:
			s.stick(Vector3(-2.7, 3.72, 0) + slope * row, Vector3(2.7, 3.72, 0) + slope * row, 0.05, 0.045, 7, BuildingParts.OLD_LOG, true)
	StreetProps.hay(s, Transform3D(Basis.IDENTITY, Vector3(-0.7, 0, 0.35)), rng, 0.95)
	StreetProps.hay(s, Transform3D(Basis.IDENTITY, Vector3(0.9, 0, 0.5)), rng, 0.8)
	BuildingParts.add_mesh(body, s)
	BuildingParts.add_box(body, Vector3(0, 1.2, 0.6), Vector3(4.6, 2.4, 2.1))
	_board = Station.write("", at + Vector3(0, 2.75, -2.35), PI, 0.006)
	add_child(_board)
