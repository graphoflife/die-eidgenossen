class_name StruckTree
extends Node3D
## Any tree of the land that somebody hits. Every blow shakes it and cuts the
## notch deeper; the last one lets it fall away from the one who struck. When
## it crashes, all its leaves fly off. The trunk stays; two more blows make
## pieces of wood of it. All that is still so on the next visit.

signal began_to_fall(way: Vector3)
signal crashed(from: Vector3, to: Vector3)

enum State {STANDS, FALLS, LANDS, LIES, GONE}

const GROUP: StringName = &"struck_trees"
## Good blows with an axe: per metre of the trunk's radius, least and most.
const BLOWS_PER_METRE: float = 11.0
const FEWEST: int = 2
const MOST: int = 6
const BLOWS_ON_LOG: float = 2.0
## How much faster than in nature it falls.
const PACE: float = 3.2
const GRAVITY: float = 9.81
## Trees lower than this fall at the first blow and leave nothing, metres.
const SAPLING: float = 4.0
## Thinner wood goes with the crown, metres.
const THINNEST: float = 0.07
## So quickly the bare crown is gone when it crashes, seconds; its leaves fly on.
const CROWN_GOES: float = 0.28
## Leaves that fly off, for each metre of height, and most of all.
const LEAVES: float = 85.0
const MOST_LEAVES: int = 1300
const PIECE_LONG: float = 1.3
const MOST_PIECES: int = 7
const WOOD := Color(0.72, 0.54, 0.30)
## Whoever is nearer than this strikes by hand, metres.
const BY_HAND: float = 4.0
## One can walk along a lying trunk: free width, metres (the wood itself is
## round), and pieces that follow its bend.
const LEAST_WIDE: float = 0.7
## Beside it hidden steps, so that one simply walks up; jump goes right over.
const STEP_HIGH: float = 0.30
const STEP_WIDE: float = 0.26
const PARTS: int = 12

var state: State = State.STANDS
var way := Vector3.FORWARD
## Blows it still takes.
var health: float = 3.0

var _tree: StandingTrees.One
var _full: float = 3.0
var _stand: Transform3D
var _pose: Transform3D
var _rest: Transform3D
var _landed_from: Transform3D
var _ready_made: PreparedTree
var _trunk: CutTrunk
var _cut: CutTrunk.Cut
var _split: float = 0.0
var _top: float = 0.0
var _whole := MultiMeshInstance3D.new()
var _foot := MultiMeshInstance3D.new()
var _stem := MultiMeshInstance3D.new()
var _crown := MultiMeshInstance3D.new()
var _body := StaticBody3D.new()
var _queue := DrawQueue.new()
var _shape: TerrainShape = TerrainShape.shared()
var _tall: float = 0.0
var _hinge := Vector3.ZERO
var _angle: float = 0.0
var _speed: float = 0.0
var _seconds: float = 0.0
var _shaken: float = 9.0
var _shaken_way := Vector3.RIGHT
## Set: it was felled on an earlier visit.
var _memory: Dictionary = {}


func _init(tree: StandingTrees.One) -> void:
	add_to_group(GROUP)
	_tree = tree
	_stand = tree.place
	_pose = _stand
	_tall = tree.height()
	var much: float = Levels.pick(&"felling", 1.0, 1.6, 3.0)
	_full = 1.0 if is_sapling() else float(roundi(clampi(roundi(radius_of(tree) * BLOWS_PER_METRE), FEWEST, MOST) * much))
	health = _full


func _ready() -> void:
	StandingTrees.take(_tree)
	for part: MultiMeshInstance3D in [_whole, _foot, _stem, _crown]:
		add_child(part)
	add_child(_body)
	FallingTree.show_wood(_whole, TreeKinds.near(_tree.kind), _tree.custom)
	_whole.global_transform = _stand
	FirstBlow.prepare(self)
	_stand_post(_stand.origin + Vector3.UP * minf(_tall, 5.0) * 0.5, minf(_tall, 5.0), radius_of(_tree))
	if is_sapling():
		return
	_ready_made = PreparedTree.make(_tree)
	if not _memory.is_empty():
		_recall()


func _exit_tree() -> void:
	_queue.close()
	if _ready_made != null:
		_ready_made.finish()


func is_sapling() -> bool:
	return _tall < SAPLING


