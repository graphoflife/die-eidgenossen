class_name GrassHand
extends Node
## Walking slowly through a high meadow, one hand opens and brushes the ears.
## Seeds drift away from it, and it rustles very softly.

@export var enabled: bool = true
## Seconds of calm walking until the hand opens.
@export var wait: float = 1.6
## So long one hand stays in the grass, then the other one, or none.
@export var stay := Vector2(5.0, 11.0)
@export var fastest: float = 4.2
@export var rustle_db: float = -21.0
@export var seeds: bool = true

const SEEDS := Color(0.55, 0.44, 0.24)

## Which hand: 0 left, 1 right, -1 none.
var hand: int = -1

var _calm: float = 0.0
var _left: float = 0.0
var _stroke: float = 0.0

@onready var _player: Player = get_parent()
@onready var _figure: Figure = _player.get_node("Body")
@onready var _bits: Bits = (_player.get_node("GroundAnswer") as GroundAnswer).bits


func _process(delta: float) -> void:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var fits: bool = enabled and speed > 0.9 and speed < fastest and _player.skill == null and not _player.sneaking \
			and _player.is_on_floor() and not _player.moves.busy() and is_high(_player.global_position)
	_calm = _calm + delta if fits else 0.0
	_left -= delta
	if not fits or _calm < wait:
		hand = -1
	elif hand < 0 and _left < 0.0 or hand >= 0 and _left < 0.0:
		# Left, right, a pause: never quite the same.
		hand = -1 if hand >= 0 and randf() < 0.35 else ((1 - hand) if hand >= 0 else randi() % 2)
		_left = randf_range(stay.x, stay.y)
	var motion: FigureMotion = _figure.motion
	for i: int in 2:
		motion.brush[i] = move_toward(motion.brush[i], 1.0 if hand == i else 0.0, delta * 1.5)
	if hand >= 0 and motion.brush[hand] > 0.7:
		_rustle(delta, speed)


func _rustle(delta: float, speed: float) -> void:
	_stroke -= delta * speed
	if _stroke > 0.0:
		return
	_stroke = randf_range(0.7, 1.3)
	var at: Vector3 = _figure.to_global(Vector3(0.40 if hand == 1 else -0.40, 0.84, -0.12))
	SkillSounds.play(self, &"lift_tall_grass", at, rustle_db, randf_range(1.1, 1.4))
	if seeds and Weather.wetness < 0.3 and Season.current in [&"summer", &"autumn"]:
		for i: int in 3:
			_bits.throw(at + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05)), Vector3(randf_range(-0.2, 0.2), randf_range(0.2, 0.5), randf_range(-0.2, 0.2)),
					randf_range(0.006, 0.010), SEEDS, 0.03, randf_range(1.8, 3.2))


## Where grass reaches the hand: meadows of the valley in spring and summer.
static func is_high(at: Vector3) -> bool:
	if not Season.current in [&"summer", &"spring"] or Weather.snow_cover_at(at.y) > 0.1:
		return false
	var shape: TerrainShape = TerrainShape.shared()
	return shape.growing_height(at.y) < 320.0 and absf(at.y - shape.height_at(at.x, at.z)) < 0.3 and shape.trodden_distance(at.x, at.z) > 1.7 \
			and shape.forest_at(at.x, at.z, at.y) < 0.3 and shape.water_depth_at(at.x, at.z) <= 0.0 and shape.building_distance(at.x, at.z) > 4.0
