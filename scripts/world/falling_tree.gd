class_name FallingTree
extends Node3D
## A tree that the axe has begun to cut. It stands, creaks, falls by its own
## weight, may hang in its neighbour, comes down, and then lies there to be
## limbed and cut into logs. It takes the place of one tree of the forest.
##
## Where it falls: towards the notch, if the notch is deep enough and the back
## cut lies opposite. Its natural lean always pulls a little; without a good
## notch it does what it likes.

signal began_to_fall(way: Vector3)
signal hung_up
signal came_down
signal log_ready(piece: LogPiece)

## Height of cut-off boughs against what it was on the tree.
const HEAP: float = 0.30
const GROUP: StringName = &"falling_trees"

enum State {STANDING, FALLING, HUNG, LANDING, LYING}

## Height of the cuts over the ground, metres.
const CUT_HEIGHT: float = 0.58
## The last wood that still holds the tree, as a share of its thickness.
const HOLDS: float = 0.10
## Without a notch the trunk splits long before.
const SPLITS: float = 0.42
## A lean of so many radians counts as 1.
const STRONG_LEAN: float = 0.095
const LOG_LONG: float = 4.0
const HANG_SECONDS: float = 2.4
const GRAVITY: float = 9.81
## Neighbours nearer to the line of fall than this catch the tree, metres.
const CATCHES: float = 0.85

var kind: String
var state: State = State.STANDING
var notch: CutTrunk.Cut
var back: CutTrunk.Cut
## Wood lost at the sides: it lets the tree swing round.
var side_loss := Vector3.ZERO
## Direction of the fall, level, once it falls.
var way := Vector3.ZERO
## From upright, radians.
var angle: float = 0.0
## Times it got caught.
var catches: int = 0
## Boughs in bundles: from, to (heights), node, gone.
var bundles: Array[Dictionary] = []

var _tree: StandingTrees.One
var _shape: TerrainShape = TerrainShape.shared()
var _stand: Transform3D
var _pose: Transform3D
var _trunk: CutTrunk
var _boughs: TreeBoughs
var _split: float
var _stem_from: float
var _foot := MultiMeshInstance3D.new()
var _stem := MultiMeshInstance3D.new()
var _crown := MultiMeshInstance3D.new()
var _body := StaticBody3D.new()
var _speed: float = 0.0
var _hinge := Vector3.ZERO
var _tall: float = 0.0
var _catch_angle: float = INF
var _old_way := Vector3.ZERO
var _new_way := Vector3.ZERO
var _turn_from: float = 0.0
var _seconds: float = 0.0
var _rest: Transform3D
var _landed_from: Transform3D
var _strain: float = 0.0
var _next_creak: float = 0.0
var _chance := RandomNumberGenerator.new()
## Lower end of the wood that is not cut into logs yet, and the cuts across it.
var _left_from: float = 0.0
var _across: CutTrunk.Cut
## Cuts that shape the lower end of what is left.
var _kept: Array[CutTrunk.Cut] = []
var _queue := DrawQueue.new()
## The wood that tears is not drawn yet: the fall waits for it.
var _tearing: bool = false
var _work: LandTraces.Work
## How somebody left this tree on an earlier visit; empty = new or put back.
var _memory: Dictionary = {}


func _init(tree: StandingTrees.One) -> void:
	_tree = tree
	kind = tree.kind
	_stand = tree.place
	_pose = _stand
	_chance.seed = hash(tree.foot())


func _ready() -> void:
	add_to_group(GROUP)
	_work = LandTraces.here()
	StandingTrees.take(_tree)
	var ready_made: PreparedTree = PreparedTree.take(_tree)
	_trunk = ready_made.trunk
	_boughs = ready_made.boughs
	_split = ready_made.split
	_stem_from = ready_made.stem_from
	_tall = _tree.height()
	for part: MultiMeshInstance3D in [_foot, _stem, _crown]:
		add_child(part)
	show_wood(_crown, ready_made.crown, _tree.custom)
	show_wood(_stem, ready_made.stem, _tree.custom)
	show_wood(_foot, ready_made.foot, _tree.custom)
	_place_parts()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = TreeKinds.TRUNK_RADIUS
	capsule.height = 5.0
	shape.shape = capsule
	_body.add_child(shape)
	add_child(_body)
	_body.global_position = _stand.origin + Vector3.UP * 2.0
	if not _memory.is_empty():
		_recall()


