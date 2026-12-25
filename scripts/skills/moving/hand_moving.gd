class_name HandMoving
extends Skill
## Heavy things by hand: the stick pushes, pulls and turns, one button tips the
## thing over, one heaves it onto something as high as the hip. The thing leads
## and the body follows it, so nobody is ever pushed through a wall.

signal moved(what: StringName)

@export var push_pace: float = 3.0
@export var pull_pace: float = 2.3
@export var stone_pace: float = 1.7
@export var turn_pace: float = 1.5
@export var heave_seconds: float = 0.55
## From the chest to the thing, metres.
@export var arm: float = 0.44
## The body is so far behind: the hands let go.
@export var lets_go_at: float = 1.3
## So far from its surface one can take hold; the hands do the rest.
const REACH: float = 1.25
## Edges up to this height are no hindrance, metres.
const EDGE: float = 0.16
## How quickly it lies as the ground lies, per second.
const LIES_DOWN: float = 9.0
const LEVER_LONG: float = 1.7
const GRAVITY: float = 9.8

var thing: HeavyThing

## Side one stands at, in the thing's own space; round things have none.
var _side := Vector3.ZERO
## Where the hands are on it, in its own space.
var _place := Vector3.ZERO
var _ahead := Vector3.FORWARD
var _heaves: float = -1.0
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _time: float = 0.0
var _scrape: float = 0.0
var _lost: float = 0.0
var _lever: Node3D
var _strain: float = 0.0
var _off: bool = false


func _init(what: HeavyThing = null) -> void:
	thing = what


## Shows what can be taken and takes it, called by the things themselves every picture.
static func offer(who: Player, one: HeavyThing) -> bool:
	if who == null or not who.is_walking() or who.hands.free_hands() < 2 or who.moves.busy() or Talking.has_button():
		return false
	var ahead: Vector3 = -(who.get_node(^"Body") as Node3D).global_basis.z
	if HeavyThing.nearest(who.get_tree(), who.global_position + Vector3.UP * 0.7, ahead, REACH) != one or one.top() < who.global_position.y + 0.2:
		return false
	Prompt.offer("Take hold", &"interact", one.global_position + Vector3.UP * minf(one.half_along(Vector3.UP), 1.0))
	if Input.is_action_just_pressed(&"interact"):
		who.take_up(HandMoving.new(one))
	return true


func hints() -> Array:
	var all: Array = [[&"move_forward", "push, pull, turn"], [&"use", "tip over"]]
	if thing != null and HeavyThing.KINDS[thing.kind].heave > 0.0:
		all.append([&"jump", "heave up"])
	all.append([&"interact", "let go"])
	return all


func holds_body() -> bool:
	return true


func _begin() -> void:
	# Further back, or one only sees the own back.
	rig.set("extra_distance", 1.5)
	thing.be_held(self, figure)
	thing.physics_material_override.friction = 0.0
	player.add_collision_exception_with(thing)
	thing.show_line(true)
	_find_side()
	if thing.kind == HeavyThing.Kind.STONE:
		var wood := MeshSketch.new()
		wood.stick(Vector3(0, -0.35, 0), Vector3(0, LEVER_LONG - 0.35, 0), 0.026, 0.034, 8, BuildingParts.CUT_WOOD, true)
		_lever = Tools.assemble(null, wood)
		_lever.top_level = true
		add_child(_lever)
	sound(&"gear", thing.global_position, -4.0, 0.8)


func _end() -> void:
	rig.set("extra_distance", 0.0)
	if not is_instance_valid(thing):
		return
	if thing.freeze:
		thing.freeze = false
	thing.physics_material_override.friction = thing.rubs()
	thing.show_line(false)
	thing.be_let_go()
	# Whoever still touches it would be thrown out by the physics: a moment later.
	var body: Player = player
	var it: HeavyThing = thing
	player.get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_instance_valid(body) and is_instance_valid(it):
			body.remove_collision_exception_with(it))


