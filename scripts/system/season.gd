extends Node
## Autoload "Season". The only owner of the time of year; remembers the choice.
## The days pass within a season and stop at its last one: only the player or the
## story moves on to the next season.
## Scripts read `current` and listen to `changed`. Shaders read the global
## `season`: x = spring, y = summer, z = autumn, w = winter, together 1.

signal changed(id: StringName)

const SETTINGS_FILE: String = "user://settings.cfg"
const SHARES: Dictionary = {
	&"spring": Vector4(1, 0, 0, 0), &"summer": Vector4(0, 1, 0, 0),
	&"autumn": Vector4(0, 0, 1, 0), &"winter": Vector4(0, 0, 0, 1),
}

## First day, day one starts with, last day of each season, counted from 1 January
## as the sun has it (today's calendar). Below 1 = the year before.
const DAYS: Dictionary = {&"spring": Vector3i(80, 114, 151), &"summer": Vector3i(152, 191, 243), &"autumn": Vector3i(244, 297, 324), &"winter": Vector3i(-40, 24, 59)}

var current: StringName = &"spring"
var day: int = 114


func _ready() -> void:
	var file := ConfigFile.new()
	file.load(SETTINGS_FILE)
	var stored: StringName = file.get_value("world", "season", &"spring")
	use(stored if SHARES.has(stored) else &"spring")


## Switch without remembering it, for tools.
func use(id: StringName) -> void:
	current = id
	day = (DAYS[id] as Vector3i).y
	RenderingServer.global_shader_parameter_set(&"season", SHARES[id])
	changed.emit(id)


## Another day of the same season, counted from 1 January; keeps to its first and last day.
func set_day(number: int) -> void:
	day = clampi(number, (DAYS[current] as Vector3i).x, (DAYS[current] as Vector3i).z)


## Switch and remember it for the next start.
func choose(id: StringName) -> void:
	use(id)
	var file := ConfigFile.new()
	file.load(SETTINGS_FILE)
	file.set_value("world", "season", id)
	file.save(SETTINGS_FILE)


## Called by DayClock at midnight.
func next_day() -> void:
	day = mini(day + 1, (DAYS[current] as Vector3i).z)


## The date as people of that year wrote it. Until 1584 Lucerne used the old
## calendar, which ran some days behind the sun.
func date_text() -> String:
	const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	const LENGTHS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var left: int = day
	if WorldTime.year < 1584:
		@warning_ignore("integer_division")
		var century: int = WorldTime.year / 100
		@warning_ignore("integer_division")
		left -= century - century / 4 - 2
	left = posmod(left - 1, 365)
	var month: int = 0
	while left >= LENGTHS[month]:
		left -= LENGTHS[month]
		month += 1
	return ("%d. %s" if Words.is_swiss() else "%d %s") % [left + 1, tr(MONTHS[month])]


## Picks one of four values, in the order of the year.
func pick(spring: Variant, summer: Variant, autumn: Variant, winter: Variant) -> Variant:
	return {&"spring": spring, &"summer": summer, &"autumn": autumn, &"winter": winter}[current]
