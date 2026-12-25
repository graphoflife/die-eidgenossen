class_name LightPage
extends MenuPage
## In the pause of a landscape: the lights its card offers.


func _fill() -> void:
	heading("menu.light")
	var landscape: Landscape = Landscape.running()
	for i: int in landscape.moods().size():
		choice(Words.of(landscape.moods()[i], "name"), _use.bind(landscape, i), Ink.TEXT)


func _use(landscape: Landscape, number: int) -> void:
	Pause.close()
	landscape.use_mood(number)