## Square things are held at the face one stands at, round ones from anywhere.
func _find_side() -> void:
	var local: Vector3 = thing.global_transform.affine_inverse() * (player.global_position + Vector3.UP * 0.6)
	_side = Vector3.ZERO
	if thing.is_round() and thing.stands() or thing.kind == HeavyThing.Kind.STONE:
		_place = Vector3.ZERO
		_ahead = _flat(thing.global_position - player.global_position)
		return
	var half: Vector3 = thing.size * 0.5
	var best: float = -INF
	for axis: int in 3:
		var world: Vector3 = thing.global_basis[axis]
		if absf(world.y) > 0.7:
			continue
		var over: float = absf(local[axis]) - half[axis]
		if over > best:
			best = over
			_side = Vector3.ZERO
			_side[axis] = -signf(local[axis])
	if thing.is_round():
		_place = Vector3(0, clampf(local.y, -half.y * 0.85, half.y * 0.85), 0) if absf(_side.y) < 0.5 else Vector3.ZERO
		var roll: Vector3 = thing.global_basis.y
		_ahead = _flat(thing.global_transform * _place - player.global_position)
		if absf(_side.y) < 0.5:
			_ahead = _flat(_ahead - roll * _ahead.dot(roll))
		else:
			_ahead = _flat(roll * _side.y)
		_side = Vector3.ZERO
		return
	_place = local.clamp(-half * 0.85, half * 0.85)
	for axis: int in 3:
		if _side[axis] != 0.0 or absf(thing.global_basis[axis].y) > 0.7:
			_place[axis] = 0.0
	_ahead = _flat(thing.global_basis * _side)


static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3.FORWARD


func _work(delta: float) -> void:
	if not is_instance_valid(thing):
		_leave()
		return
	_time += delta
	if _heaves < 0.0 and _time > 0.2:
		if Input.is_action_just_pressed(&"interact"):
			_leave()
			return
		if Input.is_action_just_pressed(&"jump"):
			_heave()
		elif pressed() and Gear.listens():
			_tip()
			return
	_pose(delta)


func _wait(_delta: float) -> void:
	_leave()


func _leave() -> void:
	if not _off:
		_off = true
		player.put_away.call_deferred()


func _physics_process(delta: float) -> void:
	if _off or player == null or not is_instance_valid(thing):
		return
	if _heaves >= 0.0:
		_carry_up(delta)
		return
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	var wish: Vector3 = Basis(Vector3.UP, rig.rotation.y) * Vector3(stick.x, 0.0, -stick.y)
	if _side != Vector3.ZERO:
		_ahead = _flat(thing.global_basis * _side)
	var right: Vector3 = _ahead.cross(Vector3.UP)
	var along: float = wish.dot(_ahead)
	var aside: float = wish.dot(right)
	along = 0.0 if absf(along) < 0.25 else along
	aside = 0.0 if absf(aside) < 0.30 else aside
	var pace: float = stone_pace * (0.65 + 0.35 * absf(sin(_time * 4.2))) if thing.kind == HeavyThing.Kind.STONE else (push_pace if along > 0.0 else pull_pace)
	var where: Vector3 = _stand()
	var behind: Vector3 = (where - player.global_position) * Vector3(1, 0, 1)
	# It waits for a body that cannot come along.
	pace *= clampf(1.4 - behind.length() * 1.8, 0.0, 1.0)
	var goal: Vector3 = _ahead * along * pace
	var now: Vector3 = thing.linear_velocity
	var flat: Vector3 = Vector3(now.x, 0, now.z).lerp(goal, 1.0 - exp(-14.0 * delta))
	thing.linear_velocity = Vector3(flat.x, maxf(now.y, _over_edge(flat)), flat.z)
	# The stick to the right walks to the right around it.
	var turn: float = aside * turn_pace / maxf(1.0, thing.size[thing.size.max_axis_index()] * 0.5)
	_spin(flat, turn, delta)
	if _side == Vector3.ZERO:
		_ahead = _ahead.rotated(Vector3.UP, turn * delta)
	_strain = lerpf(_strain, clampf(Vector3(now.x, 0, now.z).dot(_ahead) / push_pace, -1.0, 1.0), 1.0 - exp(-8.0 * delta))
	var walks: Vector3 = Vector3(now.x, 0, now.z) + behind * 7.0
	player.speed_limit = 4.5
	player.led = (walks / minf(player.walk_speed, 4.5)).limit_length(1.0)
	if player.led.length() < 0.01:
		player.led = _ahead * 0.0001
	player.facing = atan2(-_ahead.x, -_ahead.z)
	_lost = _lost + delta if behind.length() > lets_go_at or absf(thing.global_position.y - thing.half_along(Vector3.UP) - player.global_position.y) > 1.1 else 0.0
	if _lost > 0.35:
		_leave()
	_grate(flat.length() + absf(turn) * 0.5, delta)


