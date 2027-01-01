class_name OwnPerson
extends RefCounted
## The main character: whoever the player wants to be. Body and face are one thing,
## clothes another. For every time there is an outfit, for woman and man apart, and any
## outfit may be worn in any time. Kept in Options (person, outfits).
##
##   OwnPerson.look()          for the present year
##   OwnPerson.wears(figure)   false: a story has given the figure another look

const FILE: String = "res://data/outfits.json"
## Made by tools/make_outfit_pictures.tscn.
const PICTURES: String = "res://assets/outfits/%s_%s.png"
## Sheets of all cuts (for man and woman) and beards, made by tools/make_cut_pictures.tscn.
const CUT_PICTURES: Dictionary[bool, String] = {false: "res://assets/people/cuts_man.png", true: "res://assets/people/cuts_woman.png"}
const BEARD_PICTURES: String = "res://assets/people/beards.png"
const TIMES: Array[StringName] = [&"old", &"late", &"today"]
## The first year of the later times.
const LATE_FROM: int = 1800
const TODAY_FROM: int = 1936
## Says that a look was made here.
const MARK: StringName = &"own_person"

const FACES: Dictionary[bool, Array] = {
	false: [&"player", &"man_1", &"man_2", &"man_3", &"man_4", &"man_5", &"man_6", &"man_7", &"apprentice", &"old_man", &"old_man_2"],
	true: [&"woman_2", &"woman_1", &"woman_3", &"woman_4", &"woman_5", &"woman_6", &"old_woman"]}
## Old cuts first, then later ones; any of them for anybody, in any time.
const HAIR_STYLES: Array[StringName] = [&"swept", &"bowl", &"page", &"jaw", &"parted", &"shaggy", &"ring", &"rim", &"loose", &"shoulder", &"knot", &"crown", &"one_plait", &"two_plaits", &"over_ears",
	&"queue", &"water_waves", &"side_parting", &"buzz", &"fade", &"undercut", &"quiff", &"messy", &"curls", &"afro", &"pixie", &"bob", &"tail", &"high_bun", &"long_waves"]
const SKINS: Array[Color] = [Color(0.600, 0.450, 0.375), Color(0.560, 0.405, 0.320), Color(0.500, 0.325, 0.235), Color(0.400, 0.245, 0.160), Color(0.335, 0.195, 0.120), Color(0.210, 0.115, 0.070), Color(0.125, 0.068, 0.044)]
const HAIRS: Array[Color] = [Color(0.030, 0.022, 0.018), Color(0.062, 0.036, 0.022), Color(0.170, 0.092, 0.048), Color(0.130, 0.080, 0.046), Color(0.140, 0.050, 0.022), Color(0.230, 0.085, 0.030), Color(0.200, 0.150, 0.095), Color(0.300, 0.205, 0.105), Color(0.360, 0.270, 0.165), Color(0.300, 0.280, 0.255), Color(0.520, 0.500, 0.470),
	# Dyed, for our own time: red, pink, violet, blue, turquoise, green.
	Color(0.420, 0.020, 0.025), Color(0.620, 0.130, 0.300), Color(0.200, 0.070, 0.380), Color(0.030, 0.110, 0.420), Color(0.025, 0.320, 0.330), Color(0.110, 0.330, 0.060)]
