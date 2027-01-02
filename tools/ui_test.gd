extends Node
## Open tools/ui_test.tscn and press F6, works headless. Checks that every action
## has an icon for keys and gamepad, that hints name real actions, that every
## page of the menu can be used with keys and gamepad alone, that every place
## on the map can be chosen, and the choice of language.

const OWN_FILE: String = "user://ui_test.cfg"
## Files whose texts nobody sees while playing, or that only hold ids.
const NOT_READ: Array[String] = ["res://scripts/weather/sky_controller.gd", "res://scripts/ui/debug_panel.gd", "res://scripts/ui/button_sign.gd", "res://scripts/ui/button_icon.gd"]
## Names and signs that are the same in every language.
const SAME_WORDS: Array[String] = ["Game of the", "Alps", LandCredit.TEXT, "©swisstopo", "V-Sync", "%d km/h", "English", "Schwiizerdütsch", "Normal", "Controller", "Vibration", "Heugümper", "Bergdohle", "Murmeli", "H"]
const SEEN: float = 0.35

var _failures: int = 0


func _ready() -> void:
	_icons()
	_hints()
	_files()
	_texts_in_scripts()
	_panel_words()
	_cards()
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_run.call_deferred(Engine.get_main_loop() as SceneTree)


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Options.file_path = OWN_FILE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OWN_FILE))
	LandLoader.begin(&"ruetli_1291", 1291)
	for kind: Device.Kind in Device.Kind.values():
		await _pages(kind)
	await _map()
	await _language()
	await _speech()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OWN_FILE))
	print("ui test: %d failure(s)" % _failures)
	tree.quit(_failures)


# --- Icons and hints ----------------------------------------------------------------

func _icons() -> void:
	var without: Array[String] = []
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_") and action not in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right"]:
			continue
		for kind: Device.Kind in Device.Kind.values():
			if ButtonSign.of(action, kind).is_empty():
				without.append("%s (%s)" % [action, Device.Kind.find_key(kind)])
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		if ButtonSign.of(action, Device.Kind.PAD)[0].shape != &"face":
			without.append(action + " (no gamepad button)")
	_check("every action has an icon", without.is_empty(), str(without))


func _hints() -> void:
	var wrong: Array[String] = []
	var asked: int = 0
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var script: Script = load(entry.path) as Script
		if not _is_skill(script) or script.is_abstract() or _needs_things(script):
			continue
		var skill := (script as GDScript).new() as Skill
		for pair: Array in skill.hints():
			asked += 1
			_look_at_pair(pair, entry["class"], wrong)
		skill.free()
	for list: Array in [Resting.SITTING, PausePage.ON_FOOT]:
		for pair: Array in list:
			_look_at_pair(pair, "list", wrong)
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/move_lines.json")):
		if line.get("keys"):
			for pair: Variant in line.keys:
				_look_at_pair(pair if pair is Array else [pair, ""], line.id, wrong)
	_check("hints name real actions and have German words", asked > 10 and wrong.is_empty(), "%d looked at %s" % [asked, wrong])


func _look_at_pair(pair: Array, where: String, wrong: Array[String]) -> void:
	for action: Variant in (pair[0] if pair[0] is Array else [pair[0]]):
		if not ButtonSign.exists(StringName(str(action))):
			wrong.append("%s: %s" % [where, action])
	if not _is_known(pair[1]):
		wrong.append("%s: \"%s\"" % [where, pair[1]])


func _is_skill(script: Script) -> bool:
	while script != null:
		if script.get_global_name() == &"Skill":
			return true
		script = script.get_base_script()
	return false


func _needs_things(script: Script) -> bool:
	for method: Dictionary in script.get_script_method_list():
		if method.name == "_init":
			return (method.args as Array).size() > (method.default_args as Array).size()
	return false


# --- Words --------------------------------------------------------------------------

func _is_known(text: String) -> bool:
	return Words.entries.any(func(entry: Dictionary) -> bool: return entry.id == text or entry.en == text)


