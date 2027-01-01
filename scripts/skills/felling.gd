class_name Felling
extends Skill
## Work with the axe: fell a tree, limb it, cut it into logs. Hold the use key
## to lift the axe, let go at the top. Aim key: read the tree. Which cut it is
## depends only on where one stands: notch on the side to which it shall fall,
## then the back cut from the other side.

signal felled(tree: FallingTree, miss: float)
signal hit_by_tree

## Share of a trunk 60 cm thick that one good blow takes: notch and back cut.
@export var notch_bite: float = 0.046
@export var back_bite: float = 0.058
@export var across_bite: float = 0.15
@export var effort_good: float = 0.050
@export var effort_bad: float = 0.085
## The trunk is reached from so far, measured from its bark, metres.
@export var reach: float = 1.35
@export var stands_off: float = 0.80
@export var notch_enough: float = 0.24
@export var notch_too_deep: float = 0.44

enum Job {NONE, STANDING, LIMBS, ACROSS}

var job: Job = Job.NONE
var swing := HeavySwing.new()
var _air_moves: bool = false
## The tree in work, or a tree of the forest that nobody has touched yet.
var tree: FallingTree
var candidate: StandingTrees.One
## A stake to be hit by the falling tree, INF = none.
var stake := Vector3.INF

var _axe: Node3D
var _marks := FellingMarks.new()
var _survival: Survival
## Level direction from the trunk to the player at the start of the blow.
var _side := Vector3.BACK
var _bundle: Variant = null
var _blows: int = 0
var _said: Dictionary = {}
var _caught: bool = false
var _brushed: bool = false
## Where the axe works; stays the same from the stroke on.
var _target := Vector4.ZERO
var _reading: float = 0.0


func hints() -> Array:
	return [[&"use", "hold to swing the axe"], [&"aim", "read the tree"], [&"put_away", "put away"]]


func sounds() -> Array[StringName]:
	return [&"arms/swish_heavy", &"arms/clack", &"tools/axe_wood", &"tools/axe_out", &"tools/branch", &"tools/leaves", &"tools/log_lands", &"tools/tree_creak", &"tools/tree_crack", &"tools/tree_lands"]


func _begin() -> void:
	_axe = CraftTools.axe()
	close_around(_axe, -0.17, 0.04)
	_axe.top_level = true
	add_child(_axe)
	add_child(_marks)
	_survival = player.get_node("Survival")


func _end() -> void:
	swing.stop()
	if is_instance_valid(tree):
		_leave(tree)


func _wait(_delta: float) -> void:
	swing.stop()
	hud.spread = -1.0


func _work(delta: float) -> void:
	if not swing.busy():
		_find_work()
	var reads: bool = Input.is_action_pressed(&"aim") and not swing.busy() and job in [Job.NONE, Job.STANDING]
	_reading = move_toward(_reading, 1.0 if reads else 0.0, delta * 5.0)
	_read_tree(reads)
	player.speed_limit = player.walk_speed * (0.55 if reads else 1.0)
	var struck: bool = swing.advance(delta, held(), job != Job.NONE and not reads)
	if swing.state == HeavySwing.State.STRIKE and not _air_moves:
		var row: Array = ArmsSounds.swish(&"axe")
		SwingAir.at(self, row[0], player.global_position + Vector3.UP * 1.3, float(row[1]) + lerpf(-8.0, 0.0, clampf(swing.power, 0.0, 1.0)), row[2], swing.strike_seconds - SwingAir.BEFORE_HIT)
	_air_moves = swing.state == HeavySwing.State.STRIKE
	hud.spread = swing.ring()
	player.rooted = swing.busy()
	player.facing = NAN
	if swing.busy():
		_stand_right(delta)
	elif job == Job.NONE and pressed():
		_say_once("fell_nothing", 3.0)
	if struck:
		_strike()
	_pose(delta)
	_watch_tree()
	if job == Job.NONE and not swing.busy():
		_offer_hook()


# --- What the axe can reach -------------------------------------------------------

func _find_work() -> void:
	job = Job.NONE
	candidate = null
	_bundle = null
	# Eyes on the tree that is coming down, or nobody would see the danger.
	if is_instance_valid(tree) and tree.state != FallingTree.State.STANDING and not tree.is_down():
		return
	var at: Vector3 = player.global_position
	var nearest: float = INF
	for one: Node in get_tree().get_nodes_in_group(FallingTree.GROUP):
		var cut := one as FallingTree
		var far: float = _distance_to(cut, at)
		if far < reach and far < nearest:
			nearest = far
			_take(cut)
	if nearest < INF:
		if tree.state == FallingTree.State.STANDING:
			job = Job.STANDING
		elif tree.is_down():
			_find_on_lying(at)
		if job != Job.NONE:
			return
	var other: StandingTrees.One = StandingTrees.nearest(at, reach + 0.6)
	if other != null and StandingTrees.may_fell(other.foot()):
		candidate = other
		job = Job.STANDING
		PreparedTree.ahead(other)


