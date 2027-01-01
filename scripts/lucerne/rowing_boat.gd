class_name RowingBoat
extends CharacterBody3D
## A small boat the player can row. The keys pull the oars; the boat glides on
## by itself and turns slowly.

@export var top_speed: float = 3.6
@export var pull: float = 1.5
@export var drag: float = 0.35
@export var turn_speed: float = 0.65
@export var draught: float = 0.55
@export var camera_distance: float = 5.2
@export var step_ashore: float = 6.0
## Metres from its middle: the boat may lie with its stern to a landing stage.
@export var board_from: float = 4.4
## Metres per step that bow and oars lift the water.
@export var bow_wave: float = 0.022
@export var oar_splash: float = 0.030

const SIZE := Vector3(1.35, 0.55, 4.6)
const FLOAT: float = 0.10
## Where the oarsman's feet and hips are: floor boards, and the second bench.
const SEAT := Vector3(0, FLOAT + SIZE.y * BoatShape.KEEL + BoatShape.DRY + 0.012, SIZE.z * 0.055)
const SEAT_HEIGHT: float = SIZE.y * (BoatShape.THWART - BoatShape.KEEL) - BoatShape.DRY - 0.012
## The oar turns on the rim: length inside to the hands, outside to the blade.
const PIVOT := Vector3(0.655, 0.592, -0.155)
const INSIDE: float = 0.545
const OUTSIDE: float = 1.95
## Slope of the resting oar, and how far it swings forward and back, radians.
const DIP: float = 0.31
const SWING: float = 0.42

var _shape: TerrainShape = TerrainShape.shared()
var _rower: CharacterBody3D
var _speed: float = 0.0
var _turn: float = 0.0
var _stroke: float = 0.0
## How far the oars swing: rises and fades with the effort.
var _effort: float = 0.0
var _oars: Array[Node3D] = []
var _entry := Interactable.new()
var _splash: AudioStreamPlayer3D


func _ready() -> void:
	Smooth.on(self)
	Ahead.finish(self)
	position.y = _level()


func build_ahead() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Gulls look for boats.
	add_to_group(&"boats")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var sketch := MeshSketch.new()
	BoatShape.draw(sketch, Vector3.UP * FLOAT, Basis.IDENTITY, SIZE, rng)
	BuildingParts.add_mesh(self, sketch)
	for side: float in [-1.0, 1.0]:
		_add_oar(side)
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 0.8, 4.4)
	hull.shape = box
	hull.position.y = 0.1
	add_child(hull)
	_entry.text = "Get into the boat"
	_entry.radius = board_from
	_entry.used.connect(board)
	add_child(_entry)
	_splash = Sounds.player_3d(self, &"step_water_1", -4.0, 5.0)


## Height of the lake here, in any place.
func _level() -> float:
	return _shape.water_level_at(global_position.x, global_position.z)