func _files() -> void:
	var ids: Dictionary = {}
	var wrong: Array[String] = []
	for entry: Dictionary in Words.entries:
		if ids.has(entry.id):
			wrong.append(entry.id + " twice")
		ids[entry.id] = true
		if str(entry.get("de", "")) == "" or not entry.has("reviewed"):
			wrong.append(entry.id + " without German")
		elif (entry.de as String).contains("ß") or (entry.de as String).count("%") != (entry.en as String).count("%"):
			wrong.append(entry.id + " wrongly written")
	var own: Array = Regions.all() + Cards.all(Cards.MISSIONS) + Cards.all(Cards.LANDSCAPES)
	for card: Dictionary in Cards.all(Cards.LANDSCAPES):
		for mood: Dictionary in card.get("moods", []):
			own.append(mood.merged({"id": card.id}))
	for one: Dictionary in own:
		for field: String in Words.FIELDS:
			if one.has(field) and str(one.get(field + "_de", "")) == "":
				wrong.append("%s: %s without German" % [one.id, field])
	_check("every text has its German", wrong.is_empty(), "%d texts %s" % [Words.entries.size(), wrong])
	var font: Font = Ink.font()
	var strange: String = ""
	for entry: Dictionary in Words.entries:
		for letter: String in (entry.de + entry.en) as String:
			if letter != "\n" and not font.has_char(letter.unicode_at(0)) and not strange.contains(letter):
				strange += letter
	_check("the font has all letters", strange == "" and font.has_char("ü".unicode_at(0)), strange)


## "… for the %s near here.": the words hold the whole sentence, once for every filling.
func _is_filled_in(text: String) -> bool:
	return "%s" in text and Words.entries.any(func(entry: Dictionary) -> bool: return (entry.en as String).match(text.replace("%s", "*").replace("%%", "%")))


## Everything a script writes on the screen must stand in data/words/.
func _texts_in_scripts() -> void:
	var patterns: Array[RegEx] = []
	for pattern: String in ["Prompt\\.(?:tell|offer)\\((?:tr\\()?\"([^\"]+)\"", "\\btr\\(\"([^\"]+)\"\\)", "\\.text = (?:tr\\()?\"([^\"]+)\"",
			"\\[&\"\\w+\", \"([^\"]+)\"\\]", "\\], \"([^\"]+)\"\\]", "tation\\(&\"\\w+\", .*?, \"([^\"]+)\", \"", "tation\\(&\"\\w+\", .*?, \"[^\"]+\", \"([^\"]+)\""]:
		patterns.append(RegEx.create_from_string(pattern))
	var missing: Array[String] = []
	var letters := RegEx.create_from_string("[A-Za-z]{2}")
	for path: String in _scripts("res://scripts"):
		if path in NOT_READ:
			continue
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for pattern: RegEx in patterns:
				for found: RegExMatch in pattern.search_all(line):
					var text: String = found.get_string(1)
					if not _is_known(text) and not _is_filled_in(text) and text not in SAME_WORDS and letters.search(text) != null:
						missing.append("%s: \"%s\"" % [path.trim_prefix("res://scripts/"), text])
	for place: StringName in Journey.WORDS:
		if not _is_known(Journey.WORDS[place]):
			missing.append("journey.gd: \"%s\"" % str(Journey.WORDS[place]).c_escape())
	_check("no text of a script lacks German", missing.is_empty(), "\n      ".join(missing))


## The F1 panel makes its names out of ids.
func _panel_words() -> void:
	var names: Array = BridgeTimes.VISITS.keys()
	var key := RegEx.create_from_string("\"([^\"]+)\": *(?:Vector2|[A-Za-z]+[.(])")
	for path: String in _scripts("res://scripts"):
		var source: String = FileAccess.get_file_as_string(path)
		var begin: int = source.find("func places()")
		if begin >= 0:
			for found: RegExMatch in key.search_all(source.substr(begin, maxi(source.find("\nfunc ", begin + 5), begin + 1) - begin)):
				names.append(found.get_string(1))
	names.append_array(BridgeTimes.VISITS.values().map(func(visit: Array) -> String: return visit[5]))
	names.append_array((Season.SHARES.keys() + Quality.LEVELS.keys() + Weather.states.keys()).map(func(id: StringName) -> String: return String(id).capitalize()))
	var line := RegEx.create_from_string("(?:_add_(?:check|slider|heading)\\(|\\[|, \\[|\\.text = )\"([^\"]+)\"")
	for found: RegExMatch in line.search_all(FileAccess.get_file_as_string("res://scripts/ui/debug_panel.gd")):
		names.append(found.get_string(1))
	names.erase("%d    %d / %d, %d m")
	var missing: Array = names.filter(func(text: String) -> bool: return not _is_known(text) and RegEx.create_from_string("[a-z]").search(text) != null)
	_check("the F1 panel has German names", missing.is_empty(), str(missing))


