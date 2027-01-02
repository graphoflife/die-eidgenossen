class_name WorkSwing
extends RefCounted
## A blow at work, with axe or pickaxe: at one certain place in wood or stone. The end is worked
## out first, so that the iron is exactly there; then the way to it. Both hands stay on the
## shaft: the left one at its end, the right one slides up to lift the head and down again as
## it falls. The iron sticks for a moment and is pulled free.
## SwordPlay keeps the time; everything here is in the figure's own space.

## SIDE: into something that stands, from over the right shoulder. DOWN: over the head.
enum Way {SIDE, DOWN}

## The cutting edge seen from the usual place of the right hand: along the shaft, and ahead of it, see CraftTools.
const EDGES: Dictionary[StringName, Vector2] = {&"axe": Vector2(0.642, 0.282), &"pickaxe": Vector2(0.510, 0.380)}
## STANDS suits an iron that reaches so far ahead of the shaft; a longer one needs more room.
const STANDS_FOR: Dictionary[StringName, float] = {&"axe": 0.180, &"pickaxe": 0.300}
## The left hand on the shaft, and how far the right one slides up.
const LEFT: float = -0.15
const SLIDES: float = 0.30
## Lifted: left hand and direction of the shaft, for both ways.
const LIFTED: Array[Array] = [[Vector3(0.12, 1.34, -0.16), Vector3(0.50, 0.59, 0.63)], [Vector3(0.10, 1.82, -0.16), Vector3(0.10, 0.42, 0.90)]]
## Straight over the head, for DOWN.
const TOP := Vector3(0.10, 0.99, -0.05)
## From over the head the hands swing out ahead in a bow, not down before the face, metres.
const BOW: float = 0.16
## At rest between two blows.
const RESTS: Array = [Vector3(0.02, 0.93, -0.27), Vector3(0.30, 0.46, -0.84)]
## Best place of the goal: aside and ahead of the feet.
const STANDS: Array[Vector2] = [Vector2(0.26, 1.02), Vector2(0.02, 1.06)]
## Height of the left hand at the hit.
const HANDS: Array[float] = [0.84, 0.94]
## So deep in the wood, metres; it sticks for so long and then comes free, seconds.
const BITES: float = 0.045
const STICKS: float = 0.12
const FREES: float = 0.18
## Where one looks for something to strike, metres above the feet, and to the sides, radians.
const HEIGHTS: Array[float] = [0.62, 0.95, 1.30, 0.28]
const SIDES: Array[float] = [0.0, 0.25, -0.25, 0.5, -0.5]
## So straight ahead a tree of the forest must stand, cosine.
const LOOKS: float = 0.8
const LOW: float = 1.05
## A face is struck at this height.
const FACE: float = 0.95

var way: Way = Way.SIDE
## Where the iron goes in, in the world.
var at := Vector3.ZERO
var thing: Object
## The iron sticks in wood, so one hears how it comes out.
var in_wood: bool = false
## How far along the shaft the right hand is now.
var right: float = 0.0
var twist: float = 0.0

var _edge := Vector2(0.65, 0.18)
var _room: float = 0.0


## What stands in front of somebody and can be worked at with this tool, null = nothing.
static func find(who: Player, tool: StringName, ahead: Vector3, reach: float) -> WorkSwing:
	if tool not in EDGES:
		return null
	var foot: Vector3 = who.global_position
	var near: WorkSwing = _in_the_land(who, tool, ahead, reach)
	if near != null:
		return near
	for high: float in HEIGHTS:
		for side: float in SIDES:
			var from: Vector3 = foot + Vector3.UP * high
			var seen: Dictionary = _ray(who, from, from + ahead.rotated(Vector3.UP, side) * reach)
			var what: Object = Hit.answers(seen.collider) if not seen.is_empty() else null
			if what == null or what is Figure or what.has_method(&"hit_spots"):
				continue
			var swing := WorkSwing.new()
			swing.thing = what
			swing.in_wood = what is StruckTree or what is CrossingTree
			swing._edge = EDGES[tool]
			swing._room = EDGES[tool].y - STANDS_FOR[tool]
			swing._choose(who, seen.position, ahead.rotated(Vector3.UP, side))
			return swing
	return null


