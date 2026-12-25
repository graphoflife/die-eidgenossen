extends "res://tools/flight_look.gd"
## The same journey for the movie writer: the film begins when the traveller
## stands ready. Writes the time of each stage, to cut by. Start it with
## --write-movie .godot/flight/film.avi --fixed-fps 30 --resolution 1280x720

func _go(_turn: int, to: StringName) -> void:
	print("CUT start %d" % Engine.get_frames_drawn())
	await get_tree().create_timer(0.8).timeout
	Journey.travel(to)
	await get_tree().process_frame
	var flight: Flight = Journey.flight
	var stage: int = -1
	while is_instance_valid(flight) and Journey.is_busy():
		if flight.stage != stage:
			stage = flight.stage
			print("CUT stage%d %d" % [stage, Engine.get_frames_drawn()])
		await get_tree().process_frame
	print("CUT arrived %d" % Engine.get_frames_drawn())
	await get_tree().create_timer(1.5).timeout
	print("CUT end %d" % Engine.get_frames_drawn())
