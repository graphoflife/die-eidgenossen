class_name MainPage
extends MenuPage
## The first page: the name of the game and what one can do.


func _init() -> void:
	super()
	hints = [[&"ui_accept", "hint.choose"]]


## Everything one can do, side by side, with a board and a card each.
func _practise() -> void:
	while not LandLoader.is_done():
		await get_tree().process_frame
	if not Journey.is_busy():
		Journey.travel(&"lab", WorldTime.STORY_YEAR, &"summer")


## Before the first game one says who one is. Only then.
func _as_somebody(go: Callable) -> void:
	if Options.remembers and not OwnPerson.is_made():
		asked.emit(PersonPage.new(go))
	else:
		go.call()


func _map(kind: MapPage.Kind) -> void:
	_as_somebody(func() -> void: asked.emit(MapPage.new(kind)))


func _fill() -> void:
	column.offset_top = 104.0
	column.offset_bottom = -130.0
	column.offset_right = LEFT + 900.0
	column.add_child(GameName.new())
	column.add_child(Ink.label("title.under", Ink.TEXT, Ink.SOFT))
	push_down()
	choice("menu.map", _map.bind(MapPage.Kind.EVERYTHING))
	choice("menu.walk", _map.bind(MapPage.Kind.WALK))
	choice("menu.missions", _map.bind(MapPage.Kind.MISSIONS))
	choice("menu.landscapes", _map.bind(MapPage.Kind.LANDSCAPES))
	choice("menu.practice", _as_somebody.bind(_practise))
	space(20.0)
	choice("menu.person", func() -> void: asked.emit(PersonPage.new()), 24)
	choice("menu.clothes", func() -> void: asked.emit(ClothesPage.new()), 24)
	choice("menu.settings", func() -> void: asked.emit(SettingsPage.new()), 24)
	choice("menu.quit", Journey.farewell.quit, 24)
