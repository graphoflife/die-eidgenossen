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
## A ceiling as wide as this is a beam, metres.
const BEAM: float = 1.6

var at := Vector3.ZERO
## Away from what holds.
var normal := Vector3.UP
## Where one stands when pulled up, INF = one hangs.
var stand := Vector3.INF
var narrow: bool = false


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
	var into := Vector3(-hold.normal.x, 0.0, -hold.normal.z)
	if into.length() < 0.2:
		# From below at a beam: its side that faces the thrower is meant.
		var on: Vector3 = (hold.at - player.global_position) * Vector3(1, 0, 1)
		if on.length() > 1.0:
			var inside: Vector3 = hold.at + Vector3.UP * 0.12
			var face: Dictionary = _ray(player, inside - on.normalized() * BEAM, inside)
			if not face.is_empty() and absf(face.normal.y) < FLAT:
				return _of(player, face)
		return hold
	into = into.normalized()
	var behind: Vector3 = hold.at + into * DEEP + Vector3.UP * UP_TO_EDGE
	hold.narrow = _ray(player, behind, behind + Vector3.DOWN * (UP_TO_EDGE + 0.6)).is_empty()
	for far: float in INWARDS:
		if hold.narrow and far == INWARDS[0]:
			continue
		var above: Vector3 = hold.at + into * far + Vector3.UP * UP_TO_EDGE
		var top: Dictionary = _ray(player, above, above + Vector3.DOWN * (UP_TO_EDGE + 0.1))
		if not top.is_empty() and top.normal.y >= FLAT and _has_room(player, top.position):
			hold.stand = top.position
			hold.at.y = maxf(hold.at.y, top.position.y - 0.04)
			return hold
	# Nobody can hang with the feet in the ground.
	if hold.at.y < player.global_position.y + ABOVE:
		return null
	return hold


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