func _exit_tree() -> void:
	_queue.close()
	if _memory.is_empty():
		_work.trees[LandTraces.spot(_stand.origin)] = _to_memory()


func _process(_delta: float) -> void:
	_queue.step()


## custom: colour and kind, see foliage.gdshader.
static func show_wood(part: MultiMeshInstance3D, mesh: ArrayMesh, custom: Color) -> void:
	if mesh == null:
		part.multimesh = null
		return
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.mesh = mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	one.set_instance_custom_data(0, custom)
	part.multimesh = one
	part.material_override = TreeKinds.lasting_material()


func _place_parts() -> void:
	for part: MultiMeshInstance3D in [_stem, _crown]:
		part.global_transform = _pose
	if state == State.STANDING:
		_foot.global_transform = _pose


func _cuts() -> Array[CutTrunk.Cut]:
	var cuts: Array[CutTrunk.Cut] = []
	for cut: CutTrunk.Cut in [notch, back]:
		if cut != null:
			cuts.append(cut)
	return cuts


## The other core gets copies: the axe goes on cutting meanwhile.
static func _copies(cuts: Array[CutTrunk.Cut]) -> Array[CutTrunk.Cut]:
	var result: Array[CutTrunk.Cut] = []
	for cut: CutTrunk.Cut in cuts:
		var copy := CutTrunk.Cut.new(cut.way, cut.at)
		copy.depth = cut.depth
		result.append(copy)
	return result


func _draw_foot() -> void:
	var cuts: Array[CutTrunk.Cut] = _copies(_cuts())
	_queue.add(&"foot", func() -> ArrayMesh: return _trunk.draw(-0.8, _stem_from, cuts),
		func(mesh: ArrayMesh) -> void: show_wood(_foot, mesh, _tree.custom))


## What is left of the lying trunk. torn = how its lower end looks, see CutTrunk.
func _draw_left(from: float, cuts: Array[CutTrunk.Cut], torn: int, seed_number: int) -> void:
	var copies: Array[CutTrunk.Cut] = _copies(cuts)
	_queue.add(&"stem", func() -> ArrayMesh: return _trunk.draw(from, _trunk.top(), copies, torn, seed_number),
		func(mesh: ArrayMesh) -> void: show_wood(_stem, mesh, _wood()))


## Stump and trunk come apart, both in the same frame.
func _tear() -> void:
	var cuts: Array[CutTrunk.Cut] = _copies(_cuts())
	_tearing = true
	_queue.drop(&"foot")
	_queue.add(&"tear", func() -> Array[ArrayMesh]:
		return [_trunk.draw(-0.8, _split + 0.02, cuts, 1, 3), _trunk.draw(_split + 0.02, _trunk.top(), cuts, -1, 4)],
		func(meshes: Array[ArrayMesh]) -> void:
			show_wood(_foot, meshes[0], _tree.custom)
			show_wood(_stem, meshes[1], _tree.custom)
			_foot.global_transform = _stand
			_tearing = false)


# --- Coming back to it ----------------------------------------------------------

func _to_memory() -> Dictionary:
	var stripped: Array[Array] = []
	for bundle: Dictionary in bundles:
		if bundle.gone:
			stripped.append([bundle.from, bundle.heap])
	return {kind = kind, place = _stand, custom = _tree.custom, state = state, way = way, catches = catches, side_loss = side_loss,
			notch = notch.to_data() if notch != null else [], back = back.to_data() if back != null else [],
			rest = _rest, left_from = _left_from, across = _across.to_data() if _across != null else [],
			kept = _kept.map(func(it: CutTrunk.Cut) -> Array: return it.to_data()), stripped = stripped}


