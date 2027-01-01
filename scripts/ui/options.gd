extends Node
## Autoload "Options". What the player has chosen in the settings, except the
## graphics level, which Quality owns. Volume and full screen only take effect
## when the game starts at the title, so tools and tests are never changed.

signal changed

const SECTION: String = "options"
## Flashes are this bright when they are softened.
const SOFT_FLASH: float = 0.35
const TEXT_SIZES: Dictionary[StringName, float] = {&"small": 0.82, &"normal": 1.0, &"large": 1.3}

## Only the title turns this on: tools and tests never write into the player's
## file, nor change the window.
var remembers: bool = false
## A tool that opens the title sets this first.
var for_tools: bool = false
## The test writes into a file of its own.
var file_path: String = Quality.SETTINGS_FILE

## What the sounds of a place want, see Soundscape.
var usual_volume: float = 0.9

## One of Words.LANGUAGES.
var language: StringName = &"en"
## Shares of what is usual: everything, played instruments, wind, water and animals.
var volume: float = 1.0
var music: float = 1.0
var nature: float = 1.0
## Times the usual speed of looking around.
var look_speed: float = 1.0
var invert_look: bool = false
## The controller. dead_zone: a stick has to leave this share of its way;
## run_press, aim_press: press once instead of holding, see HoldOrPress.
var stick_speed: float = 1.0
var dead_zone: float = 0.2
var swap_sticks: bool = false
var run_press: bool = true
var aim_press: bool = false
var vibration: bool = true
var subtitles: bool = true
var soft_flashes: bool = false
var full_screen: bool = false
var vsync: bool = true
## How large everything is that is written while playing, one of TEXT_SIZES.
var text_size: StringName = &"normal"
## How easy everything is, and one level for single mechanics: ask Levels, not these.
var play_level: int = 0
var play_levels: Dictionary = {}
## One of FightWay.ALL.
var fight_way: StringName = &"guard"
## One of BowWay.ALL.
var bow_way: StringName = &"steady"
## Mechanic -> version: ask PlayWays, not this.
var play_ways: Dictionary = {}
## Drops and stains in a fight, see Blood.
var blood: bool = true
## The small map while playing, one of Minimap.WAYS, and whether it turns with the view.
var minimap: StringName = &"on"
var minimap_turns: bool = false
## Names over the land while flying, see PlaceNames.
var place_names: bool = false
var peak_names: bool = false
## Hints for beginners that have been understood, see FirstHints.
var known_hints: PackedStringArray = []
## Words of a hint -> how often it was followed, see Learned.
var known_uses: Dictionary = {}
## Who the main character is, and what they wear in each time, see OwnPerson.
var person: Dictionary = {}
var outfits: Dictionary = {}

const NAMES: Array[StringName] = [&"language", &"volume", &"music", &"nature", &"look_speed", &"invert_look", &"stick_speed", &"dead_zone", &"swap_sticks", &"run_press", &"aim_press", &"vibration", &"subtitles", &"soft_flashes", &"full_screen", &"vsync", &"known_hints", &"known_uses", &"text_size", &"play_level", &"play_levels", &"blood", &"fight_way", &"bow_way", &"minimap", &"minimap_turns", &"place_names", &"peak_names", &"play_ways", &"person", &"outfits"]


func _ready() -> void:
	read()
	Words.begin()
	# Tools and tests always begin in English.
	Words.use(&"en")
	Weather.flash_share = SOFT_FLASH if soft_flashes else 1.0


func read() -> void:
	var file := ConfigFile.new()
	file.load(file_path)
	for id: StringName in NAMES:
		var stored: Variant = file.get_value(SECTION, id, get(id))
		# An older version may have kept something else under this name.
		if typeof(stored) == typeof(get(id)):
			set(id, stored)


## Called by the title: from now on this is a real game, not a tool.
func begin() -> void:
	remembers = not for_tools
	Words.use(language)
	apply()


func choose(id: StringName, value: Variant) -> void:
	set(id, value)
	Words.use(language)
	apply()
	changed.emit()
	_write(id, value)


## Remembers something that is no setting and changes nothing.
func keep(id: StringName, value: Variant) -> void:
	set(id, value)
	_write(id, value)


## Times the usual size of writing over the open picture. A small window gets
## larger letters: there everything shrinks with it.
func text_scale() -> float:
	return TEXT_SIZES.get(text_size, 1.0) * clampf(sqrt(1080.0 / maxf(get_window().size.y, 1.0)), 1.0, 1.25)


func _write(id: StringName, value: Variant) -> void:
	if not remembers:
		return
	var file := ConfigFile.new()
	file.load(file_path)
	file.set_value(SECTION, id, value)
	file.save(file_path)


func apply_volume() -> void:
	AudioServer.set_bus_volume_linear(0, usual_volume * (volume if remembers else 1.0))


## In tools and tests everything sounds as usual.
func music_db() -> float:
	return linear_to_db(maxf(music, 0.0001)) if remembers else 0.0


func nature_db() -> float:
	return linear_to_db(maxf(nature, 0.0001)) if remembers else 0.0


## Icons read the InputMap, so they change with it.
func apply_sticks() -> void:
	for actions: Array in [[&"move_left", &"move_right", &"move_forward", &"move_back"], [&"look_left", &"look_right", &"look_up", &"look_down"]]:
		var right: bool = (actions[0] == &"look_left") != swap_sticks
		for action: StringName in actions:
			InputMap.action_set_deadzone(action, dead_zone)
			for event: InputEvent in InputMap.action_get_events(action):
				if event is InputEventJoypadMotion:
					var lying: bool = action in [&"move_left", &"move_right", &"look_left", &"look_right"]
					(event as InputEventJoypadMotion).axis = (JOY_AXIS_RIGHT_X if lying else JOY_AXIS_RIGHT_Y) if right else (JOY_AXIS_LEFT_X if lying else JOY_AXIS_LEFT_Y)


func apply() -> void:
	apply_sticks()
	Weather.flash_share = SOFT_FLASH if soft_flashes else 1.0
	apply_volume()
	if DisplayServer.get_name() == "headless" or not remembers:
		return
	var wanted: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != wanted:
		DisplayServer.window_set_vsync_mode(wanted)
	var is_full: bool = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if is_full != full_screen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full_screen else DisplayServer.WINDOW_MODE_WINDOWED)
