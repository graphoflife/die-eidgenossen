class_name Missile
extends Node3D
## An arrow or a bolt on its way. Falls, drifts with the wind, sticks where it
## hits. Whatever has a method arrow_hit(point, missile) is told.

signal arrived(what: Object, point: Vector3)

@export var gravity: float = 9.8
## How strongly the air slows it, per metre.
@export var drag: float = 0.0035
## How quickly the wind carries it along, per second.
@export var wind_share: float = 0.35
@export var life_seconds: float = 90.0

var velocity := Vector3.ZERO
var stuck: bool = false

var _query := PhysicsRayQueryParameters3D.new()


func launch(from: Vector3, way: Vector3, short: bool, exclude: Array[RID]) -> void:
	add_child(Tools.arrow(short))
	velocity = way
	global_transform = Skill.pointing(from, way, Vector3.DOWN)
	_query.exclude = exclude
	_query.collide_with_areas = false
	get_tree().create_timer(life_seconds).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	if stuck:
		return
	velocity.y -= gravity * delta
	velocity -= velocity * velocity.length() * drag * delta
	var wind := Vector3(Weather.wind.x, 0, Weather.wind.y)
	velocity += (wind - velocity * Vector3(1, 0, 1)).limit_length(wind.length()) * wind_share * delta
	_query.from = global_position
	_query.to = global_position + velocity * delta + velocity.normalized() * 0.3
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty():
		global_transform = Skill.pointing(global_position + velocity * delta, velocity, Vector3.DOWN)
		if global_position.y < -80.0:
			queue_free()
		return
	stuck = true
	var body: Node = hit.collider
	# The point goes in a hand's breadth.
	global_transform = Skill.pointing(hit.position - velocity.normalized() * 0.62, velocity, Vector3.DOWN)
	SkillSounds.play(self, &"chop", hit.position, -2.0, 0.75)
	if body.has_method("arrow_hit"):
		body.call("arrow_hit", hit.position, self)
	arrived.emit(body, hit.position)
