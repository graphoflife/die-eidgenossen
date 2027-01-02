class_name WayRun
extends RefCounted
## One round of the way-finding game: where one is, where one is to go, how often it went well. It goes on for ever,
## also over a change of place or aeroplane: there is one at a time, or none.

## Nearer than this one has found it, metres.
const NEAR: Dictionary[FlightNet.Kind, float] = {FlightNet.Kind.TOWN: 1500.0, FlightNet.Kind.PASS: 1000.0, FlightNet.Kind.PEAK: 1200.0, FlightNet.Kind.MOUTH: 1300.0}
## So often each kind of goal is chosen, compared with the others.
const LIKES: Dictionary[FlightNet.Kind, float] = {FlightNet.Kind.TOWN: 1.0, FlightNet.Kind.PASS: 1.5, FlightNet.Kind.PEAK: 0.45, FlightNet.Kind.MOUTH: 0.8}
## And so often a goal that no valley leads to, straight over the ridges.
const STRAIGHT: float = 0.15
## Shortest and longest way that is asked for, km.
const LONG := Vector2(4.0, 45.0)
## Where one has been among the last so many, one is hardly sent again.
const REMEMBERS: int = 16

## Who begins where they fly is sent to one of the so many nearest knots.
const AROUND: int = 12

## So many goals one may choose from in the easy game.
const OFFERS: int = 3

static var now: WayRun

## Easy: one chooses the next goal out of three, is told the way, and may ask for a hint, names and the net.
## Hard: the name of the goal, and nothing else.
var is_easy: bool = false
## What there is to choose from. The first one counts until somebody chooses.
var offers: Array[FlightNet.Way] = []
## FlightNet.OPEN_SKY until the first goal is found, for whoever began where they flew.
var here: int
var goal: int
var way: FlightNet.Way
var found: int = 0
var hints: int = 0
var _been: Array[int] = []
var _dice := RandomNumberGenerator.new()


## chance: the same number gives the same round, for tests. from: begin there, Swiss coordinates; else at any knot.
func _init(easy: bool = false, chance: int = -1, from: Vector2 = Vector2.INF) -> void:
	is_easy = easy
	FlightNet.read()
	if chance >= 0:
		_dice.seed = chance
	else:
		_dice.randomize()
	if from.is_finite():
		here = FlightNet.OPEN_SKY
		_look_around(from)
		return
	while true:
		here = _dice.randi_range(0, FlightNet.knots.size() - 1)
		var knot: FlightNet.Knot = FlightNet.knots[here]
		if knot.kind != FlightNet.Kind.PEAK and knot.neighbours() >= 3:
			break
	_go_on()


func choose(which: int) -> void:
	way = offers[which]
	goal = way.other(here)


func words() -> String:
	return FlightNet.words(way, here) if is_easy else FlightNet.say("ways.find") % FlightNet.title_of(goal)


func goal_at() -> Vector2:
	return FlightNet.knots[goal].at


## Somebody flew from one spot to the other in this moment, Swiss coordinates. True = found; then the next goal is set.
func flew(from: Vector2, to: Vector2) -> bool:
	if Geometry2D.get_closest_point_to_segment(goal_at(), from, to).distance_to(goal_at()) > NEAR[FlightNet.knots[goal].kind]:
		return false
	found += 1
	here = goal
	_go_on()
	return true


## The first goals for whoever begins where they fly. Not the one right below: that would be found at once.
func _look_around(from: Vector2) -> void:
	var near: Array[FlightNet.Way] = []
	for knot: int in FlightNet.knots.size():
		if FlightNet.knots[knot].neighbours() >= 2 and from.distance_to(FlightNet.knots[knot].at) > LONG.x * 1000.0:
			near.append(FlightNet.way_from(from, knot))
	near.sort_custom(func(a: FlightNet.Way, b: FlightNet.Way) -> bool: return a.km < b.km)
	near.resize(AROUND)
	var weights := PackedFloat32Array()
	for one: FlightNet.Way in near:
		weights.append(LIKES[FlightNet.knots[one.lower].kind])
	_offer_some(near, weights)


func _go_on() -> void:
	var before: int = _been.back() if not _been.is_empty() else -1
	_been.append(here)
	if _been.size() > REMEMBERS:
		_been.pop_front()
	var choices: Array[FlightNet.Way] = FlightNet.knots[here].ways
	var weights := PackedFloat32Array()
	for one: FlightNet.Way in choices:
		var to: int = one.other(here)
		var weight: float = LIKES[FlightNet.knots[to].kind]
		if FlightNet.knots[to].neighbours() < 2:
			weight *= 0.001
		if one.km < LONG.x or one.km > LONG.y:
			weight *= 0.02
		# Rivers and valleys are what it is about.
		if one.is_view and FlightNet.knots[to].kind != FlightNet.Kind.PEAK:
			weight *= STRAIGHT
		if to == before:
			weight *= 0.0001
		elif to in _been:
			weight *= 0.03
		weights.append(weight)
	_offer_some(choices, weights)


func _offer_some(choices: Array[FlightNet.Way], weights: PackedFloat32Array) -> void:
	offers.clear()
	for i: int in OFFERS if is_easy else 1:
		var which: int = _dice.rand_weighted(weights)
		# A knot at the edge has fewer ways: then there is less to choose from.
		if which < 0:
			break
		offers.append(choices[which])
		for k: int in choices.size():
			if choices[k].other(here) == choices[which].other(here):
				weights[k] = 0.0
	choose(0)
