class_name WhereNext
extends RefCounted
## Which place is built for somebody who gets slow and low or nears the end of the old one, and where its middle lies.
## Points in Swiss coordinates.

## Who is down gets a modelled place only if it reaches so far beyond them, in the air so far, metres.
const REACHES: float = 90.0
const REACHES_IN_AIR: float = 30.0
## The middle of an open place at most so far ahead, metres: whoever stops must still be inside.
const MOST_AHEAD: float = 330.0
## The same for whoever is quicker than this, m/s: they do not stop at once.
const QUICK: float = 12.0
const MOST_AHEAD_QUICK: float = 1400.0

## Empty = open land around `middle`.
var region: Dictionary = {}
var middle := Vector2.ZERO
## The modelled place begins right behind the end of the old one: no open place between the two for some steps.
var is_right_behind: bool = false


## shape: the simple land, `inner` the old place if it still stands. ahead: so far the player will have come when all
## begins, builds_in: when it stands, seconds.
static func look(who: Player, shape: StreamShape, old_id: StringName, ahead: float, builds_in: float) -> WhereNext:
	var found := WhereNext.new()
	var soon: Vector3 = Going.soon_at(who, ahead)
	found.middle = shape.to_swiss(soon.x, soon.z)
	var is_down: bool = Going.is_down(who)
	found.region = _not(old_id, shape, Regions.at(found.middle, REACHES if is_down else REACHES_IN_AIR))
	if found.region.is_empty() and is_down:
		if shape.inner != null:
			found.region = _not(old_id, shape, Regions.at(_right_behind(who, shape), WorldStream.INTO_INSIDE))
			found.is_right_behind = not found.region.is_empty()
		found.middle = _middle_ahead(who, shape, builds_in)
	return found


static func _not(old_id: StringName, shape: StreamShape, found: Dictionary) -> Dictionary:
	return {} if shape.inner != null and found.get("id", "") == String(old_id) else found


## On foot and on wheels an open place lies where one will be when it stands.
static func _middle_ahead(who: Player, shape: StreamShape, builds_in: float) -> Vector2:
	var flat := Vector2(who.velocity.x, who.velocity.z)
	var way: Vector2 = flat * builds_in * 1.2
	if shape.inner != null and way.length() < MOST_AHEAD:
		# At least so far that one does not leave it again at once.
		way = _heading(who) * MOST_AHEAD
	way = way.limit_length(MOST_AHEAD if flat.length() < QUICK else MOST_AHEAD_QUICK)
	return shape.to_swiss(who.global_position.x + way.x, who.global_position.z + way.y)


## Just outside of the place that still stands, straight on.
static func _right_behind(who: Player, shape: StreamShape) -> Vector2:
	var at := Vector2(who.global_position.x, who.global_position.z)
	var way: Vector2 = _heading(who)
	var far: float = INF
	for axis: int in 2:
		if absf(way[axis]) > 0.001:
			far = minf(far, (signf(way[axis]) * shape.inner.half - at[axis]) / way[axis])
	var end: Vector2 = at + way * (maxf(far, 0.0) + WorldStream.INTO_INSIDE * 2.0 + 2.0)
	return shape.to_swiss(end.x, end.y)


## Where somebody goes; who stands: from the middle of the old place towards the end that is nearest.
static func _heading(who: Player) -> Vector2:
	var flat := Vector2(who.velocity.x, who.velocity.z)
	if flat.length() > 0.5:
		return flat.normalized()
	var at: Vector3 = who.global_position
	return Vector2(signf(at.x), 0.0) if absf(at.x) > absf(at.z) else Vector2(0.0, signf(at.z))
