class_name HowTo
extends RefCounted
## The cards that explain a mechanic: one screen, one picture that moves, one or two
## sentences, the buttons. Then one tries it.
##
##   HowTo.show(&"sword")          stops the game, shows the card, goes on afterwards
##   if await HowTo.show(&"sword"): start()    false = left with "back"
##
## All cards live in data/howto/*.json, one file per area, a list of:
##   {"id": "sword", "group": "fight", "order": 10,
##    "title": "Sword", "title_de": "Schwert",
##    "text": "Hit whatever you like.", "text_de": "Schlag, was du willst.",
##    "buttons": [[["use"], "hit", "schlagen"], [["aim"], "guard", "decken"]],
##    "pictures": ["res://assets/howto/sword_1.webp", "..."], "per_second": 6,
##    "level": "fighting", "boards": ["straw", "master"], "reviewed": false}
## buttons: actions of the InputMap (the icons follow the device), English, German.
## pictures: 1 to 12 stills of the real game, 960 x 540, shown one after the other in
## a loop. level: the mechanic as Levels knows it, then the card offers the choice.
## boards: the stations of the practice world that show it before the first try; the
## one with the same id as the card always does.
## A new card appears by itself in the pause menu, in its group.

const FOLDER: String = "res://data/howto/"
## In the order of the list; the words stand in data/words/interface.json.
const GROUPS: Array[StringName] = [&"move", &"fight", &"tools", &"animals", &"travel", &"quiet"]

## A test without a window switches the cards of the boards on; else they are only in its way.
static var at_boards: bool = DisplayServer.get_name() != "headless"

static var _cards: Array[Dictionary] = []
static var _seen: Dictionary[StringName, bool] = {}


static func all() -> Array[Dictionary]:
	if _cards.is_empty():
		for file: String in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".json"):
				_cards.append_array((load(FOLDER + file) as JSON).data)
		_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _place(a) < _place(b))
	return _cards


static func find(id: StringName) -> Dictionary:
	for card: Dictionary in all():
		if card.id == String(id):
			return card
	return {}


static func show(id: StringName) -> bool:
	if find(id).is_empty():
		push_error("There is no card \"%s\" in %s" % [id, FOLDER])
		return true
	if not Pause.can_open():
		return true
	var page := HowToPage.new(id)
	# The page is gone when the game goes on.
	var tries: Array[bool] = [false]
	page.tried.connect(func() -> void: tries[0] = true)
	Pause.open("", page)
	await Pause.closed
	if tries[0]:
		_seen[id] = true
	return tries[0]


## Not tried yet since the game was started.
static func is_new(id: StringName) -> bool:
	return at_boards and id != &"" and not _seen.has(id)


## Every card is new again, for tests.
static func forget() -> void:
	_seen.clear()


static func of_board(board: StringName) -> StringName:
	for card: Dictionary in all():
		if card.id == String(board) or String(board) in card.get("boards", []):
			return StringName(card.id)
	return &""


static func _place(card: Dictionary) -> int:
	return GROUPS.find(StringName(card.get("group", ""))) * 1000 + int(card.get("order", 500))


## The buttons as HintRow wants them.
static func pairs(card: Dictionary) -> Array:
	var made: Array = []
	for one: Array in card.get("buttons", []):
		var actions: Array = (one[0] as Array).map(func(action: String) -> StringName: return StringName(action))
		made.append([actions, one[2] if Words.is_swiss() and one.size() > 2 else one[1]])
	return made
