class_name WallHole
extends RefCounted
## Opening in a wall for a door, window or arch. A class and not a Dictionary:
## houses are drawn on several threads, and there GDScript only calculates
## safely with values whose type it knows beforehand.

var x: float           ## middle
var y: float           ## foot
var w: float
var h: float
var rise: float        ## height of the round head, 0 = straight
var lights: int = 1    ## windows side by side


static func make(middle: float, foot: float, width: float, height: float, round_head: float = 0.0) -> WallHole:
	var hole := WallHole.new()
	hole.x = middle
	hole.y = foot
	hole.w = width
	hole.h = height
	hole.rise = round_head
	return hole


func left() -> float:
	return x - w * 0.5


func right() -> float:
	return x + w * 0.5


func top() -> float:
	return y + h


## Where the round head begins.
func spring() -> float:
	return y + h - rise