static func radius_of(tree: StandingTrees.One) -> float:
	var thick: float = LeafTrees.KINDS[tree.kind].trunk if TreeKinds.is_leafy(tree.kind) else 0.31
	return thick * tree.place.basis.x.length()


# --- Blows ------------------------------------------------------------------------

## Sound and chips are its own: they tell how deep the cut is.
func take_hit(hit: Hit) -> StringName:
	var direction := Vector3(hit.way.x, 0, hit.way.z)
	direction = direction.normalized() if direction.length() > 0.05 else way
	var worth: float = hit.bite(&"wood")
	if state == State.LIES:
		_hit_log(worth, direction, hit.at)
		return Hit.SILENT
	if state != State.STANDS:
		return &"wood"
	if hit.missile != null:
		return &"wood"
	direction = _away_from(hit.by, direction)
	_shaken = 0.0
	_shaken_way = direction
	_shed(6 + int(22.0 * minf(worth, 1.0)))
	if worth <= 0.0:
		SkillSounds.play(self, &"land_wood", hit.at, -6.0, 1.2)
		return Hit.SILENT
	health -= worth
	_sound_of_blow(hit.at, worth)
	_chips(hit.at, -direction, worth)
	if health <= 0.05:
		_fall(direction)
		return Hit.SILENT
	if not is_sapling():
		_notch(direction)
	if health <= 1.0:
		SkillSounds.play(self, &"creak", hit.at + Vector3.UP, 3.0, 0.65)
	return Hit.SILENT


func comes_down() -> bool:
	return state == State.FALLS or state == State.LANDS


func still_stands() -> bool:
	return state == State.STANDS


func what_tree() -> StandingTrees.One:
	return _tree


func stands_at() -> Vector3:
	return _stand.origin


## Straight away from whoever strikes, whichever way the axe swings: only so can
## one aim a tree. What comes from afar pushes the way it flies.
func _away_from(who: Node3D, otherwise: Vector3) -> Vector3:
	if who == null:
		return otherwise
	var away: Vector3 = _stand.origin - who.global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.2 and away.length() < BY_HAND else otherwise


## The deeper the cut, the deeper the tone.
func _sound_of_blow(at: Vector3, worth: float) -> void:
	var left: float = clampf(health / _full, 0.0, 1.0)
	SkillSounds.play(self, &"chop", at, lerpf(-3.0, 5.0, minf(worth, 1.0)), lerpf(0.74, 1.0, left))


func _chips(at: Vector3, back: Vector3, worth: float) -> void:
	WoodChips.burst(self, at, back + Vector3.UP * 0.9, WoodChips.Shape.CHIP, WOOD, 6 + int(14.0 * minf(worth, 1.0)), 4.6, 1.2, 42.0, 1.5)


## A few leaves come down at every blow.
func _shed(count: int) -> void:
	if not is_sapling():
		var up: Vector3 = _pose.basis.y.normalized()
		LeafCloud.fly(self, _pose.origin + up * _tall * 0.62, up, _tall * 0.3, _tall * 0.14, _tree, count, 0.3)


## The notch on the side of the blows.
func _notch(direction: Vector3) -> void:
	if not _take_apart(false):
		return
	var inside: Vector3 = _stand.basis.inverse() * -direction
	inside = Vector3(inside.x, 0, inside.z).normalized()
	if _cut == null:
		_cut = CutTrunk.Cut.new(inside, _split)
	elif inside.dot(_cut.way) > -0.9:
		_cut.way = _cut.way.slerp(inside, 0.4).normalized()
	_cut.depth = 0.62 * (1.0 - health / _full)
	var cuts: Array[CutTrunk.Cut] = [CutTrunk.Cut.from_data(_cut.to_data())]
	var from: float = _ready_made.stem_from
	_queue.add(&"foot", func() -> ArrayMesh: return _trunk.draw(-0.8, from, cuts),
		func(mesh: ArrayMesh) -> void: FallingTree.show_wood(_foot, mesh, _tree.custom))


