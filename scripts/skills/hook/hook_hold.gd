class_name HookHold
extends RefCounted
## A place that holds the grapnel, and the one rule for it: everything steep
## holds, and everything above one's head height. The ground does not.
## Whoever aims a little beside still means it.

## Bodies in this group never hold, however steep: loose stones, glass, a border.
const NO_HOLD: StringName = &"no_hold"
## Flatter than this is ground, share of straight up.
const FLAT: float = 0.65
## Flat things hold from here on above the feet, metres.
const ABOVE: float = 1.9
## Around the middle of the view, degrees: the nearest ring that finds something counts.
const RINGS: Array[float] = [1.3, 2.8, 4.5]
## In the air there is no time to aim.
const IN_AIR: Array[float] = [7.0, 10.0]
const RAYS: int = 8
## So far below an edge the hook still climbs up to it, metres.
const UP_TO_EDGE: float = 2.4
## How far in from the edge one looks for room to stand.
const INWARDS: Array[float] = [0.45, 0.25, 0.16]
## Is there no more floor so far in, it is a beam or a wall: one stands still on it.
const DEEP: float = 1.1
## Trunks: held between this height and this share of the tree, and so far beside, share of the distance.
const TRUNK_FROM: float = 1.6
const TRUNK_TO: float = 0.72
const BESIDE_TRUNK: float = 0.035
const THIN_TREE: float = 6.0
## Looking for the edge: steps outwards from the place where one stands, and how
## far at most; so much deeper from one step to the next, there it is.
const EDGE_STEP: float = 0.12
const EDGE_FAR: float = 2.6
const EDGE_DROP: float = 0.30
## Hands at the edge, metres to the left and right of the middle.
const HANDS_APART: float = 0.21
## A ceiling as wide as this is a beam, metres.
const BEAM: float = 1.6

var at := Vector3.ZERO
## Away from what holds.
var normal := Vector3.UP
## Where one stands when pulled up, INF = one hangs.
var stand := Vector3.INF
var narrow: bool = false
## The edge to hang from, INF = there is none; and level into the wall below it.
var edge := Vector3.INF
var into := Vector3.FORWARD
## Leans back so much that one cannot hang there, share of straight up.
var leans: float = 0.0


## Null = nothing holds there. from: the shoulder of whoever throws.
static func find(player: Player, eye: Vector3, way: Vector3, reach: float) -> HookHold:
	var from: Vector3 = player.global_position + Vector3.UP * 1.45
	# Nothing between the camera and the body counts.
	eye += way * maxf((from - eye).dot(way), 0.0)
	var straight: Dictionary = _ray(player, eye, eye + way * reach)
	var hold: HookHold = _of(player, straight)
	if hold != null and _is_free(player, from, hold):
		return hold
	hold = _on_a_tree(player, eye, way, reach, reach if straight.is_empty() else eye.distance_to(straight.position))
	if hold != null and _is_free(player, from, hold):
		return hold
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var up: Vector3 = side.cross(way)
	for wide: float in RINGS if player.is_on_floor() else RINGS + IN_AIR:
		var best: HookHold = null
		for i: int in RAYS:
			var turn: float = TAU * i / RAYS
			var beside: Vector3 = (way + (side * cos(turn) + up * sin(turn)) * tan(deg_to_rad(wide))).normalized()
			hold = _of(player, _ray(player, eye, eye + beside * reach))
			if hold != null and (best == null or hold.at.distance_to(from) < best.at.distance_to(from)) and _is_free(player, from, hold):
				best = hold
		if best != null:
			return best
	return null


static func _of(player: Player, seen: Dictionary) -> HookHold:
	if seen.is_empty() or seen.collider is CharacterBody3D or seen.collider is RigidBody3D or seen.collider is AnimatableBody3D:
		return null
	# The land itself has a body without a node.
	var whose := seen.collider as Node
	if whose != null and whose.is_in_group(NO_HOLD):
		return null
	var hold := HookHold.new()
	hold.at = seen.position
	hold.normal = seen.normal
	if hold.normal.y >= FLAT:
		if hold.at.y < player.global_position.y + ABOVE:
			return null
		if _has_room(player, hold.at):
			hold.stand = hold.at
		return hold
	var inward := Vector3(-hold.normal.x, 0.0, -hold.normal.z)
	if inward.length() < 0.2:
		# From below at a beam: its side that faces the thrower is meant.
		var on: Vector3 = (hold.at - player.global_position) * Vector3(1, 0, 1)
		if on.length() > 1.0:
			var inside: Vector3 = hold.at + Vector3.UP * 0.12
			var face: Dictionary = _ray(player, inside - on.normalized() * BEAM, inside)
			if not face.is_empty() and absf(face.normal.y) < FLAT:
				return _of(player, face)
		return hold
	inward = inward.normalized()
	var behind: Vector3 = hold.at + inward * DEEP + Vector3.UP * UP_TO_EDGE
	hold.narrow = _ray(player, behind, behind + Vector3.DOWN * (UP_TO_EDGE + 0.6)).is_empty()
	for far: float in INWARDS:
		if hold.narrow and far == INWARDS[0]:
			continue
		var above: Vector3 = hold.at + inward * far + Vector3.UP * UP_TO_EDGE
		var top: Dictionary = _ray(player, above, above + Vector3.DOWN * (UP_TO_EDGE + 0.1))
		if not top.is_empty() and top.normal.y >= FLAT and _has_room(player, top.position):
			hold.stand = top.position
			hold.at.y = maxf(hold.at.y, top.position.y - 0.04)
			return hold
	# Nobody can hang with the feet in the ground.
	if hold.at.y < player.global_position.y + ABOVE:
		return null
	return hold


