class_name FolkPerson
extends RefCounted
## One inhabitant of a town of the kit: which part of the day it is for them, and where they
## are on the way to it. Knows nothing of the player; FolkCrowd moves and shows them.

const RUN: float = 2.6                ## times faster when fleeing or playing

var figure: Figure
var talker: Talker
var day: Array = []
var home: String = ""
var pace: float = 1.1
var cart: Node3D
var hammer: Node3D

## Part of the day, and the line walked to it. `sent` = home before its time.
var stop: int = -1
var sent: bool = false
var line := PackedVector2Array()
var walked: float = 0.0
var long: float = 0.0
var at := Vector2.ZERO
var ahead := Vector2(0, 1)
var now: float = 0.0

## Doors on their ways: [where, leaf].
var doors: Array[Array] = []
## Seconds since they came home; the door closes behind them first.
var home_for: float = 0.0

var skipped: float = 0.0
var unwalked: float = 0.0
var shown: bool = false
var seat := RestPose.new()
var plays: float = 0.0
## So many seconds a fright still lasts: runs home and stays there.
var scared: float = 0.0
var _ring := PackedVector2Array()


## Which part of the day an hour belongs to; before the first it is still the last one's night.
func part_at(hour: float) -> int:
	var found: int = day.size() - 1
	for i: int in day.size():
		if hour >= float(day[i].from):
			found = i
	return found


func act() -> String:
	return "home" if sent else day[stop].act


## Where the cart was left before this part of the day.
func last_trip() -> Vector2:
	for back: int in day.size():
		var before: Dictionary = day[posmod(stop - back, day.size())]
		if before.has("cart"):
			return Vector2(before.at[0], before.at[1])
	return at


## The place of the day they are at or go to; sent home it is their home.
func here() -> Dictionary:
	if sent:
		for one: Dictionary in day:
			if one.act == "home":
				return one
	return day[stop]


func has_arrived() -> bool:
	return walked >= long


func is_indoors() -> bool:
	return act() == "home" and has_arrived()


## at_once = already there, as after loading or when the clock jumps.
func begin(part: int, at_once: bool) -> void:
	var round_tree: PackedVector2Array = _out_of_ring() if stop >= 0 and not at_once else PackedVector2Array()
	stop = part
	_ring = TownPlaces._points(day[part].get("ring", []))
	sent = false
	_walk(round_tree + TownPlaces._points(day[part].way), at_once)


## Home, in the middle of whatever it is.
func send_home(at_once: bool) -> void:
	if sent or act() == "home":
		return
	var back: PackedVector2Array = TownPlaces._points(day[stop].back)
	if not has_arrived() and not at_once:
		# Turn back on the way hither, if that is known; else on from here.
		back.insert(0, at)
	elif not at_once:
		back = _out_of_ring() + back
	sent = true
	_walk(back, at_once)


## From anywhere on the round a child runs to its beginning, where the ways start.
func _out_of_ring() -> PackedVector2Array:
	var rest := PackedVector2Array()
	if act() != "play" or not has_arrived():
		return rest
	var next: int = 0
	for i: int in _ring.size() - 1:
		if at.distance_to(_ring[i]) < at.distance_to(_ring[next]):
			next = i
	rest.append(at)
	rest.append_array(_ring.slice(next + 1))
	return rest


func _walk(new_line: PackedVector2Array, at_once: bool) -> void:
	line = new_line
	long = 0.0
	for i: int in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	walked = long if at_once else 0.0
	home_for = 1000.0 if at_once else 0.0
	plays = 0.0
	_place()


func walk(delta: float, hurry: bool) -> void:
	if act() == "play" and has_arrived():
		_play(delta)
		return
	now = move_toward(now, 0.0 if has_arrived() else pace * (RUN if hurry else 1.0), delta * (6.0 if hurry else 2.0))
	if has_arrived():
		return
	# Slows down for the last step.
	walked = minf(walked + maxf(minf(now, (long - walked) * 1.6 + 0.25), 0.0) * delta, long)
	_place()


func _place() -> void:
	var left: float = walked
	for i: int in line.size() - 1:
		var part: float = line[i].distance_to(line[i + 1])
		if left <= part or i == line.size() - 2:
			at = line[i].lerp(line[i + 1], clampf(left / maxf(part, 0.001), 0.0, 1.0))
			if part > 0.01:
				ahead = (line[i + 1] - line[i]) / part
			return
		left -= part


## Round and round the tree, with stops to catch one's breath.
func _play(delta: float) -> void:
	plays += delta
	var rests: bool = fposmod(plays, 23.0) > 16.0
	now = move_toward(now, 0.0 if rests else pace * RUN, delta * 4.0)
	var middle: Vector2 = (_ring[0] + _ring[8]) * 0.5
	var wide: float = _ring[0].distance_to(middle)
	var angle: float = (at - middle).angle() + now * delta / wide
	at = middle + Vector2.from_angle(angle) * wide
	ahead = Vector2.from_angle(angle + PI * 0.5)
