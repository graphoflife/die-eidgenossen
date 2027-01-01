class_name FloatLog
extends Node3D
## A log that floats in a stream. Whoever comes near may stand on it and ride, see LogRide.
## It lies along -z, its middle in the surface of the water.

signal ridden
## The rider has left it.
signal left

const LONG: float = 3.4
const THICK: float = 0.30
## From so far away one can climb on, metres.
const REACH: float = 2.7

var rides: bool = false

var _body := StaticBody3D.new()
var _time: float = 0.0
## The press that ended a ride must not begin the next one.
var _until_let_go: bool = false
var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	# Before the skills, which may want the same button.
	process_priority = -15
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0, LONG * 0.5), Vector3(0, 0, -LONG * 0.5), THICK, THICK * 0.88, 12, BuildingParts.OLD_LOG)
	for end: float in [-1.0, 1.0]:
		var wide: float = THICK * (0.94 if end < 0.0 else 1.0)
		sketch.stick(Vector3(0, 0, end * LONG * 0.5), Vector3(0, 0, end * (LONG * 0.5 + 0.012)), wide, wide * 0.96, 12, BuildingParts.CUT_WOOD, true)
	# Stumps of two boughs, so that one sees it turn.
	sketch.stick(Vector3(THICK * 0.6, 0.12, 0.9), Vector3(THICK + 0.22, 0.30, 0.8), 0.05, 0.035, 6, BuildingParts.OLD_LOG, true)
	sketch.stick(Vector3(-THICK * 0.6, 0.08, -0.7), Vector3(-THICK - 0.18, 0.24, -0.85), 0.045, 0.03, 6, BuildingParts.OLD_LOG, true)
	BuildingParts.add_mesh(self, sketch)
	BuildingParts.add_box(_body, Vector3.ZERO, Vector3(THICK * 1.7, THICK * 1.7, LONG))
	add_child(_body)
	global_position.y = _shape.water_level_at(global_position.x, global_position.z)


## See ComesAlong.
func shift(by: Vector3) -> void:
	global_position += by
	Smooth.jump(self)


func land_changed(_by: Vector3) -> void:
	_shape = Journey.stream.land_now()


func top() -> float:
	return THICK * 0.92


func _process(delta: float) -> void:
	if rides:
		return
	_time += delta
	var level: float = _shape.water_level_at(global_position.x, global_position.z)
	global_position.y = lerpf(global_position.y, level + 0.03 * sin(_time * 1.3), 1.0 - exp(-4.0 * delta))
	rotation.z = 0.06 * sin(_time * 0.9)
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if _until_let_go:
		_until_let_go = Input.is_action_pressed(&"interact")
		return
	if player == null or player.other_way is LogRide or Talking.has_button() or get_tree().paused:
		return
	var to: Vector3 = player.global_position - global_position
	if absf(to.y) > 2.2 or Vector2(to.x, to.z).length() > REACH:
		return
	Prompt.offer("Ride the log", &"interact", global_position + Vector3.UP * 0.7)
	if Input.is_action_just_pressed(&"interact"):
		player.go_by(LogRide.new(self))


func be_ridden(yes: bool) -> void:
	rides = yes
	# The ride moves it in the beat of the physics; alone it floats in the beat of the screen.
	if yes:
		Smooth.on(self)
		Smooth.jump(self)
	else:
		Smooth.off(self)
	_body.process_mode = Node.PROCESS_MODE_DISABLED if yes else Node.PROCESS_MODE_INHERIT
	for form: Node in _body.get_children():
		(form as CollisionShape3D).set_deferred(&"disabled", yes)
	if yes:
		ridden.emit()
	else:
		_until_let_go = true
		left.emit()
