class_name TargetDisc
extends AnimatableBody3D
## Straw disc with painted rings. Counts the hits; may swing to and fro.

signal hit_ring(points: int)

@export var radius: float = 0.62
@export var swing: float = 0.0
@export var swing_seconds: float = 5.0

const RINGS: Array[Color] = [Color(0.70, 0.62, 0.42, 0.3), Color(0.12, 0.14, 0.16, 0.3), Color(0.42, 0.06, 0.04, 0.3), Color(0.78, 0.55, 0.12, 0.3)]

var _home := Vector3.ZERO
var _time: float = 0.0
## Still trembles from a hit, 1 to 0.
var _rocks: float = 0.0


func _ready() -> void:
	sync_to_physics = false
	add_to_group(Hit.GROUP)
	_home = position
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0, -0.11), Vector3(0, 0, 0.11), radius, radius, 20, Color(0.52, 0.40, 0.19, 0.1))
	for i: int in RINGS.size():
		sketch.disc(Vector3(0, 0, 0.112 + i * 0.004), Vector3.BACK, radius * (1.0 - i * 0.25), 24, RINGS[i])
	BuildingParts.add_mesh(self, sketch)
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius
	disc.height = 0.22
	shape.shape = disc
	shape.rotation.x = PI * 0.5
	add_child(shape)


func _process(delta: float) -> void:
	if _rocks > 0.0:
		_rocks = maxf(_rocks - delta * 1.6, 0.0)
		rotation.x = 0.16 * _rocks * _rocks * sin(_rocks * 24.0)


func _physics_process(delta: float) -> void:
	if swing > 0.0:
		_time += delta
		position = _home + basis.x * swing * sin(_time * TAU / swing_seconds)


func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	if global_position.distance_to(at) > reach + 1.0:
		return []
	var spot: HitSpot = HitSpot.make(self, global_position + Vector3.DOWN * radius, radius * 0.6, radius * 2.0)
	spot.living = false
	return [spot]


func take_hit(_hit: Hit) -> StringName:
	_rocks = 1.0
	return &"straw"


## Called by a missile that sticks here.
func arrow_hit(point: Vector3, missile: Node3D) -> void:
	missile.reparent(self)
	var local: Vector3 = to_local(point)
	var points: int = clampi(4 - floori(Vector2(local.x, local.y).length() / radius * 4.0), 1, 4)
	hit_ring.emit(points)