func _add_oar(side: float) -> void:
	var oar := Node3D.new()
	oar.position = PIVOT * Vector3(side, 1, 1)
	oar.rotation.z = -side * DIP
	var wood := MeshSketch.new()
	var pole: Color = BuildingParts.PLANK * 1.15
	pole.a = 0.0
	wood.cut_log(Vector3(-side * INSIDE * 0.80, 0, 0), Vector3(side * (OUTSIDE - 0.30), 0, 0), 0.025, pole, pole, 8)
	wood.cut_log(Vector3(-side * (INSIDE + 0.09), 0, 0), Vector3(-side * INSIDE * 0.80, 0, 0), 0.018, pole * 0.8, pole, 8)
	# The blade grows wider and thinner to its end.
	for k: int in 12:
		var t: float = k / 11.0
		wood.box(Vector3(side * (OUTSIDE - 0.30 + k * 0.052), 0, 0), Vector3(0.054, lerpf(0.052, 0.172, smoothstep(0.0, 0.6, t)), lerpf(0.046, 0.016, t)), pole * 0.95)
	BuildingParts.add_mesh(oar, wood)
	add_child(oar)
	_oars.append(oar)
	# Oak pin and a loop of willow that hold the oar on the rim.
	var pin := MeshSketch.new()
	pin.stick(Vector3(side * 0.655, 0.50, -0.105), Vector3(side * 0.655, 0.70, -0.105), 0.014, 0.011, 6, BuildingParts.OLD_LOG)
	pin.box(Vector3(side * 0.655, 0.553, -0.155), Vector3(0.075, 0.028, 0.26), BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(self, pin)


## Where the hands hold the oars in this picture, in the world: left, right.
func handles() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for oar: Node3D in _oars:
		points.append(Smooth.seen(oar) * Vector3(-signf(oar.position.x) * INSIDE, 0, 0))
	return points


## The rower is suddenly somewhere else.
func let_off() -> void:
	_rower = null
	_entry.enabled = true
	_entry.start_cooling()


func _physics_process(delta: float) -> void:
	var stick := Vector2.ZERO
	if _rower != null:
		stick = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
		if Input.is_action_just_pressed(&"interact") and _entry.cooled_down():
			_go_ashore()
	_speed = move_toward(_speed, top_speed * stick.y, (pull if absf(stick.y) > 0.1 else drag) * delta)
	_turn = lerpf(_turn, -stick.x * turn_speed, 1.0 - exp(-2.0 * delta))
	rotation.y += _turn * delta
	_row(delta, stick)
	var ahead: Vector3 = -global_basis.z
	var bow: Vector3 = global_position + ahead * signf(_speed) * 2.4
	if _shape.water_depth_at(bow.x, bow.z) < draught:
		_speed = 0.0
	velocity = ahead * _speed
	if absf(_speed) > 0.01:
		move_and_slide()
	_push_water(ahead)
	var seconds: float = Swell.seconds()
	var waves: float = 0.3 + 0.05 * Weather.wind.length()
	global_position.y = _level() + 0.04 * waves * sin(seconds * 1.3)
	rotation.x = 0.022 * waves * sin(seconds * 1.1 + 1.0)
	rotation.z = 0.035 * waves * sin(seconds * 0.9) - _turn * 0.05
	if _rower != null:
		_seat_rower()


func _seat_rower() -> void:
	_rower.global_position = to_global(SEAT)
	(_rower.get_node("Body") as Node3D).rotation.y = rotation.y


## The bow pushes the water aside, the stern leaves a hollow.
func _push_water(ahead: Vector3) -> void:
	if absf(_speed) < 0.15 and absf(_turn) < 0.05:
		return
	var share: float = _speed / top_speed
	var right: Vector3 = global_basis.x
	for side: float in [-1.0, 1.0]:
		WaterRipples.touch(global_position + ahead * 1.9 * signf(share) + right * side * 0.28, 0.40, bow_wave * absf(share))
	WaterRipples.touch(global_position - ahead * (2.1 * signf(share)) - right * _turn * 1.5, 0.55, -bow_wave * 1.6 * maxf(absf(share), absf(_turn) * 0.5))


func _row(delta: float, stick: Vector2) -> void:
	var effort: float = clampf(stick.length(), 0.0, 1.0)
	var before: float = fposmod(_stroke, TAU)
	_stroke += delta * 2.6 * effort
	_effort = move_toward(_effort, effort, delta * 1.6)
	if effort > 0.1 and before > PI and fposmod(_stroke, TAU) < before - PI:
		_splash.stream = Sounds.pick(&"step_water", 5)
		_splash.pitch_scale = randf_range(0.7, 0.9)
		_splash.play()
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# The blade is in the water while the oar is pulled.
		if effort > 0.1 and sin(_stroke) > 0.25:
			WaterRipples.touch(_oars[i].to_global(Vector3(side * OUTSIDE, 0.0, 0.0)), 0.20, oar_splash * effort)
		# The blade goes in quickly, is drawn through evenly and lifted out.
		var deep: float = smoothstep(-0.25, 0.35, sin(_stroke))
		_oars[i].rotation.y = side * SWING * cos(_stroke) * _effort
		_oars[i].rotation.z = -side * (DIP + 0.02 - 0.15 * (1.0 - deep) * _effort - 0.10 * (1.0 - _effort))


func board() -> void:
	_rower = get_tree().get_first_node_in_group(&"player")
	_entry.enabled = false
	_entry.start_cooling()
	_rower.call("sit_in", self, camera_distance, SEAT_HEIGHT)
	_seat_rower()
	Smooth.jump(_rower)


## Finds dry ground, or a landing stage, close to the boat.
func _go_ashore() -> void:
	for away: float in [1.6, 2.4, 3.4, 4.6, step_ashore]:
		for i: int in 16:
			var spot: Vector3 = global_position + Vector3(sin(TAU * i / 16.0), 0, cos(TAU * i / 16.0)) * away
			var from: Vector3 = Vector3(spot.x, _level() + 3.0, spot.z)
			var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.3, 1, [get_rid(), _rower.get_rid()])
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty() or hit.normal.y < 0.7 or hit.position.y > _level() + 2.6:
				continue
			_rower.call("stand_up", hit.position + Vector3.UP * 0.1)
			_rower = null
			_speed = 0.0
			_entry.start_cooling()
			_entry.enabled = true
			return
	Prompt.tell("Too far from the shore")
