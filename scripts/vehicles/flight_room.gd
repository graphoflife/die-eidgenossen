class_name FlightRoom
extends RefCounted
## How far one may fly in a place: a wide oval and a height. Nobody hits a wall
## of glass: near the edge whatever flies turns back by itself.

var middle := Vector2.ZERO
var radii := Vector2(1200, 1200)
var top: float = 600.0
## The last part of the way out in which it begins to turn, 0 to 1.
var soft: float = 0.18
## The whole country, see WorldStream: it turns back only before the end of all heights.
var is_country: bool = false
## So far from that end it begins to turn, metres; so high it flies over the land.
const COUNTRY_END := Vector2(1500.0, 4500.0)
const COUNTRY_TOP: float = 5400.0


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
	var made := FlightRoom.new()
	made.is_country = Journey.stream.is_on and TerrainShape.shared() is TrueShape
	return made


## 0 = free, 1 = it has to go back.
func share_out(at: Vector3) -> float:
	if is_country:
		var spot: Vector2 = (TerrainShape.shared() as TrueShape).to_swiss(at.x, at.z)
		var country: Rect2 = _country()
		var inside: Vector2 = (spot - country.position).min(country.end - spot)
		return smoothstep(COUNTRY_END.y, COUNTRY_END.x, minf(inside.x, inside.y))
	var from: Vector2 = (Vector2(at.x, at.z) - middle) / radii
	return smoothstep(1.0 - soft, 1.0, from.length())


## Level way back into the room.
func way_back(at: Vector3) -> Vector3:
	var to: Vector2 = _heart() - Vector2(at.x, at.z)
	return Vector3(to.x, 0, to.y).normalized()


func _heart() -> Vector2:
	return (TerrainShape.shared() as TrueShape).from_swiss(_country().get_center()) if is_country else middle


## 0 = free, 1 = no higher.
func share_up(at: Vector3, highest: float = COUNTRY_TOP) -> float:
	if is_country:
		return smoothstep(highest - 200.0, highest, at.y - TerrainShape.shared().height_at(at.x, at.z))
	return smoothstep(top - 50.0, top, at.y)


## All heights that are known, in Swiss metres.
static func _country() -> Rect2:
	return AlpsLand.area()


## Which way to turn to come back, -1 to 1, positive = to the left; 0 when it already goes there.
func turns_back(at: Vector3, yaw: float) -> float:
	var home: Vector2 = _heart() - Vector2(at.x, at.z)
	return clampf(angle_difference(yaw, atan2(-home.x, -home.y)) * 1.6, -1.0, 1.0)
