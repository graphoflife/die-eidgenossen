class_name GroundAnswer
extends Node3D
## The ground answers every foot: snow crumbs, dew, clods of mud, dry leaves,
## dust of a dry way, and now and then a plank that creaks. One handful each, no
## more; running throws more than walking.

@export var enabled: bool = true
## More or less of everything.
@export var amount: float = 1.0
## Chance that a plank creaks under a foot.
@export var creak_chance: float = 0.11
@export var creak_db: float = -17.0

const SNOW := Color(0.86, 0.90, 0.96)
const DEW := Color(0.80, 0.90, 0.92)
const MUD := Color(0.10, 0.070, 0.040)
const DUST := Color(0.42, 0.34, 0.23)
const LEAVES: Array[Color] = [Color(0.36, 0.20, 0.07), Color(0.25, 0.15, 0.07), Color(0.46, 0.30, 0.09)]

var bits := Bits.new()

@onready var _player: Player = get_parent()
@onready var _steps: Footsteps = _player.get_node("Footsteps")
@onready var _figure: Figure = _player.get_node("Body")


func _ready() -> void:
	add_child(bits)
	_figure.motion.feet.touched.connect(_on_touched)


func _on_touched(left: bool, speed: float, landing: float) -> void:
	if not enabled or speed < 0.5 and landing <= 0.0 or _player.sneaking and speed < 1.5:
		return
	var at: Vector3 = _figure.motion.feet.feet[0 if left else 1].spot
	if at.distance_to(_player.global_position) > 1.5:
		return
	var way := Vector3(_player.velocity.x, 0, _player.velocity.z)
	var force: float = clampf(speed / 5.6 + landing, 0.25, 1.4)
	match _steps.ground_kind():
		"snow":
			_scatter(at, way, roundi(9.0 * force), 0.020, SNOW, 1.4 * force, 1.0)
		"water":
			_scatter(at + Vector3.UP * 0.12, way, roundi(9.0 * force), 0.013, DEW, 2.0 * force, 1.0)
		"wood":
			if randf() < creak_chance * (1.0 + landing * 3.0):
				SkillSounds.play(self, &"creak", at, creak_db, randf_range(1.1, 1.5))
		"dirt":
			if Weather.wetness > 0.45:
				_scatter(at, way, roundi(5.0 * force), 0.016, MUD, 1.3 * force, 1.0)
			elif force > 0.6 and Weather.wetness < 0.15:
				_scatter(at, way, roundi(6.0 * force), 0.011, DUST, 0.9 * force, 0.6)
		"grass":
			_on_meadow(at, way, force)


func _on_meadow(at: Vector3, way: Vector3, force: float) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	if shape.forest_at(at.x, at.z, at.y) > 0.45:
		for i: int in roundi(3.0 * force):
			_scatter(at, way, 1, 0.032, LEAVES[randi() % 3], 1.0 * force, 0.45)
	elif is_dewy():
		_scatter(at + Vector3.UP * 0.10, way, roundi(7.0 * force), 0.0085, DEW, 1.3 * force, 1.0)


## Rain, or a clear cold morning.
static func is_dewy() -> bool:
	return Weather.wetness > 0.3 or DayClock.sun_height() > -4.0 and DayClock.sun_height() < 16.0 and DayClock.hours < 12.0


func _scatter(at: Vector3, way: Vector3, count: int, size: float, color: Color, push: float, heavy: float) -> void:
	for i: int in roundi(count * amount):
		var out := Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		var up: float = randf_range(0.5, 1.15) * push
		bits.throw(at + out * 0.16 + Vector3.UP * 0.03, way * randf_range(0.15, 0.5) + out * push + Vector3.UP * up,
				size * randf_range(0.6, 1.4), color * randf_range(0.85, 1.12), heavy)