## The end of a plank or a doorstep stops nobody: the front edge is lifted onto it.
func _over_edge(flat: Vector3) -> float:
	if flat.length() < 0.2 or thing.is_round() and not thing.stands() or thing.kind == HeavyThing.Kind.STONE:
		return -INF
	var way: Vector3 = flat.normalized()
	var low: float = thing.global_position.y - thing.half_along(Vector3.UP)
	var tip: Vector3 = thing.global_position + way * (thing.half_along(way) + 0.08)
	var from := Vector3(tip.x, low + EDGE + 0.02, tip.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * EDGE, player.collision_mask, [thing.get_rid(), player.get_rid()])
	var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return 1.1 if not seen.is_empty() and seen.normal.y > 0.7 else -INF


## Round things roll over the ground, the others only turn.
func _spin(flat: Vector3, turn: float, delta: float) -> void:
	var goal := Vector3.UP * turn
	if thing.is_round() and not thing.stands() or thing.kind == HeavyThing.Kind.STONE:
		var roll: Vector3 = Vector3.UP.cross(flat) / (thing.size.x * 0.5)
		if thing.kind != HeavyThing.Kind.STONE:
			roll = thing.global_basis.y * roll.dot(thing.global_basis.y)
		thing.angular_velocity = goal + roll
	else:
		var up: Vector3 = _upper_side()
		var under: Vector3 = _under()
		var now: Vector3 = thing.angular_velocity
		if under == Vector3.ZERO:
			thing.angular_velocity = Vector3(now.x, 0, now.z) * exp(-4.0 * delta) + goal
		else:
			thing.angular_velocity = up.cross(under) * LIES_DOWN + goal


## The side that looks up, in the world.
func _upper_side() -> Vector3:
	var best := Vector3.UP
	var most: float = 0.0
	for axis: int in 3:
		var side: Vector3 = thing.global_basis[axis]
		if absf(side.y) > most:
			most = absf(side.y)
			best = side * signf(side.y)
	return best


## How the ground lies below it, ZERO = it hangs over an edge.
func _under() -> Vector3:
	var from: Vector3 = thing.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (thing.half_along(Vector3.UP) + 0.5), player.collision_mask, [thing.get_rid(), player.get_rid()])
	var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return seen.normal if not seen.is_empty() and seen.normal.y > 0.7 else Vector3.ZERO


## Where the feet belong now.
func _stand() -> Vector3:
	var at: Vector3 = thing.global_transform * _place
	return at - _ahead * (thing.half_along(_ahead) + arm)


func _grate(pace: float, delta: float) -> void:
	_scrape -= delta * pace
	if _scrape < 0.0 and pace > 0.3:
		_scrape = 0.85
		SkillSounds.play(self, &"creak" if thing.kind == HeavyThing.Kind.CART else (&"step_stone" if thing.kind == HeavyThing.Kind.STONE else &"clay_slide"), thing.global_position, -9.0, randf_range(0.62, 0.78))


# --- Over it goes ----------------------------------------------------------------------

## A push at the top, the rest does its weight.
func _tip() -> void:
	var up: float = thing.half_along(Vector3.UP)
	var half: float = thing.half_along(_ahead)
	var whole: float = up * up + half * half
	var rise: float = sqrt(whole) - up
	var quick: float = maxf(sqrt(2.0 * GRAVITY * rise / (whole * 4.0 / 3.0)) * 1.16, 0.7)
	thing.physics_material_override.friction = 1.0
	thing.angular_velocity = Vector3.UP.cross(_ahead) * quick
	thing.linear_velocity = thing.angular_velocity.cross(Vector3.UP * up - _ahead * half)
	sound(&"breath_out", player.global_position + Vector3.UP * 1.5, 0.0, 0.9)
	Rumble.hit(0.5)
	moved.emit(&"tip")
	_leave()


