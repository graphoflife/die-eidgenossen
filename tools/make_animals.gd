extends Node
## Open tools/make_animals.tscn and press F6. Builds every animal and stores it
## in assets/life. Run again after changing anything in scripts/life/models.

## Only these; empty = all.
@export var only: Array[StringName] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(AnimalModel.FOLDER)
	var makers: Dictionary = AnimalCatalogue.makers()
	for id: StringName in makers:
		if not only.is_empty() and not id in only:
			continue
		var start: int = Time.get_ticks_msec()
		var model: AnimalModel = makers[id].call()
		var problem: int = ResourceSaver.save(model, AnimalModel.FOLDER + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%-14s %5d and %4d triangles, %4d ms%s" % [id, _triangles(model.near), _triangles(model.far), Time.get_ticks_msec() - start, "" if problem == OK else "  FAILED"])
	get_tree().quit()


func _triangles(mesh: ArrayMesh) -> int:
	return mesh.surface_get_array_index_len(0) / 3