static func from_memory(data: Dictionary) -> FallingTree:
	var tree := StandingTrees.One.new()
	tree.kind = data.kind
	tree.place = data.place
	tree.custom = data.custom
	var it := FallingTree.new(tree)
	it._memory = data
	return it


## Everything as it was left. A tree that was just falling has come down by now.
func _recall() -> void:
	var data: Dictionary = _memory
	side_loss = data.side_loss
	catches = data.catches
	notch = CutTrunk.Cut.from_data(data.notch) if not data.notch.is_empty() else null
	back = CutTrunk.Cut.from_data(data.back) if not data.back.is_empty() else null
	if data.state == State.STANDING:
		_draw_foot()
		_memory = {}
		return
	way = data.way
	_tall = (_trunk.top() - _split) * _stand.basis.y.length()
	_find_hinge()
	state = State.LANDING
	if data.state == State.LYING:
		_rest = data.rest
	else:
		_find_rest()
	_pose = _rest
	_place_parts()
	_tear()
	_stand_stump()
	await _lie_down()
	if data.state == State.LYING:
		_recall_work(data)
	_memory = {}


## Boughs that are off, logs that are gone from the trunk.
func _recall_work(data: Dictionary) -> void:
	for one: Array in data.stripped:
		for bundle: Dictionary in bundles:
			if is_equal_approx(bundle.from, one[0]):
				bundle.gone = true
				bundle.heap = one[1]
				(bundle.node as Node3D).global_transform = one[1]
	var whole: bool = is_equal_approx(data.left_from, _left_from)
	_left_from = data.left_from
	_kept.clear()
	for cut: Array in data.kept:
		_kept.append(CutTrunk.Cut.from_data(cut))
	var cuts: Array[CutTrunk.Cut] = _kept.duplicate()
	if not data.across.is_empty():
		_across = CutTrunk.Cut.from_data(data.across)
		cuts.append(_across)
	_draw_left(_left_from, cuts, -1 if whole else 0, 4 if whole else 5)
	_lay_body()


# --- What others ask ------------------------------------------------------------

func foot() -> Vector3:
	return _stand.origin


## Radius where the axe works, metres.
func radius() -> float:
	return _trunk.radius_at(_split) * _stand.basis.x.length()


## Middle of the trunk at the height of the cut.
func heart() -> Vector3:
	return _stand * _trunk.middle_at(_split)


## Natural lean: direction and strength, 1 = strong.
func lean() -> Vector3:
	return lean_of(_stand)


static func lean_of(place: Transform3D) -> Vector3:
	var up: Vector3 = place.basis.y.normalized()
	return Vector3(up.x, 0, up.z) / STRONG_LEAN


## Wood that still holds, 0-1.
func holds() -> float:
	return 1.0 - (notch.depth if notch != null else 0.0) - (back.depth if back != null else 0.0) - side_loss.length() * 0.6


func _breaks_at() -> float:
	var ready_notch: float = smoothstep(0.08, 0.20, notch.depth if notch != null else 0.0)
	return lerpf(SPLITS, HOLDS, ready_notch) + 0.04 * minf(lean().length(), 1.5)


## 0 = firm, 1 = it goes now.
func strain() -> float:
	return smoothstep(_breaks_at() + 0.26, _breaks_at(), holds())


## How surely the notch leads the tree, 0-1.
func control() -> float:
	if notch == null:
		return 0.0
	return smoothstep(0.08, 0.20, notch.depth) * clampf(1.0 - 2.2 * side_loss.length(), 0.0, 1.0)


## Direction in which it would fall as it is cut now.
func would_fall() -> Vector3:
	var wanted := Vector3.ZERO
	if notch != null:
		wanted = to_world(notch.way)
	if back != null:
		wanted -= to_world(back.way) * (0.6 if notch != null else 1.0)
	wanted = wanted.normalized() * (0.25 + 1.6 * control())
	var wild := Vector3.RIGHT.rotated(Vector3.UP, float(hash(foot()) % 628) * 0.01)
	var result: Vector3 = wanted + lean().limit_length(1.4) * 0.55 - side_loss * 1.6 + wild * 0.34 * (1.0 - control())
	return Vector3(result.x, 0, result.z).normalized()