## Trees of the forest and rocks of the land have no body that answers by itself, see Hit.GROUP.
static func _in_the_land(who: Player, tool: StringName, ahead: Vector3, reach: float) -> WorkSwing:
	var foot: Vector3 = who.global_position
	var best: HitSpot = null
	var least: float = reach
	for spot: HitSpot in HitFinder.spots(who, foot + Vector3.UP, reach):
		var to: Vector3 = level(spot.foot - foot)
		if spot.living or not (spot.key is StandingTrees.One or spot.key is LyingRocks.One) or ahead.dot(to.normalized()) < LOOKS:
			continue
		if to.length() - spot.radius < least:
			least = to.length() - spot.radius
			best = spot
	if best == null:
		return null
	var swing := WorkSwing.new()
	swing.thing = best.thing
	swing._edge = EDGES[tool]
	swing._room = EDGES[tool].y - STANDS_FOR[tool]
	var towards: Vector3 = level(best.foot - foot).normalized()
	if best.key is StandingTrees.One:
		swing.in_wood = true
		swing.at = best.foot * Vector3(1, 0, 1) - towards * best.radius + Vector3.UP * (best.foot.y + FallingTree.CUT_HEIGHT)
	else:
		swing._choose(who, best.closest(foot + Vector3.UP * 0.6), towards)
	return swing


static func _ray(who: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [(who as CollisionObject3D).get_rid()]))


func _choose(who: Player, seen: Vector3, ahead: Vector3) -> void:
	var foot: Vector3 = who.global_position
	at = seen
	var stands: bool = thing is StruckTree and (thing as StruckTree).still_stands()
	if stands:
		way = Way.SIDE
		var high: Vector3 = Vector3(foot.x, (thing as StruckTree).stands_at().y if thing is StruckTree else foot.y, foot.z) + Vector3.UP * FallingTree.CUT_HEIGHT
		var bark: Dictionary = _ray(who, high, high + ahead * (level(seen - foot).length() + 0.6))
		at = bark.position if not bark.is_empty() else Vector3(seen.x, high.y, seen.z)
		return
	way = Way.DOWN
	# Something low is struck on its top, something high in its face.
	var top: Dictionary = _ray(who, seen + ahead * 0.14 + Vector3.UP * 2.0, seen + ahead * 0.14 + Vector3.DOWN * 0.3)
	if not top.is_empty() and (top.position as Vector3).y < foot.y + LOW and Hit.answers(top.collider) == thing:
		at = top.position
		return
	var face: Dictionary = _ray(who, foot + Vector3.UP * FACE, foot + Vector3.UP * FACE + ahead * (level(seen - foot).length() + 0.8))
	if not face.is_empty() and Hit.answers(face.collider) == thing:
		at = face.position


## Where the feet belong for this blow, and which way the body looks, in the world.
func place_to_stand(from: Vector3) -> Vector3:
	var to: Vector3 = level(at - from).normalized()
	return at * Vector3(1, 0, 1) + Vector3.UP * from.y - to * (STANDS[way].length() + (_room if way == Way.SIDE else _room * 0.4))


func facing(from: Vector3) -> float:
	var to: Vector3 = level(at - from)
	return atan2(-to.x, -to.z) + atan2(STANDS[way].x, STANDS[way].y)