## From one picture to stump, trunk and crown. False = the other core still works on it.
func _take_apart(wait: bool) -> bool:
	if _trunk != null:
		return true
	if not wait and not _ready_made.is_done():
		return false
	_ready_made.finish()
	_trunk = _ready_made.trunk
	_split = _ready_made.split
	_top = _trunk.top()
	while _top > _split + 1.0 and _thick(_top) < THINNEST:
		_top -= 0.2
	FallingTree.show_wood(_foot, _ready_made.foot, _tree.custom)
	FallingTree.show_wood(_stem, _ready_made.stem, _tree.custom)
	FallingTree.show_wood(_crown, _ready_made.crown, _tree.custom)
	_whole.hide()
	_foot.global_transform = _stand
	_place_parts()
	return true


# --- The fall ------------------------------------------------------------------------

func _process(_delta: float) -> void:
	_queue.step()


func _physics_process(delta: float) -> void:
	_seconds += delta
	match state:
		State.STANDS:
			_sway(delta)
		State.FALLS:
			_tip(delta)
		State.LANDS:
			_land()


## Every blow runs up the trunk.
func _sway(delta: float) -> void:
	if _shaken > 1.2:
		return
	_shaken += delta
	var much: float = 0.022 * sin(_shaken * 26.0) * exp(-_shaken * 5.0) * (2.5 if is_sapling() else 1.0)
	_pose = _turned(_stand.origin, _shaken_way, much)
	_place_parts()


func _turned(around: Vector3, towards: Vector3, much: float) -> Transform3D:
	var turn := Basis(Vector3.UP.cross(towards).normalized(), much)
	return Transform3D(turn, around - turn * around) * _stand


func _place_parts() -> void:
	for part: MultiMeshInstance3D in [_whole, _stem, _crown]:
		part.global_transform = _pose


func _fall(direction: Vector3) -> void:
	way = direction
	state = State.FALLS
	_angle = 0.05
	_speed = 0.30
	_hinge = _stand.origin
	_pose = _stand
	if is_sapling():
		_clear_body()
	else:
		_take_apart(true)
		_hinge = _point(_split) + way * _thick(_split) * 0.8
		_draw_ends()
		_stand_stump()
		SkillSounds.play(self, &"creak", _hinge, 13.0, 0.5)
		SkillSounds.play(self, &"wind_leaves", _point(_top), 10.0, 1.3, 2.4)
	_remember(0)
	began_to_fall.emit(way)


func _stand_stump() -> void:
	_clear_body()
	_stand_post(_stand * _trunk.middle_at(_split) + Vector3.DOWN * 0.5, 1.0, _thick(_split) * 0.9)


## Stump and trunk get their fresh ends.
func _draw_ends() -> void:
	var cuts: Array[CutTrunk.Cut] = []
	if _cut != null:
		cuts.append(CutTrunk.Cut.from_data(_cut.to_data()))
	_queue.drop(&"foot")
	_queue.add(&"ends", func() -> Array[ArrayMesh]:
		return [_trunk.draw(-0.8, _split + 0.02, cuts, 1, 3), _trunk.draw(_split + 0.02, _top, cuts, -1, 4)],
		func(meshes: Array[ArrayMesh]) -> void:
			FallingTree.show_wood(_foot, meshes[0], _tree.custom)
			FallingTree.show_wood(_stem, meshes[1], _wood()))


## Bark of lying wood, see foliage.gdshader: the moss does not follow the ground.
func _wood() -> Color:
	return Color(_tree.custom.r, _tree.custom.g, _tree.custom.b, 13.0)


func _tip(delta: float) -> void:
	_speed += delta * PACE * 1.5 * GRAVITY / maxf(_tall, 3.0) * sin(_angle)
	_angle += _speed * delta
	_pose = _turned(_hinge, way, _angle)
	_place_parts()
	if is_sapling():
		if _angle > 1.3:
			_burst_leaves()
			SkillSounds.play(self, &"land_leaves", _stand.origin, 5.0, 1.2)
			_whole.hide()
			state = State.GONE
		return
	if _angle < 0.9:
		return
	_find_rest()
	if _angle >= Vector3.UP.angle_to(_rest * _trunk.middle_at(_trunk.top()) - _hinge):
		_crash()