func to_world(local: Vector3) -> Vector3:
	var out: Vector3 = _stand.basis * local
	return Vector3(out.x, 0, out.z).normalized()


## Point a share of the way from the lower end to the tip of what lies there.
func point_at(height: float) -> Vector3:
	return _pose * _trunk.middle_at(height)


func tip() -> Vector3:
	return point_at(_trunk.top())


func butt() -> Vector3:
	return point_at(_left_from)


## Height in the mesh of the place on the lying trunk that is nearest to a point.
func height_near(at: Vector3) -> float:
	var a: Vector3 = butt()
	var b: Vector3 = tip()
	return lerpf(_left_from, _trunk.top(), clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0))


## Radius of the wood there, metres.
func thickness(height: float) -> float:
	return _trunk.radius_at(height) * _stand.basis.x.length()


func is_down() -> bool:
	return state == State.LYING


# --- The axe --------------------------------------------------------------------

## from = level direction from the trunk to the one who strikes. amount = share
## of a trunk 60 cm thick that a blow takes. Returns what it was: notch, back, side.
func hew(from: Vector3, amount: float) -> StringName:
	if state != State.STANDING:
		return &""
	amount *= 0.30 / maxf(radius(), 0.10)
	var inside: Vector3 = _stand.basis.inverse() * from
	inside = Vector3(inside.x, 0, inside.z).normalized()
	var what: StringName = &"notch"
	if notch == null:
		notch = CutTrunk.Cut.new(inside, _split)
	var turn: float = absf(inside.signed_angle_to(notch.way, Vector3.UP))
	if turn > deg_to_rad(118.0):
		what = &"back"
		if back == null:
			# A hand higher than the notch, so the butt cannot slide back.
			back = CutTrunk.Cut.new(inside, _split + 0.055)
		back.way = back.way.slerp(inside, clampf(amount / (back.depth + amount), 0.05, 1.0)).normalized()
		back.depth += amount
	elif turn > deg_to_rad(58.0):
		what = &"side"
		side_loss += from * amount
	else:
		notch.way = notch.way.slerp(inside, clampf(amount / (notch.depth + amount), 0.05, 1.0)).normalized()
		notch.depth += amount
	if holds() <= _breaks_at():
		_let_go()
	else:
		_draw_foot()
	return what


func _let_go() -> void:
	state = State.FALLING
	way = would_fall()
	angle = 0.015
	_speed = 0.03
	_find_hinge()
	_tall = (_trunk.top() - _split) * _stand.basis.y.length()
	_find_catch()
	_tear()
	_stand_stump()
	SkillSounds.play(self, &"tools/tree_creak", heart(), 10.0, 0.9)
	SkillSounds.play(self, &"tools/tree_crack", heart(), 10.0, 0.95)
	began_to_fall.emit(way)


func _stand_stump() -> void:
	_body.queue_free()
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var stump := CylinderShape3D.new()
	stump.radius = radius() * 0.95
	stump.height = 1.0
	shape.shape = stump
	_body.add_child(shape)
	add_child(_body)
	_body.global_position = heart() + Vector3.DOWN * 0.5


func _find_hinge() -> void:
	_hinge = heart() + way * radius() * clampf(1.0 - 2.0 * (notch.depth if notch != null else 0.3), -0.8, 0.9)


## The first neighbour that stands in the way decides how far it gets.
func _find_catch() -> void:
	_catch_angle = INF
	if catches >= 2:
		return
	for other: StandingTrees.One in StandingTrees.around(_stand.origin, _tall + 2.0):
		var needed: float = _caught_by(other, way)
		_catch_angle = minf(_catch_angle, needed)