func _distance_to(one: FallingTree, at: Vector3) -> float:
	if one.state == FallingTree.State.STANDING:
		return Vector2(at.x - one.foot().x, at.z - one.foot().z).length() - one.radius()
	if not one.is_down():
		return INF
	var p: Vector3 = one.point_at(one.height_near(at))
	return Vector2(at.x - p.x, at.z - p.z).length() - 0.2 if absf(p.y - at.y) < 1.6 else INF


func _find_on_lying(at: Vector3) -> void:
	var height: float = tree.height_near(at)
	_bundle = tree.bundle_near(height)
	if _bundle != null:
		job = Job.LIMBS
		return
	var mark: float = tree.next_mark()
	if not is_nan(mark) and tree.point_at(mark).distance_to(tree.point_at(height)) < 1.1:
		job = Job.ACROSS


func _take(one: FallingTree) -> void:
	if tree == one:
		return
	if is_instance_valid(tree):
		_leave(tree)
	tree = one
	_caught = false
	_brushed = false
	tree.began_to_fall.connect(_on_falling)
	tree.hung_up.connect(_on_hung)
	tree.came_down.connect(_on_down)


func _leave(one: FallingTree) -> void:
	one.began_to_fall.disconnect(_on_falling)
	one.hung_up.disconnect(_on_hung)
	one.came_down.disconnect(_on_down)


## Middle of the trunk where the axe works, and its radius.
func _wood() -> Vector4:
	if not swing.busy() or swing.state == HeavySwing.State.LIFT:
		_target = _look_for_wood()
	return _target


func _look_for_wood() -> Vector4:
	match job:
		Job.STANDING:
			if candidate != null:
				var up: Vector3 = candidate.place.basis.y.normalized()
				var middle: Vector3 = candidate.foot() + up * FallingTree.CUT_HEIGHT
				return Vector4(middle.x, middle.y, middle.z, 0.31 * candidate.place.basis.x.length())
			return _four(tree.heart(), tree.radius())
		Job.LIMBS:
			var height: float = clampf(tree.height_near(player.global_position), _bundle.from, _bundle.to)
			return _four(tree.point_at(height), tree.thickness(height))
		Job.ACROSS:
			return _four(tree.point_at(tree.next_mark()), tree.thickness(tree.next_mark()))
	return Vector4.ZERO


static func _four(at: Vector3, radius: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, radius)


# --- Reading ------------------------------------------------------------------------

## The axe hangs from the hand like a plumb line; the eye does the rest.
func _read_tree(reads: bool) -> void:
	if not reads:
		_marks.hide_all()
		return
	var at: Vector3 = player.global_position
	var foot := Vector3.INF
	var lean := Vector3.ZERO
	var tall: float = 12.0
	var way := Vector3.ZERO
	if job == Job.STANDING and candidate == null:
		foot = tree.foot()
		lean = tree.lean()
		tall = tree.foot().distance_to(tree.tip())
		if tree.notch != null:
			way = tree.would_fall() if tree.control() > 0.5 else tree.to_world(tree.notch.way)
	else:
		var other: StandingTrees.One = StandingTrees.nearest(at, 4.0)
		if other == null or not StandingTrees.may_fell(other.foot()):
			_marks.hide_all()
			return
		PreparedTree.ahead(other)
		foot = other.foot()
		lean = FallingTree.lean_of(other.place)
		tall = other.height()
	if way == Vector3.ZERO:
		way = Vector3(at.x - foot.x, 0, at.z - foot.z).normalized()
	_marks.point_out(foot, way, tall, lean)
	_say_once("fell_read", 5.0)


# --- The blow -----------------------------------------------------------------------

func _stand_right(delta: float) -> void:
	var wood: Vector4 = _wood()
	var middle := Vector3(wood.x, wood.y, wood.z)
	var at: Vector3 = player.global_position
	if swing.state == HeavySwing.State.LIFT:
		var away := Vector3(at.x - middle.x, 0, at.z - middle.z)
		if job != Job.STANDING:
			# Straight beside the lying trunk.
			var along: Vector3 = tree.way
			away -= along * away.dot(along)
		if away.length() > 0.05:
			_side = away.normalized()
	var off: float = stands_off if job == Job.STANDING else 0.52
	var goal: Vector3 = middle + _side * (wood.w + off)
	var share: float = 1.0 - exp(-7.0 * delta)
	player.global_position = Vector3(lerpf(at.x, goal.x, share), at.y, lerpf(at.z, goal.z, share))
	player.facing = atan2(_side.x, _side.z) - (0.45 if job == Job.STANDING else 0.05)


