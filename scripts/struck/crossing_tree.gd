class_name CrossingTree
extends StruckTree
## A tree that always falls the same way, wherever the blows come from, and stays:
## one can walk over it and nobody makes firewood of it. For gaps to be crossed.

## Around the butt the ground seems to rise to the trunk, so that one walks up
## without a jump: so far out it begins, and so long is it, metres.
const RISES_FROM: float = 1.35
const RISES_LONG: float = 2.2
## It takes its time to fall, against other trees.
const SLOW: float = 0.42
## Whoever stands nearer than this gets a wider view of the fall, metres.
const SHOWN_TO: float = 12.0
const SHOWN_AFTER: float = 3.4
## How high the middle of the butt lies, as a share of its radius: easy to step up.
const SUNK: float = 0.1

## Felled before this visit.
var lies_already: bool = false
var _over := Vector3.FORWARD
var _camera: CameraHelp


static func make(foot: Vector3, over: Vector3, high: float, blows: int) -> CrossingTree:
	# Its lower trunk is bare: one sees what one strikes.
	var one: StandingTrees.One = StandingTrees.single("forest_spruce", foot, high)
	var it := CrossingTree.new(one)
	it._over = over
	it._full = float(blows)
	it.health = it._full
	return it


func _ready() -> void:
	if lies_already:
		_memory = {way = _over, cut = [], stage = 0}
	super()


func take_hit(hit: Hit) -> StringName:
	if state == State.LIES:
		SkillSounds.play(self, &"tools/axe_wood", hit.at, -2.0, 0.8)
		return Hit.SILENT
	return super(hit)


func _fall(_direction: Vector3) -> void:
	super(_over)
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if player != null and player.global_position.distance_to(_stand.origin) < SHOWN_TO:
		_camera = CameraHelp.new(player)
		add_child(_camera)


## From the side, out over the gap: the trunk falls across the picture, with the
## depth below it and whoever felled it at the edge.
func _look(pitch: float) -> void:
	if _camera != null:
		_camera.look(atan2(-_over.z, _over.x) + 0.12, pitch, 8.5, 6.0)


func _tip(delta: float) -> void:
	# Again in every picture: the last blow may still carry the body a step ahead.
	_look(-0.30)
	super(delta * SLOW)


func _crash() -> void:
	super()
	if _camera == null:
		return
	# Now up, after what flies.
	_look(-0.10)
	await get_tree().create_timer(SHOWN_AFTER, false).timeout
	_camera.let_go()


## It has a view of its own, so the hand that felled it needs none.
func comes_down() -> bool:
	return false


## The butt lies in the grass beside the stump, and the trunk leans on whatever
## is highest on the other side.
func _find_rest() -> void:
	var long: float = (_trunk.top() - _split) * _stand.basis.y.length()
	var thick: float = _thick(_split)
	var from: Vector3 = _stand * _trunk.middle_at(_split) + way * (thick + 0.45)
	from.y = _shape.height_at(from.x, from.z) + thick * SUNK
	var steepest: float = -1.0
	for i: int in 40:
		var away: float = lerpf(long * 0.2, long, i / 39.0)
		var under: Vector3 = from + way * away
		steepest = maxf(steepest, (_shape.height_at(under.x, under.z) + lerpf(thick, 0.06, away / long) * 0.7 - from.y) / away)
	var along: Vector3 = (way + Vector3.UP * steepest).normalized()
	_rest.basis = Basis(Quaternion(_stand.basis.y.normalized(), along)) * _stand.basis
	_rest.origin = from - _rest.basis * _trunk.middle_at(_split + 0.02)


## The quest keeps it, not the land.
func _remember(_stage: int) -> void:
	pass


func _lie() -> void:
	super()
	_ways_up()


## Slopes that nobody sees: from behind the butt and from both sides of it.
func _ways_up() -> void:
	var share: float = RISES_LONG / _point(_split).distance_to(_point(_top))
	var middle: Vector3 = _point(lerpf(_split, _top, share * 0.5))
	var aside: Vector3 = way.cross(Vector3.UP).normalized()
	var high: float = _thick(lerpf(_split, _top, share * 0.5))
	_slope(_point(_split) + Vector3.UP * _thick(_split) + way * 0.15, -way, LEAST_WIDE)
	for side: float in [-1.0, 1.0]:
		_slope(middle + Vector3.UP * high + aside * side * high * 0.4, aside * side, RISES_LONG)


func _slope(top: Vector3, out: Vector3, wide: float) -> void:
	var low: Vector3 = top + out * RISES_FROM
	low.y = _shape.height_at(low.x, low.z) - 0.05
	# At the edge of the gap there is no ground to come from.
	if top.y - low.y > 1.2 or top.y <= low.y:
		return
	var turn: Basis = Basis.looking_at(top - low, Vector3.UP)
	var here: Transform3D = _body.global_transform.affine_inverse()
	BuildingParts.add_box(_body, here * (low.lerp(top, 0.5) - turn.y * 0.1), Vector3(wide, 0.2, low.distance_to(top)), here.basis * turn)