func _caught_by(other: StandingTrees.One, along: Vector3) -> float:
	var there: Vector3 = other.foot() - _stand.origin
	var far: float = there.dot(along)
	if far < 1.2 or far > _tall * 0.92 or absf(there.cross(along).y) > CATCHES:
		return INF
	var high: float = other.foot().y + other.height() * 0.70 - _hinge.y
	if high <= 0.5:
		return INF
	return atan2(far, high) if Vector2(far, high).length() < _tall else asin(far / _tall)


# --- The fall ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	match state:
		State.STANDING:
			_groan(delta)
		State.FALLING:
			_fall(delta)
		State.HUNG:
			_hang(delta)
		State.LANDING:
			_land(delta)


## Before it goes, the wood speaks: rarely at first, then faster and louder.
func _groan(delta: float) -> void:
	var now: float = strain()
	_strain = lerpf(_strain, now, 1.0 - exp(-3.0 * delta))
	if now <= 0.02:
		return
	_seconds += delta
	_next_creak -= delta
	if _next_creak <= 0.0:
		_next_creak = lerpf(2.6, 0.7, now) * _chance.randf_range(0.7, 1.3)
		SkillSounds.play(self, &"tools/tree_creak", heart() + Vector3.UP, lerpf(-8.0, 6.0, now), lerpf(1.2, 0.95, now))
	var bent: float = _strain * _strain * (0.016 + 0.004 * sin(_seconds * 2.3))
	_pose = _turned(heart() + Vector3.DOWN * CUT_HEIGHT, would_fall(), bent)
	_place_parts()


func _turned(around: Vector3, towards: Vector3, much: float) -> Transform3D:
	var turn := Transform3D(Basis(Vector3.UP.cross(towards).normalized(), much), Vector3.ZERO)
	return Transform3D(Basis.IDENTITY, around) * turn * Transform3D(Basis.IDENTITY, -around) * _stand


func _fall(delta: float) -> void:
	if _tearing:
		return
	_seconds += delta
	# A rod that turns around its foot, slowed by the last fibres and the air in the crown.
	_speed += delta * 1.5 * GRAVITY / _tall * sin(angle) * smoothstep(-0.05, 0.12, angle)
	_speed -= _speed * delta * 0.12
	angle += _speed * delta
	if _new_way != Vector3.ZERO:
		way = _old_way.slerp(_new_way, smoothstep(_turn_from, _turn_from + 0.42, angle)).normalized()
		_find_hinge()
	if angle >= _catch_angle:
		angle = _catch_angle
		catches += 1
		state = State.HUNG
		_seconds = 0.0
		_speed = 0.0
		_rush(tip().lerp(heart(), 0.3), 40)
		SkillSounds.play(self, &"tools/log_lands", tip().lerp(heart(), 0.4), 8.0, 0.75)
		hung_up.emit()
	_pose = _turned(_hinge, way, angle)
	_place_parts()
	if _next_creak < _seconds and angle < 0.5:
		_next_creak = _seconds + 0.5
		SkillSounds.play(self, &"tools/tree_creak", heart(), 7.0, 0.9)
	elif angle >= 0.5 and _next_creak < 900.0:
		_next_creak = 999.0
		SkillSounds.play(self, &"wind_leaves", tip(), 12.0, 1.35, 3.0)
	if state == State.FALLING and angle > 0.9:
		_find_rest()
		var there: Vector3 = _rest * _trunk.middle_at(_trunk.top()) - _hinge
		if angle >= Vector3.UP.angle_to(there):
			_touch_ground()


func _hang(delta: float) -> void:
	_seconds += delta
	_next_creak -= delta
	if _next_creak <= 0.0 or _next_creak > 900.0:
		_next_creak = 0.55
		SkillSounds.play(self, &"tools/tree_creak", heart().lerp(tip(), 0.6), 5.0, 1.0)
	_pose = _turned(_hinge, way, angle + 0.008 * sin(_seconds * 5.0) * exp(-_seconds))
	_place_parts()
	if _seconds < HANG_SECONDS:
		return
	# It rolls off to the side where there is room.
	_old_way = way
	for i: int in range(1, 9):
		for side: float in [1.0, -1.0]:
			var other: Vector3 = way.rotated(Vector3.UP, side * i * 0.11)
			var free: bool = true
			for tree: StandingTrees.One in StandingTrees.around(_stand.origin, _tall + 2.0):
				free = free and _caught_by(tree, other) == INF
			if free:
				_roll_off(other)
				return
	_roll_off(way.rotated(Vector3.UP, 0.3))


