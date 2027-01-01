class_name Survival
extends Node
## Warmth, dampness and stamina of the player, each 0-1. Cold and wet lower
## what the body can give; fire and shelter bring it back. Nobody dies of it.

@export_group("Cold")
## Seconds to get thoroughly cold in a blizzard.
@export var cold_seconds: float = 170.0
@export var warm_up_seconds: float = 110.0
@export var fire_warm_up_seconds: float = 28.0
@export var fire_reach: float = 5.0
## Degrees that a wind of 1 m/s takes away.
@export var wind_chill: float = 0.42
@export var wet_chill: float = 7.0
@export_group("Wet")
@export var soak_seconds: float = 100.0
@export var dry_seconds: float = 300.0
@export var fire_dry_seconds: float = 40.0
@export_group("Stamina")
## Nothing tires the player: no running, no fight, no work. The user, 26 December 2026.
@export var endless_stamina: bool = true
## Seconds of running on level ground until exhausted, warm and rested.
@export var run_seconds: float = 55.0
@export var rest_seconds: float = 13.0
## Stamina that remains reachable when frozen through.
@export var frozen_stamina: float = 0.3
@export var frozen_speed: float = 0.6
## Does the cold make slow? One sees it on the body and in the breath either way.
@export var cold_slows: bool = false

var warmth: float = 1.0
var dampness: float = 0.0
var stamina: float = 1.0
var exhausted: bool = false
## What the air feels like, °C.
var felt_temperature: float = 10.0
var inside: float = 0.0
## How hard the body works, 0-1; NAN = as fast as it moves. Set by skis and saddle.
var effort: float = NAN
## Time passes faster while resting, 1 = as usual; see rest/resting.gd.
var pace: float = 1.0

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		room.inside_changed.connect(func(amount: float) -> void: inside = amount)


func _physics_process(delta: float) -> void:
	delta *= pace
	var at: Vector3 = _player.global_position
	var fire: float = _fire_nearby(at)
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_update_dampness(delta, at, fire)
	var open_air: float = 1.0 - inside
	felt_temperature = Weather.temperature_at(at.y) - Weather.wind.length() * wind_chill * open_air \
			- dampness * wet_chill + inside * 5.0 + fire * 26.0 + minf(speed, 5.0) * 0.7
	var chill: float = maxf(smoothstep(4.0, -11.0, felt_temperature), _water_chill(at))
	if chill > 0.0:
		warmth -= delta * chill / cold_seconds
	else:
		warmth += delta * lerpf(1.0 / warm_up_seconds, 1.0 / fire_warm_up_seconds, fire) * smoothstep(4.0, 9.0, felt_temperature)
	warmth = clampf(warmth, 0.0, 1.0)
	_update_stamina(delta, speed)


## How much slower the body moves, 1 = normal.
func speed_factor() -> float:
	var by_cold: float = lerpf(frozen_speed, 1.0, smoothstep(0.0, 0.45, warmth)) if cold_slows else 1.0
	return by_cold * (0.85 if exhausted else 1.0)


## A roll or a pull-up costs strength at once.
func spend(amount: float) -> void:
	if endless_stamina:
		return
	stamina = maxf(stamina - amount, 0.0)


func can_run() -> bool:
	return not exhausted


## 0 = calm breath, 1 = gasping.
func strain() -> float:
	return clampf(1.0 - stamina / most_stamina() + (0.25 if exhausted else 0.0), 0.0, 1.0)


func most_stamina() -> float:
	return 1.0 if endless_stamina else lerpf(frozen_stamina, 1.0, warmth)


func _swims() -> bool:
	var way: OtherWay = (_player as Player).other_way
	return (_player as Player).moves.kind == Moves.Kind.SWIM or way != null and way.in_water()


## Water takes the warmth away much faster than air: a winter lake in a minute
## and a half, a summer lake hardly.
func _water_chill(at: Vector3) -> float:
	if Levels.of(Swimmer.LEVEL) == Levels.Kind.PLAYFUL:
		return 0.0
	var shape: TerrainShape = TerrainShape.shared()
	if at.y + 0.9 > shape.water_level_at(at.x, at.z) or shape.water_depth_at(at.x, at.z) < 0.9:
		return 0.0
	return 2.0 * smoothstep(19.0, 4.0, WaterFeel.temperature())


func _fire_nearby(at: Vector3) -> float:
	var nearest: float = fire_reach
	for fire: Node3D in get_tree().get_nodes_in_group(HearthFire.GROUP):
		nearest = minf(nearest, fire.global_position.distance_to(at))
	return smoothstep(fire_reach, 1.8, nearest)


func _update_dampness(delta: float, at: Vector3, fire: float) -> void:
	var falling: float = (Weather.rainfall_at(at.y) + Weather.snowfall_at(at.y) * 0.4) * (1.0 - inside)
	var wading: bool = TerrainShape.shared().water_depth_at(at.x, at.z) > 0.25 and at.y < TerrainShape.shared().water_level_at(at.x, at.z)
	if wading:
		dampness += delta / (3.0 if _swims() else 9.0)
	elif falling > 0.03:
		dampness += delta * falling / soak_seconds
	else:
		dampness -= delta * lerpf(1.0 / dry_seconds, 1.0 / fire_dry_seconds, fire)
	dampness = clampf(dampness, 0.0, 1.0)


func _update_stamina(delta: float, speed: float) -> void:
	var running: float = maxf(smoothstep(3.0, 5.0, speed), 0.7 if _swims() else 0.0)
	if not is_nan(effort):
		running = effort
		speed = effort * 2.0
	var climbing: float = clampf(_player.velocity.y, 0.0, 2.0) if _player.is_on_floor() else 0.0
	if endless_stamina:
		stamina += delta / rest_seconds
	elif running > 0.3:
		stamina -= delta * running * (1.0 + climbing * 0.8) / run_seconds
	else:
		stamina += delta / rest_seconds * lerpf(1.0, 0.35, smoothstep(0.3, 2.0, speed)) * lerpf(0.4, 1.0, warmth)
	stamina = clampf(stamina, 0.0, most_stamina())
	if stamina <= 0.01:
		exhausted = true
	elif stamina > most_stamina() * 0.35:
		exhausted = false
