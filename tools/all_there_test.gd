extends "res://tools/all_ways_test.gd"
## "Where one is, everything is there": goes every way of moving over the open land and counts the pictures in
## which something within 300 m is missing or coarse, see all_there.gd. Goal: none. Heights on the graphics card
## and true waiting only in a window; without one the rest.

const AllThere: GDScript = preload("res://tools/all_there.gd")

## The test fails above this share of the looks, for a run without a window. -1 = only tells. By car and on skis
## it is the grass that is missing: once it grows outside of places too, these go down.
@export var most_share: float = -1.0
## Looks in every so many pictures: the look itself takes some milliseconds.
@export var looks_every: int = 6

var _there: RefCounted
var _picture: int = 0
var _looks: int = 0
var _not_whole: int = 0
## "what, state" -> [looks, nearest, sum of the distances].
var _found: Dictionary[String, Array] = {}


func _go() -> void:
	_there = AllThere.new()
	_picture = 0
	_looks = 0
	_not_whole = 0
	_found.clear()
	await super()
	_tell()


func _each_picture(who: Player) -> void:
	_picture += 1
	if _picture % looks_every != 0:
		return
	_looks += 1
	var stream: WorldStream = Journey.stream
	var missing: Dictionary[String, float] = _there.missing(who)
	_not_whole += int(not missing.is_empty())
	for what: String in missing:
		var key: String = "%-12s %s" % [what, WorldStream.State.keys()[stream.state] + (" changed" if stream.is_changed() else "")]
		var row: Array = _found.get_or_add(key, [0, INF, 0.0])
		row[0] += 1
		row[1] = minf(row[1], missing[what])
		row[2] += missing[what]


func _tell() -> void:
	var share: float = _not_whole / float(maxi(_looks, 1))
	print("THERE %d looks, in %d (%.0f %%) something within 300 m is missing or coarse" % [_looks, _not_whole, share * 100.0])
	var keys: Array = _found.keys()
	keys.sort()
	for key: String in keys:
		var row: Array = _found[key]
		print("THERE   %-34s in %4d looks, nearest %4.0f m, usually from %4.0f m on" % [key, row[0], row[1], row[2] / row[0]])
	if most_share >= 0.0:
		_check(share <= most_share, "everything within 300 m is there, not in %.0f %% of the looks" % (share * 100.0))
