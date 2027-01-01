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

## &"arrow" or &"bolt": strikes whatever it meets, see Hit. &"" = only sticks.
var tool: StringName = &"arrow"
var strength: float = 1.2
var fells: bool = false
## Forgives a near miss of people and animals by so much, metres.
var width: float = 0.0
## Who shot it and is never met.
var by: Object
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
	var wind: Vector3 = Vector3(Weather.wind.x, 0, Weather.wind.y) * TerrainShape.shared().wind_share()
	velocity += (wind - velocity * Vector3(1, 0, 1)).limit_length(wind.length()) * wind_share * delta
	_query.from = global_position
	_query.to = global_position + velocity * delta + velocity.normalized() * 0.3
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if tool != &"":
		var met: Hit = HitFinder.on_the_way(self, _query.from, _query.to, width, by)
		if met != null and (hit.is_empty() or met.at.distance_to(_query.from) < (hit.position as Vector3).distance_to(_query.from)):
			_meet(HitFinder.thing(met), met.at, -velocity.normalized(), met.key)
			return
	if hit.is_empty():
		global_transform = Skill.pointing(global_position + velocity * delta, velocity, Vector3.DOWN)
		if global_position.y < -80.0:
			queue_free()
		return
	_meet(hit.collider, hit.position, hit.normal, null)


func _meet(what: Object, point: Vector3, out: Vector3, key: Variant) -> void:
	stuck = true
	# The point goes in a hand's breadth.
	global_transform = Skill.pointing(point - velocity.normalized() * 0.62, velocity, Vector3.DOWN)
	if tool != &"":
		var it: Hit = Hit.make(tool, strength, velocity, point, by as Node3D)
		it.out = out
		it.key = key
		it.missile = self
		it.fells = fells
		if it.on(what) == Hit.MISSED:
			# Dodged: it flies on.
			stuck = false
			by = what
			return
	else:
		SkillSounds.play(self, &"arms/arrow_wood", point)
	if what.has_method(&"arrow_hit"):
		what.call(&"arrow_hit", point, self)
	elif Hit.answers(what) is Figure:
		# It goes on with the body.
		global_position = point - velocity.normalized() * 0.62
		reparent((Hit.answers(what) as Figure).chest())
	elif Hit.answers(what) is LifeKind:
		visible = false
	arrived.emit(what, point)
