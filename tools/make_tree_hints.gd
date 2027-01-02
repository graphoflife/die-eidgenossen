extends Node
## Open tools/make_tree_hints.tscn and press F6 (or start it with --headless; some minutes). Plants the forest of every modelled
## place and writes where its trees stand into data/land/trees/, see TreeHints. Run it again after a change of a place's
## land or of the planting rules. Old files do no harm: on a first visit some trees then change at the border.

## Only these; empty = all.
@export var only: Array[StringName] = []
## Goes on where it was stopped.
@export var only_missing: bool = false


func _ready() -> void:
	LandStore.enabled = false
	for region: Dictionary in Regions.all():
		var id := StringName(region.id)
		if only_missing and FileAccess.file_exists(TreeHints.path_of(id)) or not only.is_empty() and not id in only:
			continue
		var began: int = Time.get_ticks_msec()
		WorldTime.use(Regions.year_in(region, 2026))
		TerrainShape.forget()
		TerrainShape.use(id)
		var place: Node = (load(Journey.scene_of(id)) as PackedScene).instantiate()
		var forest: Node = place.get_node_or_null(^"World/Forest")
		if forest == null or not TerrainShape.shared() is TrueShape:
			print("%s: no forest of its own" % id)
			place.free()
			continue
		forest.call(&"build_ahead")
		# Some scenes stand for more than one time and choose the name of their land themselves.
		TreeHints.save(id, PlaceTrees.known(TerrainShape.place).all_trees())
		var known: Dictionary = TreeHints.read(id)
		var count: int = 0
		for kind: String in known.get(Vector2i.ZERO, {}):
			count += (known[Vector2i.ZERO][kind] as Array).size()
		print("%s: %d trees, %d bytes, %.0f s" % [id, count, FileAccess.get_file_as_bytes(TreeHints.path_of(id)).size(), (Time.get_ticks_msec() - began) / 1000.0])
		place.free()
		await get_tree().process_frame
	get_tree().quit()
