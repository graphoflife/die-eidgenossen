class_name Perches
extends RefCounted
## Ridges of roofs where a bird can sit: log houses of the hamlet, houses of
## the town. town_houses.gd notes the ridge of every house it draws.

const LOG_ROOF_TOP: float = 0.17
## Logs stand out this far from the plan of a wall.
const LOG_OUT: float = 0.135

## Place on the ridge and its direction.
var _spots := PackedVector3Array()
var _along := PackedVector3Array()
## Where swallows build: under the eaves of a barn, +z = away from the wall.
var _eaves: Array[Transform3D] = []


func _init(world: Node) -> void:
	if TerrainShape.shared().is_town():
		for house: Dictionary in TerrainShape.shared().houses():
			if house.has("ridge"):
				var ridge: Transform3D = house.ridge
				_spots.append(ridge.origin)
				_along.append(ridge.basis.z.normalized())
	var hamlet: Node = world.get_node_or_null("Hamlet")
	if hamlet != null:
		for child: Node in hamlet.get_children():
			if child is LogHouse and not child is RoomHouse:
				var house: LogHouse = child
				_spots.append(Ahead.placed(house) * Vector3(0, house.base_height + house.wall_height + house.roof_rise - house.sag * 0.9 + LOG_ROOF_TOP, house.size.y * 0.15))
				_along.append(Ahead.placed(house).basis.z)
				if not house.dressed:
					_note_eaves(house)


## Barns stand open, and nobody drives the birds away.
func _note_eaves(house: LogHouse) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 2:
			var seat := Vector3(side * (house.size.x * 0.5 + LOG_OUT), house.base_height + house.wall_height - 0.10, house.size.y * (0.36 - i * 0.055) * side)
			_eaves.append(Ahead.placed(house) * Transform3D(Basis(Vector3.UP, side * PI * 0.5), seat))


func eaves() -> Array[Transform3D]:
	return _eaves


func near(at: Vector3, reach: float) -> Vector3:
	var start: int = randi()
	for i: int in _spots.size():
		var spot: Vector3 = _spots[(start + i) % _spots.size()]
		if Vector2(spot.x - at.x, spot.z - at.z).length() < reach:
			return spot
	return Vector3.INF


func along(spot: Vector3) -> Vector3:
	var best: int = _spots.find(spot)
	return _along[best] if best >= 0 else Vector3.ZERO
