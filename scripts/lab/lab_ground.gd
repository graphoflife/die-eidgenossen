class_name LabGround
extends RefCounted
## Ground of a lane that is not level or not dry. The lane gives it from land(),
## the hall puts it in its place, and LabShape answers for it, so that swimmer,
## camera, horse and skis find height and water as anywhere in the game.

const DRY: float = -60.0

## Inside the lane: x to the right, y = z of the lane (negative = away from the way).
var area := Rect2()
## Height for a point of the lane; the same shape needs bodies to stand on.
var height: Callable
## Where the water stands, DRY = none.
var water: float = DRY
## Part of the area that is under water; without size = all of it.
var wet_area := Rect2()
## Running water: its surface and which way it runs at a point of the lane. Without them it stands still at `water`.
var level: Callable
var flow: Callable

## It lies lower than the floor of the hall, which is left open there. The area
## then needs bodies up to its edges, or one falls out of the world.
var sunk: bool = false

## Set by the hall: where the lane stands.
var middle := Vector2.ZERO


func holds(x: float, z: float) -> bool:
	return area.has_point(Vector2(x, z) - middle)


func height_at(x: float, z: float) -> float:
	return height.call(x - middle.x, z - middle.y)


func flow_at(x: float, z: float) -> Vector2:
	return flow.call(x - middle.x, z - middle.y) if flow.is_valid() else Vector2.UP


func water_at(x: float, z: float) -> float:
	if level.is_valid():
		return level.call(x - middle.x, z - middle.y)
	return water if not wet_area.has_area() or wet_area.has_point(Vector2(x, z) - middle) else DRY