const EYES: Array[Color] = [Color(0.105, 0.150, 0.185), Color(0.085, 0.118, 0.158), Color(0.170, 0.185, 0.190), Color(0.075, 0.105, 0.062), Color(0.105, 0.120, 0.070), Color(0.165, 0.105, 0.036), Color(0.090, 0.040, 0.016)]
const BEARDS: Array[StringName] = [&"none", &"moustache", &"goatee", &"short", &"full", &"long"]
const AGES: Array[float] = [0.12, 0.45, 0.85]
const HEIGHTS: Array[float] = [0.94, 1.0, 1.05]
const BUILDS: Array[float] = [0.93, 1.0, 1.14]
## Dyes and wools for all clothes.
const CLOTHS: Array[Color] = [Color(0.030, 0.028, 0.028), Color(0.110, 0.105, 0.100), Color(0.290, 0.270, 0.235), Color(0.640, 0.600, 0.510), Color(0.110, 0.065, 0.045), Color(0.270, 0.150, 0.070), Color(0.390, 0.220, 0.045), Color(0.250, 0.045, 0.050), Color(0.130, 0.160, 0.060), Color(0.075, 0.130, 0.075), Color(0.120, 0.170, 0.215), Color(0.055, 0.080, 0.140)]
## Fresher ones for clothes of our own time.
const CLOTHS_TODAY: Array[Color] = [Color(0.030, 0.030, 0.034), Color(0.200, 0.200, 0.205), Color(0.640, 0.620, 0.570), Color(0.480, 0.380, 0.230), Color(0.034, 0.052, 0.098), Color(0.060, 0.115, 0.210), Color(0.180, 0.390, 0.560), Color(0.045, 0.210, 0.170), Color(0.110, 0.290, 0.060), Color(0.620, 0.330, 0.035), Color(0.560, 0.090, 0.020), Color(0.480, 0.040, 0.050)]
const HATS: Dictionary[StringName, Array] = {
	&"old": ["NONE", "FELT_HAT", "CAP", "HOOD", "COIF", "STRAW_HAT", "CHAPERON", "KERCHIEF", "VEIL", "IRON_HAT", "FLAT_HAT", "ROLL_VEIL"],
	&"late": ["NONE", "FELT_HAT", "PEAKED_CAP", "KNIT_CAP", "BOWLER", "STRAW_HAT", "LADY_HAT", "HEADSCARF"],
	&"today": ["NONE", "FELT_HAT", "KNIT_CAP", "PEAKED_CAP", "STRAW_HAT", "BALL_CAP", "RAIN_HAT", "SKI_HELMET"]}
const FIRST_OUTFIT: Dictionary[bool, Dictionary] = {
	false: {&"old": &"mercenary", &"late": &"journeyman", &"today": &"t_shirt"},
	true: {&"old": &"traveller", &"late": &"blouse", &"today": &"t_shirt"}}
const FIRST_BODY: Dictionary[bool, Dictionary] = {
	false: {&"face": &"player", &"skin": SKINS[2], &"hair_style": &"jaw", &"hair": HAIRS[2], &"beard": &"none", &"eyes": EYES[0], &"age": AGES[0], &"height": HEIGHTS[1], &"build": BUILDS[1]},
	true: {&"face": &"woman_2", &"skin": SKINS[1], &"hair_style": &"tail", &"hair": HAIRS[4], &"beard": &"none", &"eyes": EYES[3], &"age": AGES[0], &"height": 0.94, &"build": 0.93}}

static var _outfits: Array = []


# --- Body -----------------------------------------------------------------------

static func is_made() -> bool:
	return not Options.person.is_empty()


static func is_woman() -> bool:
	return Options.person.get(&"woman", false)


static func body() -> Dictionary:
	var made: Dictionary = (FIRST_BODY[is_woman()] as Dictionary).merged(Options.person.get(_who(), {}), true)
	made[&"hair_style"] = FigureHead.OLD_NAMES.get(made[&"hair_style"], made[&"hair_style"])
	return made


## Woman and man each keep what was chosen for them.
static func choose_gender(woman: bool) -> void:
	var all: Dictionary = Options.person.duplicate(true)
	all[&"woman"] = woman
	Options.keep(&"person", all)


static func choose(what: StringName, value: Variant) -> void:
	var all: Dictionary = Options.person.duplicate(true)
	all[&"woman"] = is_woman()
	all[_who()] = body().merged({what: value}, true)
	Options.keep(&"person", all)


static func by_chance() -> void:
	var woman: bool = is_woman()
	var made: Dictionary = {&"face": FACES[woman].pick_random(), &"skin": SKINS.pick_random(), &"hair_style": HAIR_STYLES.pick_random(), &"hair": HAIRS.pick_random(),
		&"beard": &"none" if woman or randf() < 0.5 else BEARDS.pick_random(), &"eyes": EYES.pick_random(), &"age": AGES.pick_random(), &"height": HEIGHTS.pick_random(), &"build": BUILDS.pick_random()}
	var all: Dictionary = Options.person.duplicate(true)
	all[&"woman"] = woman
	all[_who()] = made
	Options.keep(&"person", all)


static func _who() -> StringName:
	return &"her" if is_woman() else &"him"