func _roll_off(towards: Vector3) -> void:
	_new_way = towards
	_turn_from = angle
	_speed = 0.12
	_catch_angle = INF
	_next_creak = 0.0
	_seconds = 0.0
	state = State.FALLING


## How it will lie: the butt beside the stump, the rest on whatever is highest.
func _find_rest() -> void:
	var from: Vector3 = heart() + way * (radius() + 0.45)
	var steps: int = 14
	var butt_thick: float = thickness(_split)
	from.y = _shape.height_at(from.x, from.z) + butt_thick
	var to: Vector3 = from + way * _tall
	to.y = _shape.height_at(to.x, to.z) + 0.30
	var lift: float = 0.0
	for i: int in steps:
		var t: float = (i + 1.0) / steps
		var p: Vector3 = from.lerp(to, t)
		lift = maxf(lift, _shape.height_at(p.x, p.z) + lerpf(butt_thick, 0.08, t) - p.y)
	from.y += lift
	to.y += lift
	var turn := Quaternion(_stand.basis.y.normalized(), (to - from).normalized())
	_rest.basis = Basis(turn) * _stand.basis
	_rest.origin = from - _rest.basis * _trunk.middle_at(_split + 0.02)


func _touch_ground() -> void:
	state = State.LANDING
	_seconds = 0.0
	_landed_from = _pose
	var middle: Vector3 = heart().lerp(tip(), 0.55)
	SkillSounds.play(self, &"tools/tree_lands", middle, 14.0, 0.85)
	SkillSounds.play(self, &"tools/leaves", tip(), 9.0, 0.7)
	SkillSounds.play(self, &"tools/tree_crack", middle, 5.0, 0.85)
	for i: int in 4:
		_rush(heart().lerp(tip(), 0.35 + 0.2 * i), 26)
		var at: Vector3 = heart().lerp(tip(), 0.2 + 0.22 * i)
		WoodChips.burst(self, _shape.on_ground(Vector2(at.x, at.z), 0.3), Vector3.UP, WoodChips.Shape.DUST, Color(0.42, 0.36, 0.26, 0.5), 12, 3.4, 1.9, 85.0, 1.8)


## Needles and leaves fly off.
func _rush(at: Vector3, count: int) -> void:
	var color := Color(0.09, 0.19, 0.05) if not TreeKinds.is_leafy(kind) else Color(0.16, 0.26, 0.05)
	WoodChips.burst(self, at, Vector3.UP, WoodChips.Shape.LEAF, color.linear_to_srgb(), count, 5.0, 2.6, 90.0, 1.3)


func _land(delta: float) -> void:
	_seconds += delta
	var t: float = smoothstep(0.0, 0.16, _seconds)
	_pose = _landed_from.interpolate_with(_rest, t)
	# The crown throws it up once more.
	var after: float = maxf(_seconds - 0.14, 0.0)
	_pose = _pose.translated(Vector3.UP * 0.20 * absf(sin(after * 7.5)) * exp(-after * 4.5))
	if _seconds > 0.95:
		_pose = _rest
	_place_parts()
	if _seconds > 0.95:
		_lie_down()


## The crown is taken apart on another core and hung up piece by piece, or the
## picture would stop.
func _lie_down() -> void:
	set_physics_process(false)
	await _bundle_boughs()
	for bundle: Dictionary in bundles:
		(bundle.node as Node3D).show()
	_crown.queue_free()
	await get_tree().process_frame
	state = State.LYING
	_left_from = _split + 0.02
	_kept = _cuts()
	_draw_left(_left_from, _kept, -1, 4)
	_lay_body()
	set_physics_process(true)
	came_down.emit()