## Looks for the edge below the place where one would stand: walks outwards from there
## until it goes down steeply. Not for every ring, only for the throw. The hook then
## sits on that edge.
func find_edge(player: Player) -> void:
	if stand == Vector3.INF:
		return
	var out: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if normal.y >= FLAT or out.length() < 0.2:
		out = (player.global_position - stand) * Vector3(1, 0, 1)
	if out.length() < 0.05:
		return
	out = out.normalized()
	var last: Vector3 = stand
	var found: bool = false
	for i: int in int(EDGE_FAR / EDGE_STEP):
		var next: Dictionary = _ray(player, last + out * EDGE_STEP + Vector3.UP * 0.5, last + out * EDGE_STEP + Vector3.DOWN * EDGE_DROP)
		if next.is_empty() or next.normal.y < 0.5:
			found = true
			break
		last = next.position
	if not found:
		return
	# Its face, seen from outside.
	var face: Dictionary = {}
	for low: float in [0.03, 0.08, 0.14, 0.20, 0.27]:
		var level: Vector3 = last + Vector3.DOWN * low
		var there: Dictionary = _ray(player, level + out * (EDGE_STEP + 0.35), level - out * 0.05)
		if not there.is_empty():
			face = there
			# Still the top itself, which slopes down to the edge: a little lower.
			if there.normal.y < 0.5:
				break
	if face.is_empty():
		return
	var lip: Dictionary = _ray(player, face.position - out * 0.02 + Vector3.UP * 0.3, face.position - out * 0.02 + Vector3.DOWN * 0.1)
	if not lip.is_empty():
		last.y = lip.position.y
	var straight := Vector3(face.normal.x, 0.0, face.normal.z)
	if straight.length() < 0.3 or straight.normalized().dot(out) < 0.35:
		straight = out
	into = -straight.normalized()
	leans = maxf(face.normal.y, 0.0)
	edge = Vector3(face.position.x, last.y, face.position.z)
	_both_hands(player)
	_room_above(player)
	at = edge
	normal = -into


## Near a corner one hand would hold on to nothing: a little to the side.
func _both_hands(player: Player) -> void:
	var side: Vector3 = into.cross(Vector3.UP)
	for aside: float in [0.0, 0.15, -0.15, 0.3, -0.3, 0.45, -0.45]:
		var middle: Vector3 = edge + side * aside
		if hand_at(player, middle, -1.0) != Vector3.INF and hand_at(player, middle, 1.0) != Vector3.INF:
			edge = middle
			return


## Where a hand lies on the edge, INF = nothing there.
func hand_at(player: Player, middle: Vector3, side: float) -> Vector3:
	var over: Vector3 = middle + into.cross(Vector3.UP) * side * HANDS_APART + into * 0.05
	var top: Dictionary = _ray(player, over + Vector3.UP * 0.35, over + Vector3.DOWN * 0.30)
	return top.position if not top.is_empty() else Vector3.INF


## Where one stands after climbing over this edge.
func _room_above(player: Player) -> void:
	for far: float in [0.34, 0.25, 0.16]:
		var over: Vector3 = edge + into * far
		var top: Dictionary = _ray(player, over + Vector3.UP * 0.6, over + Vector3.DOWN * 0.4)
		if not top.is_empty() and top.normal.y >= 0.5 and _has_room(player, top.position):
			stand = top.position
			return


## Only the lowest metres of a trunk have a body; a hook goes higher.
static func _on_a_tree(player: Player, eye: Vector3, way: Vector3, reach: float, seen_to: float) -> HookHold:
	var trees: Array[StandingTrees.One] = StandingTrees.around(eye + way * reach * 0.5, reach * 0.5 + 1.0)
	for one: Node in player.get_tree().get_nodes_in_group(StruckTree.GROUP):
		var struck := one as StruckTree
		if struck != null and struck.still_stands() and struck.stands_at().distance_to(eye) < reach:
			trees.append(struck.what_tree())
	var best: HookHold = null
	var least: float = INF
	var level := Vector2(way.x, way.z)
	if level.length() < 0.05:
		return null
	for tree: StandingTrees.One in trees:
		var high: float = tree.height()
		if high < THIN_TREE:
			continue
		var foot: Vector3 = tree.foot()
		var to := Vector2(foot.x - eye.x, foot.z - eye.z)
		var far: float = to.dot(level) / level.length_squared()
		if far < 2.0 or far > minf(reach, seen_to + 1.0):
			continue
		var thick: float = StruckTree.radius_of(tree)
		var beside: float = (level * far - to).length()
		var up: float = eye.y + way.y * far - foot.y
		if beside > thick + far * BESIDE_TRUNK or up < TRUNK_FROM or up > high * TRUNK_TO:
			continue
		if far + beside * 20.0 < least:
			least = far + beside * 20.0
			best = HookHold.new()
			var back := Vector3(-to.x, 0.0, -to.y).normalized()
			best.normal = back
			best.at = foot + Vector3.UP * up + back * thick * lerpf(1.0, 0.45, up / high)
	return best


## The rope must not go through a wall.
static func _is_free(player: Player, from: Vector3, hold: HookHold) -> bool:
	var seen: Dictionary = _ray(player, from, hold.at + hold.normal * 0.12)
	return seen.is_empty() or (seen.position as Vector3).distance_to(hold.at) < 0.6


static func _has_room(player: Player, feet: Vector3) -> bool:
	var room := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.5
	room.shape = body
	room.transform.origin = feet + Vector3.UP * 1.05
	room.collision_mask = player.collision_mask
	room.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty()


static func _ray(player: Player, from: Vector3, to: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, player.collision_mask, [player.get_rid()]))