## How it will lie: the lower end beside the stump, the rest on whatever is highest.
func _find_rest() -> void:
	var long: float = (_trunk.top() - _split) * _stand.basis.y.length()
	var thick: float = _thick(_split)
	var from: Vector3 = _stand * _trunk.middle_at(_split) + way * (thick + 0.45)
	from.y = _shape.height_at(from.x, from.z) + thick
	var to: Vector3 = from + way * long
	to.y = _shape.height_at(to.x, to.z) + 0.25
	var lift: float = 0.0
	for i: int in 14:
		var t: float = (i + 1.0) / 14.0
		var p: Vector3 = from.lerp(to, t)
		lift = maxf(lift, _shape.height_at(p.x, p.z) + lerpf(thick, 0.06, t) - p.y)
	from.y += lift
	to.y += lift
	_rest.basis = Basis(Quaternion(_stand.basis.y.normalized(), (to - from).normalized())) * _stand.basis
	_rest.origin = from - _rest.basis * _trunk.middle_at(_split + 0.02)


func _crash() -> void:
	state = State.LANDS
	_seconds = 0.0
	_landed_from = _pose
	var a: Vector3 = _point(_split)
	var b: Vector3 = _point(_trunk.top())
	var middle: Vector3 = a.lerp(b, 0.55)
	SkillSounds.play(self, &"thunder_near", middle, 5.0, 1.7, 1.4)
	SkillSounds.play(self, &"land_dirt", middle, 15.0, 0.45)
	SkillSounds.play(self, &"land_wood", middle, 12.0, 0.5)
	SkillSounds.play(self, &"land_leaves", b, 13.0, 0.6)
	_burst_leaves()
	for i: int in 5:
		var at: Vector3 = a.lerp(b, 0.1 + 0.2 * i)
		WoodChips.burst(self, _shape.on_ground(Vector2(at.x, at.z), 0.3), Vector3.UP, WoodChips.Shape.DUST, Color(0.42, 0.36, 0.26, 0.5), 12, 3.8, 1.9, 85.0, 2.0)
	crashed.emit(a, b)


## All leaves or needles at once.
func _burst_leaves() -> void:
	var up: Vector3 = _pose.basis.y.normalized()
	# Lying, half of the crown would be in the ground.
	var middle: Vector3 = _pose.origin + up * _tall * 0.60
	middle.y = maxf(middle.y, _shape.height_at(middle.x, middle.z) + _tall * 0.13)
	LeafCloud.fly(self, middle, up, _tall * 0.38, _tall * 0.13, _tree, clampi(int(_tall * LEAVES), 40, MOST_LEAVES), 1.0)


func _land() -> void:
	_pose = _landed_from.interpolate_with(_rest, smoothstep(0.0, 0.12, _seconds))
	var after: float = maxf(_seconds - 0.10, 0.0)
	_pose = _pose.translated(Vector3.UP * 0.26 * absf(sin(after * 8.0)) * exp(-after * 4.5))
	if _seconds > 0.9:
		_lie()
	_place_parts()
	# The boughs break and are pressed flat.
	var left: float = 1.0 - _seconds / CROWN_GOES
	_crown.visible = left > 0.0
	if left > 0.0:
		var ground := Vector3(_pose.origin.x, _shape.height_at(_pose.origin.x, _pose.origin.z), _pose.origin.z)
		_crown.global_transform = Transform3D(Basis.from_scale(Vector3(1, maxf(left, 0.05), 1)), ground - Vector3(ground.x, ground.y * maxf(left, 0.05), ground.z)) * _pose


func _lie() -> void:
	_pose = _rest
	state = State.LIES
	health = BLOWS_ON_LOG
	_full = BLOWS_ON_LOG
	var a: Vector3 = _point(_split)
	var b: Vector3 = _point(_top)
	var form := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = _thick(lerpf(_split, _top, 0.35))
	capsule.height = maxf(a.distance_to(b), capsule.radius * 2.0)
	form.shape = capsule
	_body.add_child(form)
	form.global_transform = LogPiece.frame(a, b) * Transform3D(Basis.IDENTITY, Vector3(0, capsule.height * 0.5, 0))
	_make_walkable()


## Boards nobody sees, level across, on top of the trunk, and steps up to them.
func _make_walkable() -> void:
	var here: Transform3D = _body.global_transform.affine_inverse()
	var before: Vector3 = _point(_split)
	for i: int in PARTS:
		var share: float = (i + 1.0) / PARTS
		var after: Vector3 = _point(lerpf(_split, _top, share))
		var thick: float = _thick(lerpf(_split, _top, share - 0.5 / PARTS))
		var turn: Basis = Basis.looking_at(after - before, Vector3.UP)
		var steps: int = ceili(thick * 2.0 / STEP_HIGH)
		for k: int in steps:
			var size := Vector3(maxf(thick * 1.5, LEAST_WIDE) + k * STEP_WIDE * 2.0, minf(0.24, thick * 2.0 / steps), before.distance_to(after) + 0.05)
			BuildingParts.add_box(_body, here * (before.lerp(after, 0.5) + turn.y * (thick - k * thick * 2.0 / steps - size.y * 0.5)), size, here.basis * turn)
		before = after