## Bark of lying wood, see foliage.gdshader: the moss does not follow the ground.
func _wood() -> Color:
	return Color(_tree.custom.r, _tree.custom.g, _tree.custom.b, 13.0)


## One body along the trunk that is left.
func _lay_body() -> void:
	for old: Node in _body.get_children():
		if old.name.begins_with("Lying"):
			old.queue_free()
	var a: Vector3 = butt()
	var b: Vector3 = point_at(minf(usable_top() + 0.6, _trunk.top()))
	if a.distance_to(b) < 0.8:
		return
	var shape := CollisionShape3D.new()
	shape.name = "Lying"
	var capsule := CapsuleShape3D.new()
	capsule.radius = thickness(lerpf(_left_from, usable_top(), 0.4))
	capsule.height = a.distance_to(b)
	shape.shape = capsule
	_body.add_child(shape)
	shape.global_transform = LogPiece.frame(a, b) * Transform3D(Basis.IDENTITY, Vector3(0, capsule.height * 0.5, 0))


## Half crushed boughs under the trunk lie flat on the ground.
func _press(p: Vector3) -> Vector3:
	var at: Vector3 = _pose * p
	var ground: float = _shape.height_at(at.x, at.z) + 0.03 + 0.07 * absf(sin(p.x * 31.0 + p.z * 17.0))
	if at.y >= ground:
		return p
	at.y = ground
	return _pose.affine_inverse() * at


func _bundle_boughs() -> void:
	const STEP: float = 0.95
	var made: Array[Array] = []
	_queue.add(&"boughs", func() -> Array[Array]:
		var result: Array[Array] = []
		var from: float = _split
		# In broad crowns boughs spring from other boughs, high above the trunk.
		var highest: float = 0.0
		for bough: TreeBoughs.Bough in _boughs.on_tree():
			highest = maxf(highest, bough.root)
		while from <= highest:
			var some: Array[TreeBoughs.Bough] = _boughs.between(from, from + STEP)
			if not some.is_empty():
				result.append([from, _boughs.draw(some, _press)])
			from += STEP
		return result, func(result: Array[Array]) -> void: made.assign(result))
	while _queue.busy():
		await get_tree().process_frame
	for one: Array in made:
		var part := MultiMeshInstance3D.new()
		add_child(part)
		show_wood(part, one[1], _tree.custom)
		part.global_transform = _pose
		part.hide()
		bundles.append({from = one[0], to = one[0] + STEP, node = part, gone = false})
		await get_tree().process_frame


# --- Afterwards: limbing, cutting to length -----------------------------------------

## Thinner than this it is good for nothing but the fire.
func usable_top() -> float:
	var y: float = _trunk.top()
	while y > _split + 1.0 and thickness(y) < 0.105:
		y -= 0.2
	return y


## The next boughs that an axe reaches from this height of the trunk, or null.
func bundle_near(height: float) -> Variant:
	for bundle: Dictionary in bundles:
		if not bundle.gone and bundle.from < minf(height + 0.9, usable_top()) and bundle.to > height - 0.9:
			return bundle
	return null


func is_bare() -> bool:
	for bundle: Dictionary in bundles:
		if not bundle.gone and bundle.from < usable_top():
			return false
	return true


