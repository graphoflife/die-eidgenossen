class_name Marker
extends RefCounted
## The one spot the player has marked on the map of a place. It goes away when he
## gets there, or when he marks another.

const REACHED: float = 7.0

static var _at := Vector2.INF
static var _place: StringName = &""


static func put(at: Vector2) -> void:
	_at = at
	_place = TerrainShape.place


static func take_away() -> void:
	_at = Vector2.INF


## INF = none in this place.
static func here() -> Vector2:
	return _at if _place == TerrainShape.place else Vector2.INF


static func reached_from(at: Vector2) -> bool:
	return here() != Vector2.INF and at.distance_to(_at) < REACHED
