extends LabLane
## Music: nine pillars that leap with the notes, people who dance when it is
## lively, and a piper who teaches a tune.

const WAY: StringName = &"instrument"
## One plays here, before the pillars.
const STAGE := Vector3(0, 0, -6.6)
const PILLARS := Vector3(0, 0, -13.5)
const DANCE := Vector3(4.6, 0, -9.0)
const PIPER := Vector3(-4.8, 0, -8.2)
const KINDS: Array[Dictionary] = [{"id": &"fife", "title": "A: Fife", "title_de": "A: Pfeife"}, {"id": &"alphorn", "title": "B: Alphorn", "title_de": "B: Alphorn"},
	{"id": &"oergeli", "title": "C: Örgeli", "title_de": "C: Örgeli"}]

var _pillars := NotePillars.new()
var _dancers: Dancers
var _teacher: MusicTeacher
var _effect: MusicEffect
var _heard: Skill
var _notes: int = 0


func _init() -> void:
	id = &"music"
	title = "Music"
	title_de = "Musik"
	card = &"music"
	wide = 18.0
	long = 20.0


func furnish() -> void:
	_pillars.position = PILLARS
	add_child(_pillars)
	add_pad(&"truempi", Vector3(-1.35, 0, PLATES), "D", func() -> void: play_on(&"truempi"), "", {title = "D: Jew's harp", title_de = "D: Maultrommel"})


## People are made when somebody comes for the first time: nobody needs them before.
func _invite() -> void:
	_effect = MusicEffect.new()
	add_child(_effect)
	_dancers = Dancers.new()
	_dancers.dance_from = 0.40
	_dancers.position = DANCE
	add_child(_dancers)
	var look := FigureLook.new()
	look.face = &"man_1"
	look.hair_style = &"parted"
	look.garment = FigureLook.Garment.DOUBLET
	look.headwear = FigureLook.Headwear.CAP
	look.main_color = Color(0.20, 0.055, 0.03)
	look.beard = 0.3
	look.armed = false
	look.feather = false
	look.has_cloak = false
	_teacher = MusicTeacher.new(&"lhomme_arme", look)
	_teacher.position = PIPER
	_teacher.rotation.y = PI - 0.6
	add_child(_teacher)
	var spot := Interactable.new()
	spot.text = "Learn “L'homme armé” from the piper"
	spot.radius = 1.9
	spot.used.connect(func() -> void: _teacher.teach(player()))
	_teacher.add_child(spot)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(WAY, &"fife")


func choose_version(version: StringName) -> void:
	PlayWays.choose(WAY, version)
	if hall.current == id:
		play_on(version)


func play_on(instrument: StringName) -> void:
	player().put_at(to_global(STAGE), 0.0)
	player().take_up(Playing.new(instrument))


func arrive(who: Player) -> void:
	if _dancers == null:
		_invite()
	_all_stand_still(false)
	who.take_up(Playing.new(chosen()))


func leave(who: Player) -> void:
	if who.skill is Playing:
		who.put_away()
	_all_stand_still(true)


func _all_stand_still(still: bool) -> void:
	for one: Node in [_pillars, _effect, _dancers, _teacher]:
		if one != null:
			one.process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT


func put_back() -> void:
	_notes = 0
	if _dancers != null:
		_dancers.coins = 0
	super()


func _process(_delta: float) -> void:
	if hall.current != id or player() == null:
		return
	var now := player().skill as Playing
	if now != _heard and now != null and now.voice != null:
		_pillars.listen(now.voice)
		now.voice.began.connect(func(_note: int, _loud: float) -> void: _notes += 1)
	_heard = now


func numbers() -> Array:
	return [["notes", str(_notes)], ["coins", str(_dancers.coins if _dancers != null else 0)]]
