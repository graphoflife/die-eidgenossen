class_name HangingTarget
extends AnimatableBody3D
## Something that hangs on a cord and answers an arrow or a blow: a jug breaks
## and a new one hangs there soon, a bell rings, a sack swings.

enum Kind {JUG, BELL, SACK}

@export var kind: Kind = Kind.JUG
@export var cord: float = 0.8
## Seconds until a new jug hangs there.
@export var again_after: float = 5.0
## How far a jug or sack swings by itself, radians.
@export var idles: float = 0.12

## So many shards fly from a jug.
const SHARDS: int = 9
const CLAY := Color(0.52, 0.24, 0.12, 0.0)

const RADIUS: Array[float] = [0.17, 0.20, 0.24]

var _swing := Vector2.ZERO
var _speed := Vector2.ZERO
var _time: float = 0.0
var _gone: float = 0.0
var _shape := CollisionShape3D.new()
var _model := Node3D.new()


## The node stands where the cord is tied.
func _ready() -> void:
	sync_to_physics = false
	add_to_group(Hit.GROUP)
	_time = position.x * 1.7
	var sketch := MeshSketch.new()
	var iron := MeshSketch.new()
	var foot: float = -cord
	sketch.stick(Vector3.ZERO, Vector3(0, foot, 0), 0.006, 0.006, 5, Tools.LEATHER)
	match kind:
		Kind.JUG:
			var rings: Array[Vector2] = [Vector2(0.0, 0.05), Vector2(-0.05, 0.05), Vector2(-0.12, 0.13), Vector2(-0.22, 0.16), Vector2(-0.32, 0.12), Vector2(-0.38, 0.08)]
			for i: int in rings.size() - 1:
				sketch.stick(Vector3(0, foot + rings[i].x, 0), Vector3(0, foot + rings[i + 1].x, 0), rings[i].y, rings[i + 1].y, 14, CLAY, true)
		Kind.BELL:
			var rings: Array[Vector2] = [Vector2(0.0, 0.03), Vector2(-0.04, 0.08), Vector2(-0.20, 0.11), Vector2(-0.30, 0.15), Vector2(-0.34, 0.19)]
			for i: int in rings.size() - 1:
				iron.stick(Vector3(0, foot + rings[i].x, 0), Vector3(0, foot + rings[i + 1].x, 0), rings[i].y, rings[i + 1].y, 16, Color(0.52, 0.38, 0.16), true)
		Kind.SACK:
			const LINEN := Color(0.60, 0.50, 0.33, 0.35)
			var rings: Array[Vector2] = [Vector2(0.0, 0.04), Vector2(-0.06, 0.06), Vector2(-0.16, 0.19), Vector2(-0.40, 0.23), Vector2(-0.58, 0.18), Vector2(-0.64, 0.08)]
			for i: int in rings.size() - 1:
				sketch.stick(Vector3(0, foot + rings[i].x, 0), Vector3(0, foot + rings[i + 1].x, 0), rings[i].y, rings[i + 1].y, 12, LINEN, true)
	add_child(_model)
	_model.add_child(Tools.assemble(iron, sketch, Color(0.60, 0.44, 0.18), 0.35))
	var ball := SphereShape3D.new()
	ball.radius = RADIUS[kind]
	_shape.shape = ball
	_shape.position.y = foot - [0.20, 0.20, 0.34][kind]
	add_child(_shape)


func _physics_process(delta: float) -> void:
	_time += delta
	if _gone > 0.0:
		_gone -= delta
		if _gone <= 0.0:
			_model.visible = true
			_shape.disabled = false
	# A pendulum that slowly comes to rest.
	_speed -= _swing * 9.8 / (cord + 0.3) * delta
	_speed *= exp(-0.55 * delta)
	_swing += _speed * delta
	var idle: float = 0.0 if kind == Kind.BELL else idles * sin(_time * 1.9)
	rotation = Vector3(_swing.y, 0.0, _swing.x + idle)


func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	if _gone > 0.0 or global_position.distance_to(at) > reach + 1.5:
		return []
	var spot: HitSpot = HitSpot.make(self, _shape.global_position + Vector3.DOWN * RADIUS[kind], RADIUS[kind], RADIUS[kind] * 2.0)
	spot.living = false
	return [spot]


func take_hit(hit: Hit) -> StringName:
	var local: Vector3 = hit.way
	_speed += Vector2(local.x, -local.z) * 2.6 * clampf(hit.strength, 0.5, 2.0)
	match kind:
		Kind.JUG:
			_model.visible = false
			_shape.set_deferred(&"disabled", true)
			_gone = again_after
			_burst(hit.way)
			if hit.missile != null:
				hit.missile.visible = false
			return &"clay"
		Kind.BELL:
			SkillSounds.play(self, &"chapel_bell", hit.at, 4.0, 1.5)
			if hit.missile != null:
				hit.missile.visible = false
			return &"iron"
	return &"straw"


## The shards fly on with the blow and lie on the ground for a while.
func _burst(way: Vector3) -> void:
	var middle: Vector3 = _shape.global_position
	var parent: Node = get_parent()
	for i: int in SHARDS:
		var out := Vector3(randf_range(-1, 1), randf_range(-0.6, 1.0), randf_range(-1, 1)).normalized()
		var piece: LoosePiece = LoosePiece.shard(randf_range(0.09, 0.17), Color(CLAY.lightened(randf() * 0.12), 1.0))
		parent.add_child(piece)
		piece.global_position = middle + out * RADIUS[Kind.JUG] * 0.8
		piece.linear_velocity = out * randf_range(1.2, 2.6) + way.normalized() * randf_range(1.0, 3.5) + Vector3.UP * 0.8
		piece.angular_velocity = Vector3(randf(), randf(), randf()) * 14.0


## An arrow stays in the sack.
func arrow_hit(_point: Vector3, missile: Node3D) -> void:
	missile.reparent(_model)
