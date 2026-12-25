class_name QuayShores
extends DrawnShores
## Lake and Reuss at Lucerne since the quays were built.


func _init(land: SwissLand, zero: Vector2) -> void:
	super(land, zero)
	var north: PackedVector2Array = QuayPlan.river_bank()
	north.append_array(QuayPlan.promenade().slice(1))
	var south: PackedVector2Array = QuayPlan.south_bank()
	_note(north, 0.0)
	_note(south, 0.0)
	_water = north
	south.reverse()
	_water.append_array(south)
	_sort_pieces()


## See TownShores.flow_at().
func flow_at(at: Vector2) -> Color:
	return Color(0.0, 0.5, smoothstep(-520.0, -380.0, at.x), lerpf(0.14, 0.06, smoothstep(-560.0, -420.0, at.x)))