## A card is one screen: short, in both languages, with real buttons and pictures.
func _cards() -> void:
	var wrong: Array[String] = []
	var seen: Array[String] = []
	for card: Dictionary in HowTo.all():
		if card.id in seen:
			wrong.append("%s: twice" % card.id)
		seen.append(card.id)
		if StringName(card.get("group", "")) not in HowTo.GROUPS:
			wrong.append("%s: no such group" % card.id)
		for field: String in ["title", "title_de", "text", "text_de"]:
			if str(card.get(field, "")) == "" or str(card.get(field, "")).length() > 170:
				wrong.append("%s: %s is missing or too long" % [card.id, field])
		for one: Array in card.get("buttons", []):
			if one.size() != 3 or (one[0] as Array).any(func(action: String) -> bool: return not InputMap.has_action(action) and not ButtonSign.GESTURES.has(StringName(action))):
				wrong.append("%s: button %s" % [card.id, one])
		if card.get("buttons", []).is_empty() or card.get("buttons", []).size() > 5:
			wrong.append("%s: 1 to 5 buttons" % card.id)
		for path: String in card.get("pictures", []):
			if not ResourceLoader.exists(path):
				wrong.append("%s: no picture %s" % [card.id, path])
	_check("every card is complete", not seen.is_empty() and wrong.is_empty(), "%d cards %s" % [seen.size(), wrong])


func _scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			found.append_array(_scripts(folder + "/" + file.trim_suffix("/")))
		elif file.ends_with(".gd"):
			found.append(folder + "/" + file)
	return found


# --- Menu ---------------------------------------------------------------------------

func _pages(kind: Device.Kind) -> void:
	var by: String = Device.Kind.find_key(kind)
	var menu := Menu.new(Control.new())
	add_child(menu)
	menu.open(MainPage.new())
	await _wait(SEEN)
	var lines: Array[Node] = menu.page().column.find_children("*", "MenuChoice", true, false)
	_check("%s: the first line has the focus" % by, get_viewport().gui_get_focus_owner() == lines[0], "")
	# All but the last, which ends the game.
	for i: int in lines.size() - 1:
		# Starts a journey instead of a page: tools/practice_test.tscn.
		if (lines[i] as MenuChoice).text == "menu.practice":
			_step_down(kind)
			await _wait(0.1)
			continue
		await _press(kind, true)
		await _wait(SEEN)
		var opened: MenuPage = menu.page()
		var name_of: String = (opened.get_script() as Script).get_global_name()
		_check("%s: line %d opens a page with a focus" % [by, i + 1], not opened is MainPage and get_viewport().gui_get_focus_owner() != null, name_of)
		if opened is MapPage:
			while (opened as MapPage).map == null:
				await get_tree().process_frame
		await _press(kind, false)
		await _wait(SEEN)
		_check("%s: and leads back to the same line" % by, menu.page() is MainPage and get_viewport().gui_get_focus_owner() == lines[i], "")
		_step_down(kind)
		await _wait(0.1)
	_check("%s: Device follows" % by, Device.kind == kind, "")
	menu.queue_free()
	await _wait(0.1)


func _press(kind: Device.Kind, yes: bool) -> void:
	var event: InputEvent
	if kind == Device.Kind.PAD:
		event = InputEventJoypadButton.new()
		(event as InputEventJoypadButton).button_index = JOY_BUTTON_A if yes else JOY_BUTTON_B
	else:
		event = InputEventKey.new()
		(event as InputEventKey).keycode = KEY_ENTER if yes else KEY_ESCAPE
	await _send(event)


func _step_down(kind: Device.Kind) -> void:
	var event: InputEvent
	if kind == Device.Kind.PAD:
		event = InputEventJoypadButton.new()
		(event as InputEventJoypadButton).button_index = JOY_BUTTON_DPAD_DOWN
	else:
		event = InputEventKey.new()
		(event as InputEventKey).keycode = KEY_DOWN
	await _send(event)


