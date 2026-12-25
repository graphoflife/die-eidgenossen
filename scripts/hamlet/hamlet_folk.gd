extends "res://scripts/lucerne/townsfolk.gd"
## The few people of a hamlet: they go along its road and lanes, carry, stop
## and talk. Farmers and their families, no merchants and no boatmen.

const FARMERS: Array[TownPeople.Kind] = [TownPeople.Kind.CRAFTSMAN, TownPeople.Kind.WIFE, TownPeople.Kind.CHILD, TownPeople.Kind.ELDER,
	TownPeople.Kind.CARRIER, TownPeople.Kind.MAID, TownPeople.Kind.JOURNEYMAN]
## Lanes shorter than this are only doorsteps.
const SHORTEST: float = 40.0
## People do not walk further from the middle of the hamlet than this.
@export var home_reach: float = 210.0


func _init() -> void:
	count = 9
	talking_groups = 0
	streets = []
	walked = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var plan: HamletPlan = _shape.hamlet
	if plan == null or not plan.farmed:
		count = 0
		meeting_points = []
		return
	for way: GradedWay in _shape.ways:
		var line := PackedVector2Array()
		for i: int in range(0, way.line.size(), 4):
			if way.line[i].distance_to(plan.center) < home_reach:
				line.append(way.line[i])
		if line.size() * 4.0 * GradedWay.STEP > SHORTEST:
			walked.append(streets.size())
			streets.append([way.half * 0.7, line])
	meeting_points = plan.meeting_points
	if walked.is_empty() or not plan.is_lived_in():
		count = 0
		meeting_points = []
	super()


func _any_kind() -> TownPeople.Kind:
	return FARMERS[_rng.randi() % FARMERS.size()]