func _strike() -> void:
	_blows += 1
	var tired: float = smoothstep(0.02, 0.25, _survival.stamina)
	var force: float = swing.power * lerpf(0.45, 1.0, tired) * (1.0 - 0.45 * influence.unsteady() * randf())
	_survival.spend(effort_good if swing.good else effort_bad)
	var wood: Vector4 = _wood()
	var at: Vector3 = Vector3(wood.x, wood.y, wood.z) + _side * wood.w * 0.8
	match job:
		Job.STANDING:
			_chop_standing(force)
		Job.LIMBS:
			at.y += wood.w
			if force > 0.5:
				tree.strip_bundle(_bundle, -_side)
				sound(&"tools/branch", at, 0.0, 1.0)
				sound(&"tools/leaves", at, -2.0, 1.15)
				if tree.is_bare():
					_say_once("fell_bare", 5.0)
			else:
				sound(&"arms/clack", at, -8.0, 1.2)
			_bundle = null
		Job.ACROSS:
			at.y += wood.w
			if tree.hew_across(across_bite * force):
				sound(&"tools/log_lands", at, 5.0, 1.0)
				_say_once("fell_log", 5.0)
	if job != Job.LIMBS:
		sound(&"tools/axe_wood", at, lerpf(-9.0, 4.0, clampf(force, 0.0, 1.0)), 1.15 if not swing.good else randf_range(0.92, 1.0))
		WoodChips.burst(self, at, _side + Vector3.UP * 0.9, WoodChips.Shape.CHIP, Color(0.72, 0.54, 0.30), 12 if swing.good else 3, 4.2 if swing.good else 2.0, 1.2, 38.0, 1.25 if swing.good else 0.6)


func _chop_standing(force: float) -> void:
	if candidate != null:
		var started := FallingTree.new(candidate)
		player.get_parent().add_child(started)
		_take(started)
		candidate = null
		var lean: Vector3 = tree.lean()
		if lean.length() > 0.45 and lean.normalized().dot(_side) < 0.2:
			_say_once("fell_leans", 5.0)
		else:
			_say_once("fell_notch", 5.0)
	var is_back: bool = tree.notch != null and _side.dot(tree.to_world(tree.notch.way)) < -0.45
	var notch_before: float = tree.notch.depth if tree.notch != null else 0.0
	var what: StringName = tree.hew(_side, (back_bite if is_back else notch_bite) * force)
	var depth: float = tree.notch.depth
	if what == &"side":
		_say_once("fell_side", 4.0)
	elif what == &"back":
		if depth < 0.15:
			_say_once("fell_no_notch", 4.5)
		elif tree.strain() > 0.35:
			_say_once("fell_soon", 4.5)
	elif notch_before < notch_enough and depth >= notch_enough:
		_say_once("fell_other_side", 5.0)
	elif notch_before < notch_too_deep and depth >= notch_too_deep:
		_say_once("fell_too_deep", 4.5)


## The teacher repeats a remark only after a new tree.
func _say_once(group: String, seconds: float) -> void:
	var number: int = tree.get_instance_id() if is_instance_valid(tree) and group not in ["fell_read", "fell_nothing"] else 0
	if _said.get(group, -1) == number:
		return
	_said[group] = number
	Lines.say(group, seconds)


# --- The fall -----------------------------------------------------------------------

func _on_falling(_way: Vector3) -> void:
	swing.stop()
	job = Job.NONE
	player.rooted = false
	Lines.say("fell_run", 2.6)


func _on_hung() -> void:
	Lines.say("fell_hung", 3.2)


