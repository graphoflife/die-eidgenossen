class_name HitSpot
extends RefCounted
## Where something that can be hit stands: an upright cylinder. Things with a
## body of their own do not need one.

var thing: Object
var foot := Vector3.ZERO
var radius: float = 0.3
var height: float = 1.7
## False for things: nobody looks at them in a fight, but a bow helps towards them.
var living: bool = true
## For crowds: which one. Comes back as Hit.key.
var key: Variant


static func make(what: Object, stands_at: Vector3, wide: float, high: float, which: Variant = null) -> HitSpot:
	var it := HitSpot.new()
	it.thing = what
	it.foot = stands_at
	it.radius = wide
	it.height = high
	it.key = which
	return it


## The point of the cylinder that is closest to another one.
func closest(to: Vector3) -> Vector3:
	var flat := Vector3(to.x - foot.x, 0, to.z - foot.z).limit_length(radius)
	return Vector3(foot.x + flat.x, clampf(to.y, foot.y, foot.y + height), foot.z + flat.z)
