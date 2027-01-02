class_name RegionAhead
extends RefCounted
## Which modelled place has to be built now, so that it simply is there when somebody comes flying: far enough
## ahead for their speed, never for one that would be past it before it stands. See WorldStream.
## All points in Swiss coordinates, velocities in metres per second east and north.

## The place should stand when one is still so far from its end, metres.
var stands_from: float = 3000.0
## So near it is built whatever the direction, unless one goes away from it.
var near: float = 1500.0
## Higher than this over the land nobody would see it, metres.
var highest: float = 4500.0
## Nothing is begun further ahead, metres.
var most_ahead: float = 20000.0
## So long a place takes that has not been built yet, seconds. First guess.
var first_takes: float = 30.0
## A computer is slower at times.
var spare: float = 1.3
## Flying past, so far beside its square still counts as towards it, metres.
var beside: float = 500.0
## Whoever goes away keeps a finished place in sight so far, metres; whoever turns round finds it again.
var stays: float = 3500.0

## In an open place somebody flies towards a modelled one only from this speed and height on, m/s and metres.
var sets_out: float = 8.0
var sets_out_over: float = 20.0

var _took: Dictionary[String, float] = {}


## The one that has to be begun now for this player; empty = none. land: what they fly over.
func for_flier(who: Player, land: TrueShape, besides: String = "") -> Dictionary:
	if not Going.is_flying(who) or Going.is_landing(who):
		return {}
	var at: Vector3 = who.global_position
	return due(land.to_swiss(at.x, at.z), Going.over_the_map(who), at.y - land.height_at(at.x, at.z), besides)


## The same out of an open place where somebody has taken off: only once they really are on their way.
func to_set_out_for(who: Player, land: TrueShape) -> Dictionary:
	var at: Vector3 = who.global_position
	if Going.over_the_map(who).length() < sets_out or at.y - land.height_at(at.x, at.z) < sets_out_over:
		return {}
	return for_flier(who, land)


## The place with the nearest end; empty = none. besides: this one is known already.
func due(at: Vector2, velocity: Vector2, over: float, besides: String = "") -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = INF
	if over > highest:
		return best
	for region: Dictionary in Regions.standing():
		if region.id == besides or absf(at.x - region.middle.x) > most_ahead * 1.5 or absf(at.y - region.middle.y) > most_ahead * 1.5:
			continue
		var away: float = distance(region, at)
		if away < nearest and _is_due(region, at, velocity, away):
			nearest = away
			best = region
	return best


func _is_due(region: Dictionary, at: Vector2, velocity: Vector2, away: float) -> bool:
	var speed: float = velocity.length()
	var takes: float = takes_for(region)
	if away <= near and speed * takes < near:
		return not _goes_away(region, at, velocity)
	var way: Vector2 = through(region, at, velocity)
	if way == Vector2.INF or way.x > minf(stands_from + speed * takes * spare, most_ahead):
		return false
	# Before one is past it, and out of sight, it must stand.
	return speed * takes < way.y + near


## Nobody comes to it any more, or sees it.
func is_gone(region: Dictionary, at: Vector2, velocity: Vector2) -> bool:
	var away: float = distance(region, at)
	return away > stays and _goes_away(region, at, velocity) or away > most_ahead * 1.5


## How long the last building of it took, seconds.
func note(id: String, seconds: float) -> void:
	_took[id] = seconds


func takes_for(region: Dictionary) -> float:
	return _took.get(region.id, first_takes)


## From a point to its square, metres; 0 = inside.
static func distance(region: Dictionary, at: Vector2) -> float:
	return ((at - (region.middle as Vector2)).abs() - Vector2.ONE * Regions.side_of(region) * 0.5).max(Vector2.ZERO).length()


static func _goes_away(region: Dictionary, at: Vector2, velocity: Vector2) -> bool:
	return distance(region, at) > 0.0 and velocity.dot((region.middle as Vector2) - at) < 0.0 and velocity.length() > 2.0


## Straight on: after so many metres one comes to its square and leaves it again; INF = never.
func through(region: Dictionary, at: Vector2, velocity: Vector2) -> Vector2:
	if velocity.length() < 2.0:
		return Vector2.INF
	var way: Vector2 = velocity.normalized()
	var half: float = Regions.side_of(region) * 0.5 + beside
	var begin: float = 0.0
	var end: float = INF
	for axis: int in 2:
		var off: float = at[axis] - region.middle[axis]
		if absf(way[axis]) < 0.0001:
			if absf(off) > half:
				return Vector2.INF
			continue
		var one: float = (-half - off) / way[axis]
		var other: float = (half - off) / way[axis]
		begin = maxf(begin, minf(one, other))
		end = minf(end, maxf(one, other))
	return Vector2(begin, end) if end > begin else Vector2.INF