func _on_down() -> void:
	var miss: float = -1.0
	if stake != Vector3.INF:
		var a: Vector3 = tree.foot()
		var b: Vector3 = tree.tip()
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(stake.x, stake.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		miss = near.distance_to(Vector2(stake.x, stake.z))
	if not _caught and not _brushed:
		if miss >= 0.0 and miss < 0.75:
			Lines.say("fell_stake", 5.0)
		elif tree.catches > 0 or tree.notch.depth < 0.15:
			Lines.say("fell_bad", 5.0)
		elif miss < 3.0:
			Lines.say("fell_near", 5.0)
		else:
			Lines.say("fell_down", 5.0)
	felled.emit(tree, miss)


func _watch_tree() -> void:
	if not is_instance_valid(tree) or _caught:
		return
	var danger: int = tree.danger_for(player.global_position)
	if danger == 0 or danger == 1 and _brushed:
		return
	var beside: Vector3 = tree.place_beside(player.global_position)
	var push: Vector3 = Vector3(beside.x - player.global_position.x, 0, beside.z - player.global_position.z).normalized() * 3.0
	if danger == 1:
		_brushed = true
		player.stagger(0.5, push)
		_survival.spend(0.3)
		Lines.say("fell_brushed", 3.5)
		return
	_caught = true
	# Nobody dies here, but nobody forgets it either.
	player.moves.stop()
	player.global_position = beside
	player.stagger(1.0, push * 0.4)
	_survival.spend(1.0)
	Faint.fall(self, 2.2)
	Lines.say("fell_hit", 5.0)
	hit_by_tree.emit()


func _offer_hook() -> void:
	var piece: LogPiece = Hauling.log_near(get_tree(), player.global_position)
	if piece == null:
		return
	Prompt.offer("Take the hook to this log")
	if Input.is_action_just_pressed(&"interact") and not Reading.takes(&"interact"):
		var haul := Hauling.new()
		haul.piece = piece
		haul.stake = stake
		player.take_up.call_deferred(haul)


# --- Pose ----------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var rest: Transform3D = Skill.pointing(Vector3(0.21, 0.98, -0.23), Vector3(-0.62, 0.62, -0.36), Vector3(-0.5, -0.3, -0.8))
	var hanging: Transform3D = Skill.pointing(Vector3(0.14, 1.56, -0.50), Vector3.DOWN, Vector3.FORWARD)
	rest = rest.interpolate_with(hanging, smoothstep(0.0, 1.0, _reading))
	var hit: Transform3D = rest
	var lifted: Transform3D = rest
	var between: Transform3D = rest
	if swing.busy():
		var into: Transform3D = Smooth.seen(figure).affine_inverse()
		var wood: Vector4 = _wood()
		var middle := Vector3(wood.x, wood.y, wood.z)
		var left: Vector3 = Vector3.UP.cross(-_side)
		if job == Job.STANDING:
			# One blow slanting down, one level: so the chip comes loose.
			var steep: bool = _blows % 2 == 0
			var deep: float = 0.0
			if candidate == null and tree.notch != null:
				deep = tree.notch.depth if _side.dot(tree.to_world(tree.notch.way)) > 0.0 or tree.back == null else tree.back.depth
			var edge: Vector3 = (-_side + (Vector3.DOWN * 0.85 if steep else Vector3.UP * 0.12)).normalized()
			var handle: Vector3 = (left * 0.80 - _side * 0.40 + Vector3.DOWN * 0.12).normalized()
			var point: Vector3 = middle + _side * wood.w * (1.0 - 1.7 * deep)
			hit = into * Skill.pointing(point - handle * CraftTools.AXE_EDGE.x - edge * (CraftTools.AXE_EDGE.y - 0.03), handle, edge)
			lifted = Skill.pointing(Vector3(0.30, 1.36, -0.12), Vector3(0.42, 0.66, 0.62), Vector3(0.1, 0.75, -0.65))
			between = Skill.pointing(Vector3(0.44, 1.28, -0.42), Vector3(0.86, 0.38, -0.34), Vector3(-0.35, 0.1, -0.93))
		else:
			var edge: Vector3 = (Vector3.DOWN - _side * 0.25).normalized()
			var handle: Vector3 = (-_side * 0.90 + Vector3.DOWN * 0.24).normalized()
			var point: Vector3 = middle + Vector3.UP * wood.w * 0.9
			hit = into * Skill.pointing(point - handle * CraftTools.AXE_EDGE.x - edge * (CraftTools.AXE_EDGE.y - 0.02), handle, edge)
			lifted = Skill.pointing(Vector3(0.13, 1.58, -0.20), Vector3(0.12, 0.66, 0.72), Vector3(0, 0.75, -0.65))
			between = Skill.pointing(Vector3(0.10, 1.48, -0.50), Vector3(0.05, 0.92, -0.38), Vector3(0, -0.4, -0.9))
	var tool: Transform3D = swing.pose(delta, rest, hit, lifted, between)
	_axe.global_transform = out(tool)
	var slide: float = 0.16 * swing.up() if swing.busy() else 0.10
	hold(tool, -0.17, 0.04 + slide)
	motion.grip_weight.x = 1.0 - smoothstep(0.2, 0.7, _reading)
	var turn: float = (0.30 - 0.85 * swing.up()) if swing.busy() and job == Job.STANDING else 0.0
	motion.twist = lerpf(motion.twist, turn, 1.0 - exp(-16.0 * delta))
