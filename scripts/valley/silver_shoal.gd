class_name SilverShoal
extends MultiMeshInstance3D
## A shoal of silver fish under the crack in the hall. It turns around whoever comes to it,
## and goes with a swimmer who is fast, as far as the water under the rock reaches.

@export var count: int = 70
## From here on the shoal takes notice of a swimmer, metres; so far from home it follows a slow one.
@export var notices: float = 7.0
@export var stays_near: float = 6.5
## A swimmer faster than this is worth going along with, metres per second.
@export var likes_speed: float = 2.4
@export var ring := Vector2(1.5, 2.7)
@export var tall: float = 0.9
@export var calm_pace: float = 1.5
@export var fast_pace: float = 8.0
## Seconds for one round about the middle.
@export var round_seconds: float = 6.5

const SEEN_FROM: float = 40.0

var home: Vector3
var way: CoveredWay
var surface: float
## Goes with the swimmer at the moment?
var follows: bool = false

var _places := PackedVector3Array()
var _paces := PackedVector3Array()
var _slots := PackedVector3Array()    ## angle, distance from the middle, height
var _middle: Vector3
var _time: float = 0.0


func _init(place: Vector3, passage: CoveredWay, water: float) -> void:
	home = place
	way = passage
	surface = water


func _ready() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var one := FishModel.new(FishKind.named(&"whitefish"), 0.12)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = one.mesh
	multimesh.instance_count = count
	one.free()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/silver_fish.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = way_box()
	_middle = home
	for i: int in count:
		var slot := Vector3(dice.randf() * TAU, dice.randf_range(ring.x, ring.y), dice.randf_range(-tall, tall))
		_slots.append(slot)
		_places.append(home + Vector3(cos(slot.x) * slot.y, slot.z, sin(slot.x) * slot.y))
		_paces.append(Vector3.FORWARD)
		multimesh.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), 0.0, 0.0))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _places[i]))


func way_box() -> AABB:
	return AABB(Vector3(way.box.position.x, surface - 9.0, way.box.position.y), Vector3(way.box.size.x, 12.0, way.box.size.y))


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	visible = eye != null and eye.global_position.distance_to(home) < SEEN_FROM
	if not visible:
		return
	_time += delta
	var swimmer := get_tree().get_first_node_in_group(&"player") as Player
	var goal: Vector3 = home
	var pace: float = calm_pace
	var fast: float = likes_speed * (0.5 if follows else 1.0)
	follows = false
	if swimmer != null:
		var chest: Vector3 = swimmer.global_position + Vector3.UP * 0.4
		var speed: float = swimmer.velocity.length()
		var is_here: bool = chest.y < surface and way.is_inside(Vector2(chest.x, chest.z)) and chest.distance_to(_middle) < notices
		if is_here and (speed > fast or chest.distance_to(home) < stays_near):
			follows = speed > fast
			goal = chest + swimmer.velocity * 0.25
			pace = maxf(calm_pace * 2.0, minf(speed + 2.5, fast_pace))
	_middle = _middle.move_toward(goal, pace * delta)
	var turn: float = _time * TAU / round_seconds
	var goes: Vector3 = (goal - _middle).limit_length(1.0)
	for i: int in count:
		var slot: Vector3 = _slots[i]
		var angle: float = slot.x + turn * (1.0 + 0.25 * sin(slot.x * 5.0))
		var wish: Vector3 = _in_water(_middle + goes + Vector3(cos(angle) * slot.y, slot.z + 0.25 * sin(angle * 2.0 + slot.x), sin(angle) * slot.y))
		var push: Vector3 = ((wish - _places[i]) * 3.0).limit_length(pace + 1.5)
		_paces[i] = _paces[i].lerp(push, 1.0 - exp(-5.0 * delta))
		_places[i] += _paces[i] * delta
		var ahead: Vector3 = _paces[i] * Vector3(1.0, 0.6, 1.0)
		if ahead.length_squared() > 0.0025:
			multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(ahead), _places[i]))


## Never into the rock and never out of the water.
func _in_water(at: Vector3) -> Vector3:
	var here: Vector4 = way.at(Vector2(at.x, at.z))
	if here.x > here.w - 0.7:
		var share: float = clampf((here.w - 0.7) / here.x, 0.0, 1.0) if here.x < 1000.0 else 0.0
		at = Vector3(lerpf(_middle.x, at.x, share), at.y, lerpf(_middle.z, at.z, share))
	var top: float = minf(surface - 0.35, ValleyShape.LEVEL + here.z - 0.4)
	var low: float = ValleyShape.LEVEL + here.y + 0.5
	return Vector3(at.x, clampf(at.y, minf(low, top), top), at.z)
