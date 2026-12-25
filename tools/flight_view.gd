extends "res://tools/flight_look.gd"
## Only the view from above, in several seasons: goes straight up and stops there.

@export var seasons: Array[StringName] = [&"spring", &"summer", &"autumn"]
@export var hours: Array[float] = [10.0, 12.0, 16.5]

func _go(_turn: int, to: StringName) -> void:
	Journey.travel(to)
	await get_tree().process_frame
	var flight: Flight = Journey.flight
	flight.walk_seconds = 0.05
	flight.rise_seconds = 0.6
	while flight.stage < 2:
		await get_tree().process_frame
	flight._land = flight._land
	for i: int in seasons.size():
		Season.use(seasons[i])
		flight._grown = 0.15 + 0.3 * i
		for frame: int in 40:
			flight._leaves_at = hours[i]
			flight._takes_hours = 0.0
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(FOLDER + "view_%s.jpg" % seasons[i], 0.9)
	print("view done")
