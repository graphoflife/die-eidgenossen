extends Control
## Open tools/alps_map_look.tscn and press F6. Pictures of the map of Switzerland and the Alps into .godot/streams_map_*.png.

## Name, middle of the view (Swiss coordinates), metres across.
@export var views: Array[Array] = [
	["map_all", Vector2(800000, 110000), 1050000.0], ["map_border", Vector2(790000, 160000), 180000.0],
	["map_mont_blanc", Vector2(555000, 76000), 60000.0], ["map_glockner", Vector2(998847, 227050), 90000.0]]


func _ready() -> void:
	Options.for_tools = true
	WorldTime.use(2026)
	Season.use(&"summer")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map := SwissMap.new()
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(map)
	for view: Array in views:
		map.begin_at(view[1], view[2])
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/streams_%s.png" % view[0])
		print("picture ", view[0])
	print("map look: done")
	Journey.farewell.quit(0)
