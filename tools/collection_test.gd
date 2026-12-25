extends Node
## Open tools/collection_test.tscn, press F6 (or --headless): goes from the lab
## through the door of the collection and stands before every group. Does everything
## stand there, with a name in both languages, does nothing overlap, is only one
## group built, are there errors?

## Only this group, by its place along the way; -1 = all of them.
@export var only: int = -1
## Saves a picture of every group here, in a window; empty = none.
@export var pictures: String = ""
## Seconds a group may take on a busy computer.
@export var patience: float = 90.0
## Room one needs to walk between two things, metres.
@export var gap: float = 1.2

const FLOWERS: GDScript = preload("res://scripts/world/flowers.gd")

var _failures: int = 0
var _errors := ErrorCount.new()
var _hall: CollectionHall
var _words: Array[String] = []


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(&"lab"))
	await get_tree().create_timer(1.0).timeout
	_check(LabHall.DOORS.any(func(door: Dictionary) -> bool: return door.id == &"lab_collection"), "the lab has a door to it")
	await _travel(&"lab_collection")
	_hall = get_tree().root.find_children("*", "CollectionHall", true, false)[0]
	_errors_of("arriving")
	for i: int in CollectionHall.GROUPS.size():
		if only < 0 or only == i:
			await _group(i)
	if only < 0:
		_lists()
		await _sky()
	await _travel(&"lab")
	_errors_of("leaving")
	print("collection test: %d failure(s), %d things" % [_failures, _words.size()])
	get_tree().quit(_failures)


func _travel(to: StringName) -> void:
	Journey.travel(to)
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check(TerrainShape.place == to, "%s: arrived" % to)


func _group(index: int) -> void:
	_hall.go_to(index)
	var began: int = Time.get_ticks_msec()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var field: CollectionField = _hall.field
	var called: String = tr(field.group.word)
	while not field.is_complete and Time.get_ticks_msec() - began < patience * 1000.0:
		await get_tree().process_frame
	var things: Array[Exhibit] = field.group.all()
	_check(field.is_complete and _hall.current == index and not things.is_empty(), "%s: %d things stand after %.1f s" % [called, things.size(), (Time.get_ticks_msec() - began) / 1000.0])
	if not field.is_complete:
		return
	var others: Array[Node] = _hall.find_children("*", "CollectionField", false, false)
	_check(others.all(func(one: CollectionField) -> bool: return one == field or not one.visible), "%s: only this group shows" % called)
	var nameless: Array[String] = []
	var unseen: Array[String] = []
	for one: Exhibit in things:
		_words.append(one.word)
		var label: Label3D = one.stand.get_meta(&"label")
		if not one.has_name() or not label.text.begins_with(one.title()):
			nameless.append(one.word)
		if one.area.get_area() < 0.1 or (one.stand.find_children("*", "GeometryInstance3D", true, false).is_empty() and one.word.get_slice(".", 0) != "crop"):
			unseen.append(one.word)
	_check(nameless.is_empty(), "%s: everything has its name %s" % [called, nameless])
	_check(unseen.is_empty(), "%s: everything can be seen %s" % [called, unseen])
	var too_wide: Array = things.filter(func(one: Exhibit) -> bool: return one.area.size.x > CollectionField.WIDE * 0.75 and not one.word.begins_with("crop."))
	_check(too_wide.is_empty(), "%s: nothing is measured far too large %s" % [called, too_wide.map(func(one: Exhibit) -> String: return one.word)])
	_check(_too_close(things).is_empty(), "%s: one can walk round everything %s" % [called, _too_close(things)])
	_errors_of(called)
	if pictures != "" and DisplayServer.get_name() != "headless":
		await _look(index)


func _too_close(things: Array[Exhibit]) -> Array[String]:
	var found: Array[String] = []
	for i: int in things.size():
		for k: int in range(i + 1, things.size()):
			if things[i].area.grow(gap * 0.5).intersects(things[k].area.grow(gap * 0.5)):
				found.append("%s and %s" % [things[i].word, things[k].word])
	return found


## The lists of the game themselves, not what the groups made of them.
func _lists() -> void:
	var wanted: Array[String] = []
	for kind: String in TreeKinds.KINDS:
		wanted.append(("plant." if kind == "hazel" else "tree.") + kind)
	for kind: Dictionary in FLOWERS.KINDS:
		wanted.append("plant." + kind.species)
	for id: StringName in Undergrowth.SPECIES:
		if id != &"":
			wanted.append("plant." + id)
	for id: StringName in AnimalCatalogue.makers():
		wanted.append("animal." + id)
	for id: StringName in Gear.ALL:
		if id != &"fist":
			wanted.append("weapon." + id)
	for kind: String in KitStyles.data().kinds:
		wanted.append("house." + kind)
	for kind: String in KitYard.KINDS:
		if not HeavyThings.ROOM.has(kind):   # they stand among the furniture
			wanted.append("yard." + kind)
	var missing: Array = wanted.filter(func(one: String) -> bool: return one not in _words)
	_check(missing.is_empty(), "%d names out of the lists of the game stand there %s" % [wanted.size(), missing])
	for piece: Dictionary in OwnPerson.all_outfits():
		if not _words.any(func(one: String) -> bool: return one.begins_with("person.%s_" % piece.id)):
			missing.append(piece.id)
	_check(missing.is_empty(), "every outfit is worn %s" % [missing])


## Hour, season and weather can be chosen as in the lab.
func _sky() -> void:
	var light := get_tree().get_first_node_in_group(LabLight.GROUP) as LabLight
	Pause.open()
	await get_tree().process_frame
	_check(Pause.menu.page().find_children("*", "MenuChoice", true, false).any(func(one: MenuChoice) -> bool: return one.text == "menu.light"), "the pause menu offers light and weather")
	Pause.close()
	light.use_season(&"winter")
	light.use_weather(&"snowfall")
	var began: int = Time.get_ticks_msec()
	while not light.is_open and Time.get_ticks_msec() - began < patience * 1000.0:
		await get_tree().process_frame
	_check(light.is_open and Season.current == &"winter" and Weather.target_state == &"snowfall", "the real sky comes, with winter and snow")
	light.to_lab()
	await get_tree().process_frame
	_check(not light.is_open, "and the light of the lab comes back")
	_errors_of("sky")


func _look(index: int) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var from: Vector2 = CollectionHall.arrival(index)
	for view: Array in [["a", Vector3(0, 0, 0)], ["b", Vector3(-9, 0, -5.5)], ["c", Vector3(6, 0, -13)]]:
		player.put_at(Vector3(from.x, 0.05, from.y) + view[1], 0.0)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/collection_%d%s.png" % [pictures, index, view[0]])


func _errors_of(what: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [what, "" if found.is_empty() else ", %d, first %s" % [found.size(), found[0]]])


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
