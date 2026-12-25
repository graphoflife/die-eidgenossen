class_name FlightRoom
extends RefCounted
## How far one may fly in a place: a wide oval and a height. Nobody hits a wall
## of glass: near the edge whatever flies turns back by itself.

var middle := Vector2.ZERO
var radii := Vector2(1200, 1200)
var top: float = 600.0
## The last part of the way out in which it begins to turn, 0 to 1.
var soft: float = 0.18


static func of(p_middle: Vector2, p_radii: Vector2, p_top: float) -> FlightRoom:
	var made := FlightRoom.new()
	made.middle = p_middle
	made.radii = p_radii
	made.top = p_top
	return made


## The room of the place one is in now.
static func here() -> FlightRoom:
	if TerrainShape.place == &"valley":
		return of(Vector2(0, 36), Vector2(350, 262), ValleyShape.LEVEL + 270.0)
	return FlightRoom.new()


## 0 = free, 1 = it has to go back.
func share_out(at: Vector3) -> float:
	var from: Vector2 = (Vector2(at.x, at.z) - middle) / radii
	return smoothstep(1.0 - soft, 1.0, from.length())


## 0 = free, 1 = no higher.
func share_up(at: Vector3) -> float:
	return smoothstep(top - 50.0, top, at.y)


## Which way to turn to come back, -1 to 1, positive = to the left; 0 when it already goes there.
func turns_back(at: Vector3, yaw: float) -> float:
	var home: Vector2 = middle - Vector2(at.x, at.z)
	return clampf(angle_difference(yaw, atan2(-home.x, -home.y)) * 1.6, -1.0, 1.0)