## The tool at this moment. from: hand and blade as the blow began; inside: world into the figure.
func place(play: SwordPlay, from: Array[Vector3], inside: Transform3D) -> Transform3D:
	var up: float = smoothstep(0.0, 1.0, play.time / maxf(play.seconds_to_hit() - play.seconds_of_fall(), 0.01))
	var fall: float = clampf(play.swung(SwordPlay.SWING_AHEAD) + 1.0, 0.0, 1.0)
	if up < 1.0:
		var lifted: Transform3D = _at(0.0, inside)
		var before: Transform3D = Skill.pointing(from[0], from[1], Vector3.DOWN if absf(from[1].y) < 0.8 else Vector3.FORWARD)
		right = SLIDES * smoothstep(0.1, 0.9, up)
		twist = [-0.95, -0.12][way] * up
		var mixed: Transform3D = before.interpolate_with(lifted, up)
		# In a bow outwards, not through the chest.
		mixed.origin += Vector3(0.05, 0.0, -0.10) * sin(PI * up)
		return mixed
	var since: float = play.time - play.seconds_to_hit()
	if since <= STICKS:
		right = SLIDES * (1.0 - smoothstep(0.10, 0.92, fall))
		twist = lerpf([-0.95, -0.12][way], [0.42, 0.06][way], smoothstep(0.0, 0.65, fall))
		return _at(fall, inside)
	# The butt goes up and back once, then the iron is free.
	var stuck: Transform3D = _at(1.0, inside)
	var free: float = clampf((since - STICKS) / FREES, 0.0, 1.0)
	var jerk: float = sin(PI * free)
	var home: float = smoothstep(0.35, 1.0, (since - STICKS) / (FREES * 2.2))
	right = 0.0
	twist = [0.42, 0.06][way] * (1.0 - home)
	stuck.origin += Vector3(-0.02, 0.05, 0.10) * jerk
	return stuck.interpolate_with(rest(), home)


## True once the blow has gone in and the iron is being pulled.
func is_pulled(play: SwordPlay) -> bool:
	return play.time - play.seconds_to_hit() > STICKS


## Between two blows.
func rests() -> Transform3D:
	right = 0.0
	twist = 0.0
	return rest()


static func rest() -> Transform3D:
	var along: Vector3 = (RESTS[1] as Vector3).normalized()
	return Skill.pointing((RESTS[0] as Vector3) - along * LEFT, along, Vector3.FORWARD)


## The tool on its way down: 0 = lifted, 1 = in the wood.
func _at(fall: float, inside: Transform3D) -> Transform3D:
	var goal: Vector3 = inside * at
	var last: Vector3 = _last_way(goal)
	var along: Vector3 = _along(fall, last)
	var goes: Vector3 = _along(minf(fall + 0.03, 1.0), last) - _along(minf(fall + 0.03, 1.0) - 0.06, last)
	goes = (goes - along * goes.dot(along)).normalized()
	var ends: Vector3 = goal - last * (_edge.x - LEFT) - _edge_way(last) * (_edge.y - BITES)
	var hand: Vector3 = (LIFTED[way][0] as Vector3).lerp(ends, pow(fall, 1.25))
	if way == Way.DOWN:
		hand.z -= BOW * sin(PI * minf(fall * 1.15, 1.0))
	return Skill.pointing(hand - along * LEFT, along, goes)


## Direction of the shaft at the hit: from about the usual height of the hands to the goal.
func _last_way(goal: Vector3) -> Vector3:
	var high: float = clampf((goal.y + _edge.y * 0.6 - HANDS[way]) / (_edge.x - LEFT), -0.62, 0.45)
	var flat: float = sqrt(1.0 - high * high)
	return Vector3(0.70 * flat, high, -0.714 * flat) if way == Way.SIDE else Vector3(0.0, high, -flat)


func _along(fall: float, last: Vector3) -> Vector3:
	var first: Vector3 = (LIFTED[way][1] as Vector3).normalized()
	if way == Way.SIDE:
		return first.slerp(last, fall)
	# Over the head, never under the arms.
	var top: Vector3 = TOP.normalized()
	return first.slerp(top, fall / 0.45) if fall < 0.45 else top.slerp(last, (fall - 0.45) / 0.55)


## Where the edge travels as it goes in.
func _edge_way(last: Vector3) -> Vector3:
	var goes: Vector3 = last - _along(0.94, last)
	return (goes - last * goes.dot(last)).normalized()


static func level(it: Vector3) -> Vector3:
	return it * Vector3(1, 0, 1)