## The boughs come off and lie beside the trunk.
func strip_bundle(bundle: Dictionary, towards: Vector3) -> void:
	bundle.gone = true
	var part: Node3D = bundle.node
	var at: Vector3 = point_at((bundle.from + bundle.to) * 0.5)
	_rush(at, 12)
	# Free of the trunk the twigs sink into a flat heap beside it.
	var aside: Vector3 = towards * _chance.randf_range(1.3, 1.8)
	var before: Transform3D = part.global_transform
	var ground := Vector3(at.x, _shape.height_at(at.x, at.z), at.z)
	var sunk: Callable = func(share: float) -> Transform3D:
		var flat := Basis.from_scale(Vector3(1.0, lerpf(1.0, HEAP, share), 1.0))
		return Transform3D(flat, ground + aside * share) * before.translated(-ground)
	bundle.heap = sunk.call(1.0)
	var fall: Tween = part.create_tween()
	fall.tween_method(func(share: float) -> void: part.global_transform = sunk.call(share), 0.0, 1.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Where the next log ends, in heights of the mesh; NAN = nothing left to cut.
func next_mark() -> float:
	var mark: float = _left_from + LOG_LONG / _stand.basis.y.length()
	return mark if mark <= usable_top() + 0.4 else NAN


## A blow across the lying trunk at the next mark. True = the log is off.
func hew_across(amount: float) -> bool:
	var mark: float = next_mark()
	if _across == null:
		var up: Vector3 = _pose.basis.inverse() * Vector3.UP
		_across = CutTrunk.Cut.new(Vector3(up.x, 0, up.z).normalized(), mark)
	_across.depth = minf(_across.depth + amount * 0.30 / thickness(mark), 1.0)
	var cuts: Array[CutTrunk.Cut] = _kept.duplicate()
	cuts.append(_across)
	if _across.depth < 1.0:
		_draw_left(_left_from, cuts, 0, 4)
		return false
	_cut_off(mark, cuts)
	return true


func _cut_off(mark: float, cuts: Array[CutTrunk.Cut]) -> void:
	var picture := MultiMeshInstance3D.new()
	# Until both are drawn, the whole trunk is still to be seen.
	var from: float = _left_from
	var copies: Array[CutTrunk.Cut] = _copies(cuts)
	var end: Array[CutTrunk.Cut] = _copies([_across])
	_queue.drop(&"stem")
	_queue.add(&"cut_%d" % roundi(mark * 100.0), func() -> Array[ArrayMesh]:
		return [_trunk.draw(from, mark, copies, 0, 4), _trunk.draw(mark, _trunk.top(), end, 0, 5)],
		func(meshes: Array[ArrayMesh]) -> void:
			if is_instance_valid(picture):
				show_wood(picture, meshes[0], _wood())
			show_wood(_stem, meshes[1], _wood()))
	picture.transform = _pose
	var piece := LogPiece.new(picture, butt(), point_at(mark), thickness(_left_from), thickness(mark))
	piece.memory = {kind = kind, custom = _wood(), from = from, to = mark, cuts = copies.map(func(it: CutTrunk.Cut) -> Array: return it.to_data()),
			length = piece.length, thick = piece.thick, thin = piece.thin, picture = picture.transform, at = piece.transform}
	_work.logs.append(piece.memory)
	_left_from = mark
	add_child(piece)
	_kept = [_across]
	_across = null
	_lay_body()
	log_ready.emit(piece)


# --- Danger ---------------------------------------------------------------------------

## 0 = safe, 1 = the crown brushes this body, 2 = the trunk hits it.
func danger_for(feet: Vector3) -> int:
	if state != State.FALLING and state != State.LANDING or angle < 0.25:
		return 0
	var there: Vector3 = feet - _hinge
	var along: float = there.dot(way)
	var aside: float = absf(there.cross(way).y)
	var far: float = along / maxf(sin(angle), 0.05)
	if along < 0.2 or far > _tall + 0.3:
		return 0
	var above: float = _hinge.y + far * cos(angle) - feet.y
	if above < 1.95 and aside < 0.32 + thickness(lerpf(_split, _trunk.top(), clampf(far / _tall, 0.0, 1.0))):
		return 2
	var crown: float = (1.9 if far > _tall * 0.25 else 0.0) * smoothstep(1.05, 0.5, far / _tall)
	return 1 if above < 1.95 + crown and aside < crown else 0


## A place beside the trunk where nobody lies under it.
func place_beside(feet: Vector3) -> Vector3:
	var side: Vector3 = way.cross(Vector3.UP)
	var along: Vector3 = _stand.origin + way * (feet - _stand.origin).dot(way)
	var sign_of: float = 1.0 if (feet - _stand.origin).dot(side) >= 0.0 else -1.0
	var best: Vector3 = along + side * sign_of * 1.25
	return _shape.on_ground(Vector2(best.x, best.z), 0.05)
