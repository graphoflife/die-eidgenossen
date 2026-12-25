class_name CollectionShape
extends LabShape
## The floor of the collection: that of the lab, and a strip of field for each crop.

const CROPS: GDScript = preload("res://scripts/lab/collection/groups/crops_group.gd")


func _build() -> void:
	super()
	fields = FieldMap.new(self, [] as Array[Array], [] as Array[Array], [] as Array[Array], func(_at: Vector2) -> float: return INF)
	fields.wet = -INF
	fields.lay_out()
	var kinds: Array[String] = CROPS.kinds()
	for i: int in kinds.size():
		var middle: Vector2 = CROPS.spot(i) + Vector2(CollectionHall.middle_of(CROPS), 0.0)
		var along := Vector2(0.0, CROPS.LONG * 0.5)
		fields.add_strip(middle + along, middle - along, CROPS.HALF_WIDE, FieldsPlan.Crop[kinds[i]])


## Name of each group and where one arrives before it, for the maps.
func places() -> Dictionary:
	var found: Dictionary = {}
	for i: int in CollectionHall.GROUPS.size():
		var group: CollectionGroup = CollectionHall.GROUPS[i].new()
		found[String(TranslationServer.translate(group.word))] = CollectionHall.arrival(i)
	return found
