class_name Deeds
extends RefCounted
## What the player has just done, as others remember it. Blows and deaths come
## by themselves from Figure.struck, see Talker; stories may call these as well.
##
##   Deeds.hit(figure)          somebody was hit; the bystanders saw it
##   Deeds.death(figure)        somebody died; the bystanders remember it for the whole visit
##   Deeds.bumped(talker)       somebody was run into
##
## Everything is forgotten when the player comes to another place.

## Emitted on `events`; `seen` are the people who saw it.
class Events:
	signal happened(what: StringName, at: Vector3, seen: Array[Talker])

## From so far away it is seen, metres.
const SEES_HIT: float = 12.0
const SEES_DEATH: float = 30.0
## So long somebody is out of their mind after a death; then they are cold, seconds.
const SHOCK: float = 40.0

static var events := Events.new()
## Seconds of play in this place, kept by Talking.
static var now: float = 0.0
## Where the last death was, in the world.
static var death_at := Vector3.INF


static func forget() -> void:
	now = 0.0


static func hit(whom: Node3D) -> void:
	var victim: Talker = talker_of(whom)
	if victim != null:
		victim.note(&"hit")
	_seen(&"saw_hit", whom, SEES_HIT)


static func death(whom: Node3D) -> void:
	death_at = whom.global_position
	_seen(&"death", whom, SEES_DEATH)


static func bumped(whom: Talker) -> void:
	whom.note(&"bumped")


static func talker_of(figure: Node) -> Talker:
	return figure.get_node_or_null(^"Talker") as Talker


static func _seen(what: StringName, whom: Node3D, reach: float) -> void:
	var seen: Array[Talker] = []
	for one: Talker in whom.get_tree().get_nodes_in_group(Talker.GROUP):
		if one.figure != whom and one.can_talk() and one.figure.global_position.distance_to(whom.global_position) < reach:
			one.note(what)
			seen.append(one)
	events.happened.emit(what, whom.global_position, seen)