# --- The log ---------------------------------------------------------------------------

func _hit_log(worth: float, direction: Vector3, at: Vector3) -> void:
	health -= worth
	_sound_of_blow(at, worth)
	_chips(at, -direction * 0.4, worth)
	if health <= 0.05:
		_break_up(direction)
		return
	# It jumps under the blow.
	var jump: Tween = create_tween()
	var lift: Callable = func(high: float) -> void: _stem.global_transform = _rest.translated(Vector3.UP * high)
	jump.tween_method(lift, 0.0, 0.14, 0.06)
	jump.tween_method(lift, 0.14, 0.0, 0.12)


func _break_up(direction: Vector3) -> void:
	var long: float = _point(_split).distance_to(_point(_top))
	var count: int = clampi(roundi(long / PIECE_LONG), 2, MOST_PIECES)
	SkillSounds.play(self, &"land_wood", _point(lerpf(_split, _top, 0.5)), 10.0, 0.7)
	SkillSounds.play(self, &"chop", _point(lerpf(_split, _top, 0.3)), 5.0, 0.6)
	for i: int in count:
		var a: Vector3 = _point(lerpf(_split, _top, float(i) / count))
		var b: Vector3 = _point(lerpf(_split, _top, (i + 1.0) / count))
		var middle: Vector3 = a.lerp(b, 0.5)
		var thick: float = clampf(_thick(lerpf(_split, _top, (i + 0.5) / count)), 0.07, 0.16)
		var piece: LoosePiece = LoosePiece.wood(thick, minf(a.distance_to(b) * 0.55, 0.75), _tree.kind)
		get_parent().add_child(piece)
		piece.global_transform = LogPiece.frame(middle + Vector3.UP * 0.25, middle + (b - a) + Vector3.UP * 0.25)
		piece.fling(direction * randf_range(0.3, 1.6) + Vector3.UP * randf_range(2.2, 3.6))
		WoodChips.burst(self, middle, Vector3.UP, WoodChips.Shape.CHIP, WOOD, 8, 4.0, 1.1, 70.0, 1.4)
	_remember(1)
	_log_gone()


func _log_gone() -> void:
	state = State.GONE
	_stem.hide()
	_stand_stump()


# --- Coming back to it --------------------------------------------------------------------

## stage: 0 = the trunk lies there, 1 = only the stump is left.
func _remember(stage: int) -> void:
	LandTraces.here().felled[LandTraces.spot(_stand.origin)] = {kind = _tree.kind, place = _stand, custom = _tree.custom, way = way, stage = stage,
			cut = _cut.to_data() if _cut != null else []}


static func from_memory(data: Dictionary) -> StruckTree:
	var tree := StandingTrees.One.new()
	tree.kind = data.kind
	tree.place = data.place
	tree.custom = data.custom
	var it := StruckTree.new(tree)
	it._memory = data
	if it.is_sapling():
		StandingTrees.take(tree)
		it.free()
		return null
	return it


func _recall() -> void:
	way = _memory.way
	_take_apart(true)
	if not (_memory.cut as Array).is_empty():
		_cut = CutTrunk.Cut.from_data(_memory.cut)
	_crown.hide()
	_draw_ends()
	_stand_stump()
	_find_rest()
	if _memory.stage == 0:
		_lie()
		_place_parts()
	else:
		_log_gone()


# --- Helpers --------------------------------------------------------------------------------

func _point(height: float) -> Vector3:
	return _pose * _trunk.middle_at(height)


func _thick(height: float) -> float:
	return _trunk.radius_at(height) * _stand.basis.x.length()


func _stand_post(middle: Vector3, high: float, radius: float) -> void:
	var form := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = radius
	post.height = high
	form.shape = post
	_body.add_child(form)
	form.global_position = middle


func _clear_body() -> void:
	for form: Node in _body.get_children():
		_body.remove_child(form)
		form.queue_free()