# --- Clothes --------------------------------------------------------------------

static func time_of(year: int) -> StringName:
	return &"today" if year >= TODAY_FROM else (&"late" if year >= LATE_FROM else &"old")


## Everything this person can wear, what suits the time first.
static func outfits(time: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var order: Array[StringName] = [time]
	order.append_array(TIMES.filter(func(one: StringName) -> bool: return one != time))
	for one: StringName in order:
		for piece: Dictionary in _all():
			if StringName(piece.time) == one and piece["for"] in ["both", "woman" if is_woman() else "man"]:
				found.append(piece)
	return found


## The whole wardrobe, for men and women of all times.
static func all_outfits() -> Array:
	return _all()


static func outfit(id: StringName) -> Dictionary:
	for one: Dictionary in _all():
		if StringName(one.id) == id:
			return one
	return {}


## A small picture of it on this person's kind of body, null if there is none.
static func picture_of(id: StringName) -> Texture2D:
	var path: String = PICTURES % ["woman" if is_woman() else "man", id]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func cloths_for(worn: FigureLook) -> Array[Color]:
	return CLOTHS_TODAY if worn.is_today() else CLOTHS


static func name_of(one: Dictionary) -> String:
	return Words.of(one, "name_woman" if is_woman() and one.has("name_woman") else "name")


## What is worn in this time: {"outfit": id, and every single piece that was changed}.
static func clothes(time: StringName) -> Dictionary:
	var kept: Dictionary = Options.outfits.get(_drawer(time), {})
	return kept if not outfit(kept.get(&"outfit", &"")).is_empty() else {&"outfit": FIRST_OUTFIT[is_woman()][time]}


static func put_on(time: StringName, id: StringName) -> void:
	_keep_clothes(time, {&"outfit": id})


static func change_piece(time: StringName, what: StringName, value: Variant) -> void:
	_keep_clothes(time, clothes(time).merged({what: value}, true))


static func _keep_clothes(time: StringName, what: Dictionary) -> void:
	var all: Dictionary = Options.outfits.duplicate(true)
	all[_drawer(time)] = what
	Options.keep(&"outfits", all)


static func _drawer(time: StringName) -> String:
	return "%s_%s" % [_who(), time]


static func _all() -> Array:
	if _outfits.is_empty():
		_outfits = (load(FILE) as JSON).data
	return _outfits


# --- The look -------------------------------------------------------------------

static func look(time: StringName = time_of(WorldTime.year)) -> FigureLook:
	return look_in(clothes(time))


## This person in these clothes: {"outfit": id, and single pieces}.
static func look_in(worn: Dictionary) -> FigureLook:
	var made := FigureLook.new()
	made.set_meta(MARK, true)
	var form: Dictionary = body()
	made.woman = is_woman()
	# The face as it was chosen; another colour of the hair must not change the nose.
	made.own_face = 0.0
	made.face = form[&"face"]
	made.skin = form[&"skin"]
	made.hair_style = form[&"hair_style"]
	made.hair = form[&"hair"]
	made.eyes = form[&"eyes"]
	made.age = form[&"age"]
	made.height = form[&"height"]
	made.stoutness = form[&"build"]
	made.beard_style = form[&"beard"] if form[&"beard"] != &"none" else &""
	dress(made, outfit(worn[&"outfit"]))
	for what: StringName in worn:
		if what != &"outfit":
			made.set(what, worn[what])
	if made.has_long_skirt():
		# In a run a knee may come through: then it is the same cloth.
		made.hose_left = made.main_color * 0.85
		made.hose_right = made.hose_left
	return made


## The clothes of one outfit, on anybody.
static func dress(who: FigureLook, piece: Dictionary) -> void:
	for what: String in piece.wear:
		who.set(what, _value(what, piece.wear[what]))


static func _value(what: String, written: Variant) -> Variant:
	if written is Array:
		return Color(written[0], written[1], written[2])
	match what:
		"garment":
			return FigureLook.Garment[written]
		"headwear":
			return FigureLook.Headwear[written]
		"legs":
			return FigureLook.Legs[written]
		"shoes":
			return FigureLook.Shoes[written]
	return written


static func wears(figure: Figure) -> bool:
	return figure != null and figure.look != null and figure.look.has_meta(MARK)
