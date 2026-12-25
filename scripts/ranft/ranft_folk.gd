extends Node3D
## Those who stay in one place: a few who wait in the yard, Hensli the
## sacristan, Dorothea and her youngest son at the family house, a boy with
## goats above the gorge, and sometimes Niklaus himself. Nobody has a name on
## the screen. What is documented about them: docs/RANFT_1478.md.
## Who walks on the paths is in hamlet_folk.gd.

const GOATHERD := Vector2(-148.0, 2.0)
## Two sit on the first log of RanftThings, the others stand. Each: spot, what
## they look at.
const WAITS: Array[Vector2] = [Vector2(-28.3, -14.5), Vector2(-28.3, -13.4)]
const STANDING: Array[Array] = [[Vector2(-25.4, -15.2), Vector2(-27.0, -16.0)], [Vector2(-26.9, -16.3), Vector2(-25.4, -15.2)]]
## At the corner of the chapel, where he sees who comes.
const SACRISTAN: Array[Vector2] = [Vector2(-25.1, -6.6), Vector2(-28.0, -13.0)]
## Before the house, where the way down into the gorge begins.
const DOROTHEA: Array[Vector2] = [Vector2(-149.2, -246.6), Vector2(-120.0, -200.0)]
const YOUNGEST := Vector2(-152.0, -246.0)

var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1481
	_wait_for_him(rng)
	_family(rng)
	var boy := QuietPerson.new()
	boy.look = TownPeople.dress(TownPeople.Kind.CHILD, rng)
	boy.trade = &"goatherd"
	boy.from_hour = 7.0
	boy.until_hour = 19.0
	_sit(boy, GOATHERD, GOATHERD + Vector2(6.0, 1.0), 0.0)
	var hermit := Hermit.new()
	var seat: Vector2 = preload("res://scripts/ranft/ranft_things.gd").SUNNY_SEAT
	hermit.name = "Hermit"
	_sit(hermit, seat, seat + Vector2.RIGHT, 0.45)


## People with ordinary troubles: a farmer's wife, an old man, a carrier, a maid.
func _wait_for_him(rng: RandomNumberGenerator) -> void:
	var kinds: Array[TownPeople.Kind] = [TownPeople.Kind.WIFE, TownPeople.Kind.ELDER, TownPeople.Kind.CRAFTSMAN, TownPeople.Kind.MAID]
	var hours: Array[Vector2] = [Vector2(7.5, 18.0), Vector2(8.2, 16.5), Vector2(6.8, 14.0), Vector2(9.0, 17.2)]
	for i: int in kinds.size():
		var person := _person(TownPeople.dress(kinds[i], rng), hours[i])
		person.trade = &"pilgrim"
		person.look.apron = false
		# Few can pay for a bright dye.
		person.look.main_color = _faded(person.look.main_color)
		person.look.second_color = _faded(person.look.second_color)
		if i < WAITS.size():
			person.look.carries = FigureLook.Carries.NOTHING
			_sit(person, WAITS[i], RanftPlan.HERMITAGE.at, 0.45)
		else:
			_stand(person, STANDING[i - WAITS.size()][0], STANDING[i - WAITS.size()][1])
	# A servant who takes no pay: undyed wool, nothing on his head.
	var hensli := _person(TownPeople.dress(TownPeople.Kind.JOURNEYMAN, rng), Vector2(5.5, 20.5))
	hensli.name = "Sacristan"
	hensli.look.main_color = Color(0.215, 0.185, 0.145)
	hensli.look.second_color = Color(0.330, 0.300, 0.250)
	hensli.look.headwear = FigureLook.Headwear.NONE
	hensli.look.carries = FigureLook.Carries.NOTHING
	hensli.look.age = 0.45
	_stand(hensli, SACRISTAN[0], SACRISTAN[1])


func _family(rng: RandomNumberGenerator) -> void:
	var dorothea := _person(TownPeople.dress(TownPeople.Kind.WIFE, rng), Vector2(6.5, 19.5))
	dorothea.name = "Dorothea"
	dorothea.look.face = &"woman_2"
	dorothea.look.age = 0.4
	dorothea.look.stoop = 0.0
	dorothea.look.hair = Color(0.120, 0.078, 0.045)
	dorothea.look.main_color = Color(0.085, 0.130, 0.185)
	dorothea.look.apron = true
	dorothea.look.carries = FigureLook.Carries.NOTHING
	_stand(dorothea, DOROTHEA[0], DOROTHEA[1])
	# Ten years old, "upright" (Waldheim). He sits on the log beside her.
	var son := _person(TownPeople.dress(TownPeople.Kind.CHILD, rng), Vector2(7.0, 19.0))
	son.name = "Youngest"
	son.look.face = &"boy"
	son.look.hair_style = &"page"
	son.look.hair = Color(0.060, 0.042, 0.030)
	son.look.garment = FigureLook.Garment.TUNIC
	son.look.headwear = FigureLook.Headwear.NONE
	son.look.main_color = Color(0.200, 0.120, 0.060)
	son.look.height = 0.77
	son.look.stoop = 0.0
	_sit(son, YOUNGEST, DOROTHEA[1], 0.45)


func _faded(color: Color) -> Color:
	var grey: float = color.get_luminance()
	return color.lerp(Color(grey * 1.10, grey, grey * 0.86), 0.62)


func _person(look: FigureLook, hours: Vector2) -> QuietPerson:
	var person := QuietPerson.new()
	person.look = look
	person.from_hour = hours.x
	person.until_hour = hours.y
	# Real people say nothing invented; whoever may talk gets a trade.
	person.trade = &""
	return person


func _stand(person: QuietPerson, spot: Vector2, towards: Vector2) -> void:
	person.pose = QuietPerson.Pose.FOLDED_HANDS
	person.bowed = 4.0
	person.position = _shape.on_ground(spot)
	person.rotation.y = atan2(spot.x - towards.x, spot.y - towards.y)
	add_child(person)


## Feet a step in front of the seat, towards what the person looks at.
func _sit(person: QuietPerson, seat: Vector2, towards: Vector2, high: float) -> void:
	var ahead: Vector2 = (towards - seat).normalized()
	var feet: Vector2 = seat + ahead * 0.42
	var top: float = _shape.on_ground(seat, high).y
	person.position = _shape.on_ground(feet)
	person.seat_height = clampf(top - person.position.y, 0.22, 0.62)
	person.rotation.y = atan2(-ahead.x, -ahead.y)
	add_child(person)