func _send(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var one: InputEvent = event.duplicate()
		one.set(&"pressed", down)
		Input.parse_input_event(one)
		await get_tree().process_frame
		await get_tree().process_frame


func _map() -> void:
	for kind: MapPage.Kind in MapPage.Kind.values():
		var menu := Menu.new(Control.new())
		add_child(menu)
		var page := MapPage.new(kind)
		menu.open(page)
		while page.map == null:
			await get_tree().process_frame
		var bad: Array[String] = []
		for i: int in page.places.size():
			page.choose(i)
			for k: int in (page.places[i].versions as Array).size():
				var one: Dictionary = page.places[i].versions[k]
				if one.ready and (page.get("_go") as MenuChoice).disabled and k == page.version:
					bad.append(page.places[i].name)
				if str(one.get("region", "")) != "" and Regions.find(StringName(one.region)).is_empty():
					bad.append(str(one.region))
			await get_tree().process_frame
		_check("map %s: every place can be chosen" % MapPage.Kind.find_key(kind), bad.is_empty(), "%d places %s" % [page.places.size(), bad])
		if kind == MapPage.Kind.WALK:
			await _map_waits_for_click(page)
			page.call(&"_choose_land", Vector2(690000, 200000))
			_check("open land can be chosen", page.chosen_place().versions[page.version].text.contains("metres"), "")
		menu.queue_free()
		await _wait(0.1)


## Passing over a name with the mouse must not change the goal: a wrong journey is annoying.
func _map_waits_for_click(page: MapPage) -> void:
	var lines: Array = page.get("_lines")
	var line: MenuChoice = lines[2]
	Device.kind = Device.Kind.KEYS   # keys and mouse; the tests before end with the controller
	page.choose(1)
	line.release_focus()
	line.mouse_entered.emit()
	await _wait(MapPage.REST + 0.2)
	_check("map: the mouse passing over a name chooses nothing", line.has_focus() and page.now == 1, str(page.now))
	line.pressed.emit()
	_check("map: a click chooses, and the name stays gold", page.now == 2 and line.chosen and not (lines[1] as MenuChoice).chosen, "")
	(lines[3] as MenuChoice).grab_focus()
	await _wait(MapPage.REST + 0.2)
	_check("map: keys and controller still show what they stand on", page.now == 3, str(page.now))


# --- Language -----------------------------------------------------------------------

## Switches in the settings while the pages stand, looks at everything written.
func _language() -> void:
	Options.remembers = true
	Options.choose(&"language", &"en")
	var menu := Menu.new(Control.new())
	add_child(menu)
	menu.open(MainPage.new())
	menu.open(SettingsPage.new())
	await _wait(SEEN)
	var english: Array[String] = _written(menu)
	var row: MenuValue = menu.page().first_focus() as MenuValue
	_check("the language is the first setting", row != null and row.values == Words.LANGUAGES, "")
	var right := InputEventKey.new()
	right.keycode = KEY_RIGHT
	await _send(right)
	_check("one key switches to Schwiizerdütsch", Words.is_swiss() and Options.language == &"de", "")
	var german: Array[String] = _written(menu)
	var stayed: Array[String] = []
	for i: int in mini(english.size(), german.size()):
		if english[i] == german[i] and english[i] not in SAME_WORDS and english[i].to_int() == 0 and english[i].length() > 1:
			stayed.append(english[i])
	_check("no English word stays", english.size() == german.size() and english.size() > 20 and stayed.is_empty(), "%d texts, stayed %s" % [english.size(), stayed])
	_too_long(menu, "German")
	Options.language = &"en"
	Options.read()
	_check("the choice is remembered", Options.language == &"de", "")
	await _send(right)
	_check("and back to English", _written(menu) == english, "")
	_too_long(menu, "English")
	menu.queue_free()
	await _wait(0.1)
	await _other_pages()
	Options.remembers = false


func _other_pages() -> void:
	for language: StringName in Words.LANGUAGES:
		Options.choose(&"language", language)
		var left: Array[String] = []
		for page: MenuPage in [PausePage.new(), PersonPage.new(), ClothesPage.new(), PlayPage.new(), PlayPage.new(true), HowToListPage.new(), LessonsPage.new(), HowToPage.new(&"walking"), MapPage.new(MapPage.Kind.WALK), MapPage.new(MapPage.Kind.MISSIONS)]:
			var menu := Menu.new(Control.new())
			add_child(menu)
			menu.open(page)
			await _wait(0.2)
			for i: int in (page as MapPage).places.size() if page is MapPage else 0:
				(page as MapPage).choose(i)
				await get_tree().process_frame
				left.append_array(_foreign(menu, language))
				_too_long(menu, "%s %d" % [language, i])
			left.append_array(_foreign(menu, language))
			_too_long(menu, String(language))
			menu.queue_free()
			await get_tree().process_frame
		_check("%s: every page is in this language" % language, left.is_empty(), str(left))


## Texts of the other language that are to be seen now.
func _foreign(root: Node, language: StringName) -> Array[String]:
	var other: String = "en" if language == &"de" else "de"
	var found: Array[String] = []
	for text: String in _written(root):
		for entry: Dictionary in Words.entries:
			if (text == entry[other] and entry.en != entry.de and not _means_both(text, language)) or text == entry.id:
				found.append(text)
		for region: Dictionary in Regions.all():
			if text == region.get("name" if other == "en" else "name_de", "") and region.name != region.get("name_de", region.name):
				found.append(text)
	return found


func _means_both(text: String, language: StringName) -> bool:
	return Words.entries.any(func(entry: Dictionary) -> bool: return entry[String(language)] == text)


## What stands on the screen, as it is read.
func _written(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Control", true, false):
		if node is Label:
			found.append(tr((node as Label).text))
		elif node is MenuChoice:
			found.append(tr((node as MenuChoice).text))
		elif node is MenuValue:
			found.append(tr((node as MenuValue).title))
			found.append((node as MenuValue).call(&"_word"))
	return found


func _too_long(root: Node, which: String) -> void:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Control", true, false):
		if node is MenuValue:
			var row := node as MenuValue
			var wide: float = Ink.font().get_string_size(tr(row.title), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT).x + float(row.call(&"_value_wide")) + (MenuValue.BAR + 10.0 if row.is_number() else 0.0)
			if wide > row.size.x:
				found.append(tr(row.title))
		elif node is MenuChoice:
			var line := node as MenuChoice
			if MenuChoice.MOVES + Ink.font(&"light").get_string_size(tr(line.text), HORIZONTAL_ALIGNMENT_LEFT, -1, line.get("_big")).x > line.size.x:
				found.append(tr(line.text))
	if not found.is_empty():
		_check("%s: everything fits" % which, false, str(found))


## What people say stays Swiss German in both.
func _speech() -> void:
	var line: Dictionary = {"gsw": "Schnuuf nor.", "de": "Atme nur.", "en": "Only breathe."}
	var words: Label = Prompt.get("_words")
	var meaning: Label = Prompt.get("_meaning")
	for language: StringName in Words.LANGUAGES:
		Words.use(language)
		Prompt.say(line)
		_check("%s: people speak Swiss German" % language, words.text == "«Schnuuf nor.»" and meaning.text == ("Only breathe." if language == &"en" else ""), "%s / %s" % [words.text, meaning.text])
	Prompt.clear()
	await _teachers(line)
	Prompt.offer("Sit down")
	await _wait(0.1)
	var offered: Array[String] = _written(Prompt)
	_check("offers are German then", "Hinsetzen" in offered, str(offered))
	Words.use(&"en")


## A teacher speaks while the hands are busy: each line stays as long as reading takes.
func _teachers(line: Dictionary) -> void:
	var words: Label = Prompt.get("_words")
	var second: Dictionary = {"gsw": "Jetz fahr.", "de": "Jetzt fahr.", "en": "Now go."}
	Prompt.teach(line, 1.0)
	Prompt.teach(second, 1.0)
	await _wait(1.0)
	_check("the second line does not cut the first", words.text == "«Schnuuf nor.»", words.text)
	Prompt.say({"gsw": "Obacht!", "de": "Achtung!", "en": "Look out!"}, 1.0)
	_check("a warning comes at once", words.text == "«Obacht!»", words.text)
	await _wait(Prompt.reading_least + 1.0)
	_check("then the interrupted line once more", words.text == "«Schnuuf nor.»", words.text)
	await _wait(Prompt.reading_time(line) + 0.3)
	_check("and then the next", words.text == "«Jetz fahr.»", words.text)
	Prompt.clear()
	for topic: Array in LessonsPage.TOPICS:
		var found: Array = LessonsPage.lines_of(topic)
		_check("to be read again: %s" % topic[0], not found.is_empty() and found.all(func(one: Dictionary) -> bool: return one.gsw != "" and one.en != ""), "%d lines" % found.size())


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
