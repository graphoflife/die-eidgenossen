class_name LabShape
extends TerrainShape
## The floor of the lab: level, dry and paved, without end. Nothing to work out,
## so it is there at once.


## Ground of lanes that is not level or not dry, set by the hall.
static var grounds: Array[LabGround] = []
## Name of each lane and where one arrives in it, for the maps; set by the hall.
static var names: Dictionary = {}


func _build() -> void:
	heights.resize(RES * RES)
	banks.resize(RES * RES)
	_water_levels.resize(RES * RES)
	_water_levels.fill(-60.0)
	height_texture = _grid_texture(heights)
	water_texture = _grid_texture(_water_levels)
	bank_texture = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_R8))
	var no_forest: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	no_forest.fill(Color(0.0, 0.0, 0.5))
	forest_texture = ImageTexture.create_from_image(no_forest)
	trodden_image = Image.create_empty(4, 4, false, Image.FORMAT_RG8)
	trodden_image.fill(Color(1, 1, 0))
	trodden_texture = ImageTexture.create_from_image(trodden_image)


func height_at(x: float, z: float) -> float:
	for one: LabGround in grounds:
		if one.holds(x, z):
			return one.height_at(x, z)
	return 0.0


func water_level_at(x: float, z: float) -> float:
	for one: LabGround in grounds:
		if one.holds(x, z):
			return one.water_at(x, z)
	return LabGround.DRY


func current_at(x: float, z: float) -> Vector2:
	for one: LabGround in grounds:
		if one.holds(x, z):
			return one.flow_at(x, z)
	return Vector2.UP


func places() -> Dictionary:
	return names


func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	return water_level_at(x, z) > height_at(x, z) - margin


func trodden_distance(_x: float, _z: float) -> float:
	return 0.0


func is_paved(_x: float, _z: float) -> bool:
	return true


## The floor and the white shapes on it.
func floor_kind_at(_x: float, _z: float) -> StringName:
	return &"lab"


func has_farm_life(_x: float, _z: float) -> bool:
	return false


func has_valley_life() -> bool:
	return false


func outer_forest_at(_x: float, _z: float) -> bool:
	return false


func view_distance() -> float:
	return 900.0


## A storm shall not change what one tries here.
func wind_share() -> float:
	return 0.0
