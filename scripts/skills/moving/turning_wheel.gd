class_name TurningWheel
extends AnimatableBody3D
## A lying wheel with arms that sweep over the ground and push everybody away.
## Anything heavy between the arms stops it, and it goes on when that is gone.

signal jammed(by: HeavyThing)
signal freed

const GROUP: StringName = &"turning_wheels"

@export var arms: int = 3
@export var radius: float = 3.6
## Arms: lower edge and height, metres above the middle.
@export var low: float = 0.55
@export var tall: float = 0.75
## Radians a second, above 0 = against the clock seen from above.
@export var pace: float = -1.25
@export var shoves: float = 7.0
## Stopped, it springs back until no arm stands across this way out: its direction from the
## middle, radians like the arms, and half the angle that has to be free. 0 = it stays as it is.
@export var way_out: float = PI * 0.5
@export var way_free: float = 0.0
@export var springs: float = 2.4

var stopped_by: HeavyThing

var _now: float = 0.0
## Where the arms were when they met the thing: it is in the way as long as it lies there.
var _met_at: float = 0.0
## Radians it still has to go back.
var _goes_back: float = 0.0
var _creaks: float = 0.0
var _shaken: float = 0.0
var _hurt: Dictionary = {}
var _clock: float = 0.0


func _ready() -> void:
	sync_to_physics = false
	add_to_group(GROUP)
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0, 0), Vector3(0, low + tall + 0.35, 0), 0.24, 0.20, 12, BuildingParts.OLD_LOG, true)
	for i: int in arms:
		var turn := Basis(Vector3.UP, TAU * i / arms)
		var middle := Vector3(0, low + tall * 0.5, radius * 0.5)
		sketch.box(turn * middle, Vector3(0.10, tall, radius), BuildingParts.PLANK, turn)
		sketch.box(turn * Vector3(0, low + tall * 0.5, radius - 0.15), Vector3(0.18, tall + 0.10, 0.16), BuildingParts.OLD_LOG, turn)
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = Vector3(0.16, tall, radius)
		shape.shape = form
		shape.transform = Transform3D(turn, turn * middle)
		add_child(shape)
	BuildingParts.add_mesh(self, sketch)


func is_stopped() -> bool:
	return stopped_by != null


func _physics_process(delta: float) -> void:
	_clock += delta
	_shaken = maxf(_shaken - delta * 1.5, 0.0)
	var by: HeavyThing = _in_the_way()
	if by != stopped_by:
		if by != null:
			SkillSounds.play(self, &"tools/log_lands", by.global_position, 3.0, 0.85)
			SkillSounds.play(self, &"tools/tree_creak", global_position, 0.0, 1.05)
			_shaken = 1.0
			if stopped_by == null:
				_met_at = rotation.y
				_goes_back = _to_free_way()
			stopped_by = by
			jammed.emit(by)
		else:
			stopped_by = null
			freed.emit()
	_now = move_toward(_now, 0.0 if is_stopped() else pace, delta * (30.0 if is_stopped() else 1.5))
	rotate_y(_now * delta)
	if is_stopped():
		var back: float = minf(_goes_back, springs * delta)
		_goes_back -= back
		rotate_y(-back * signf(pace))
		return
	_creaks -= delta * absf(_now)
	if _creaks < 0.0:
		_creaks = TAU / arms
		SkillSounds.play(self, &"tools/tree_creak", global_position + Vector3.UP, -10.0, 1.2)
	_shove()


## Radians against its turning until all arms are clear of the way out.
func _to_free_way() -> float:
	var most: float = 0.0
	for i: int in arms:
		var off: float = angle_difference(way_out, rotation.y + TAU * i / arms) * signf(pace)
		if absf(off) < way_free:
			most = maxf(most, off + way_free)
	return most


## The first heavy thing that an arm is about to meet.
func _in_the_way() -> HeavyThing:
	var stands: float = global_rotation.y + (angle_difference(rotation.y, _met_at) if is_stopped() else 0.0)
	for node: Node in get_tree().get_nodes_in_group(HeavyThing.GROUP):
		var one := node as HeavyThing
		var to: Vector3 = one.global_position - global_position
		if Vector2(to.x, to.z).length() > radius + 3.5 or one.top() < global_position.y + low + 0.04 or to.y - one.half_along(Vector3.UP) > low + tall:
			continue
		# What hangs on the hoist only gets a knock.
		for i: int in arms:
			var turn: float = stands + TAU * i / arms + 0.035 * signf(pace)
			var way := Vector3(sin(turn), 0, cos(turn))
			for step: int in 7:
				var at: Vector3 = global_position + way * radius * (0.28 + 0.12 * step)
				at.y = clampf(one.global_position.y, global_position.y + low, global_position.y + low + tall)
				if one.far_from(at) < 0.10:
					return one
	return null


func _shove() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var to: Vector3 = player.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > radius + 0.2 or to.y > low + tall or to.y < -1.0 or (_hurt.has(player) and _clock - float(_hurt[player]) < 0.7):
		return
	for i: int in arms:
		var turn: float = global_rotation.y + TAU * i / arms
		var way := Vector3(sin(turn), 0, cos(turn))
		var before: Vector3 = Vector3.UP.cross(way) * signf(pace)
		var ahead: float = flat.dot(before)
		if flat.dot(way) > 0.0 and ahead > -0.25 and ahead < 0.55:
			_hurt[player] = _clock
			player.stagger(0.45, before * shoves + Vector3.UP * 1.5)
			SkillSounds.play(self, &"arms/blunt", player.global_position + Vector3.UP, 0.0, 0.9)
			Rumble.hit(0.6)
			return