## Onto a step, a crate or a cart in front of it.
func _heave() -> void:
	var most: float = HeavyThing.KINDS[thing.kind].heave
	var low: float = thing.global_position.y - thing.half_along(Vector3.UP)
	var half: float = thing.half_along(_ahead)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var place := Vector3.INF
	for far: float in [0.25, 0.5, 0.8]:
		var above: Vector3 = Vector3(thing.global_position.x, low + most + 0.1, thing.global_position.z) + _ahead * (half + far)
		var down := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * (most - 0.1))
		down.exclude = [thing.get_rid(), player.get_rid()]
		var seen: Dictionary = space.intersect_ray(down)
		if seen.is_empty() or seen.normal.y < 0.8:
			continue
		var below := seen.collider as HeavyThing
		place = Vector3(below.global_position.x, seen.position.y, below.global_position.z) if below != null else Vector3(thing.global_position.x, seen.position.y, thing.global_position.z) + _ahead * (far + half * 2.0)
		break
	if place == Vector3.INF or not _has_room(place, space):
		sound(&"breath_out", player.global_position + Vector3.UP * 1.5, -6.0, 0.8)
		return
	_from = thing.global_transform
	_to = Transform3D(_from.basis, place + Vector3.UP * (thing.half_along(Vector3.UP) + 0.01))
	thing.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	thing.freeze = true
	_heaves = 0.0
	player.led = _ahead * 0.0001
	sound(&"breath_out", player.global_position + Vector3.UP * 1.5, 0.0, 0.8)


func _has_room(foot: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var room := PhysicsShapeQueryParameters3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(thing.half_along(Vector3.RIGHT), thing.half_along(Vector3.UP), thing.half_along(Vector3.BACK)) * 1.6
	room.shape = form
	room.transform.origin = foot + Vector3.UP * (thing.half_along(Vector3.UP) + 0.06)
	room.exclude = [thing.get_rid(), player.get_rid()]
	return space.intersect_shape(room, 1).is_empty()


## First up, then over the edge.
func _carry_up(delta: float) -> void:
	_heaves += delta / heave_seconds
	var up: float = smoothstep(0.0, 0.62, _heaves)
	var over: float = smoothstep(0.45, 1.0, _heaves)
	var at: Vector3 = _from.origin.lerp(_to.origin, over)
	at.y = lerpf(_from.origin.y, _to.origin.y + 0.10, up) - 0.10 * smoothstep(0.85, 1.0, _heaves)
	thing.global_transform = Transform3D(_from.basis, at)
	if _heaves >= 1.0:
		thing.freeze = false
		thing.linear_velocity = Vector3.ZERO
		thing.angular_velocity = Vector3.ZERO
		SkillSounds.play(self, &"land_wood", at, 0.0, 0.7)
		Rumble.landing(4.0)
		moved.emit(&"heave")
		_leave()


# --- Looks --------------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var chest: Vector3 = figure.global_transform.affine_inverse() * thing.near_point(player.global_position + Vector3.UP * 1.05)
	var high: float = clampf(chest.y, 0.70, 1.20)
	var far: float = clampf(-chest.z, 0.26, 0.62)
	if _heaves >= 0.0:
		high = lerpf(0.75, 1.45, smoothstep(0.0, 0.6, _heaves))
		far = lerpf(0.40, 0.66, smoothstep(0.3, 1.0, _heaves))
	if _lever != null:
		var pry: float = 0.25 * sin(_time * 8.4) * absf(_strain)
		var tool := Skill.pointing(Vector3(0.10, 0.95 + 0.15 * pry, -0.22), Vector3(-0.05, -0.75 - pry, -0.85), Vector3.UP)
		hold(tool, 0.05, 0.42)
		_lever.global_transform = out(tool)
		return
	var grips: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		grips.append(Skill.pointing(Vector3(side * 0.24, high, -far), Vector3(side * 0.25, 1.0, 0.15), Vector3.FORWARD))
	motion.grips = grips
	motion.grip_weight = motion.grip_weight.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
