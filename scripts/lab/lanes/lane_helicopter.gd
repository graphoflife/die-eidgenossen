extends LabLane
## A modern helicopter, and one rescue: somebody sits hurt on a ledge high up in
## a wall. Fly there, let down the rope, bring them up and set them down at home.

const PAD := Vector3(-24.0, 0.0, -34.0)
const PAD_WIDE: float = 9.0
## The rock with the ledge: foot, width, height, depth; how high the ledge is.
const ROCK := Vector3(30.0, 0.0, -190.0)
const ROCK_SIZE := Vector3(52.0, 72.0, 26.0)
const LEDGE_HIGH: float = 40.0
const LEDGE := Vector3(9.0, 1.2, 6.0)
## A few towers to fly around, a roof to land on.
const TOWERS: Array[Vector3] = [Vector3(-40, -120, 22), Vector3(-12, -150, 34), Vector3(62, -110, 26)]
const ROOF := Vector3(50.0, 12.0, -60.0)

enum Step {FLY, ROPE, UP, HOME, DONE}

static var _way: StringName = &"easy"
static var _best: Dictionary[StringName, float] = {}

var craft: Helicopter
var person: RescuePerson
var step: Step = Step.FLY
var seconds: float = 0.0

var _counts: bool = false
var _said_near: bool = false

var _crafts := Spare.new(func() -> Node: return Helicopter.new())
var _people := Spare.new(func() -> Node: return RescuePerson.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_crafts.drop()
		_people.drop()


func _init() -> void:
	id = &"helicopter"
	title = "Rescue helicopter"
	title_de = "Rettungshelikopter"
	card = &"helicopter"
	wide = 170.0
	long = 260.0
	haze = Vector2(90.0, 520.0)


func furnish() -> void:
	_crafts.make()
	_people.make()
	# Where it stands: a round plate with an H.
	var plate := CylinderMesh.new()
	plate.top_radius = PAD_WIDE
	plate.bottom_radius = PAD_WIDE
	plate.height = 0.03
	plate.radial_segments = 64
	for one: Array in [[1.0, LabParts.ACCENT, 0.0], [0.94, Color(0.30, 0.33, 0.37), 0.008]]:
		var disc := MeshInstance3D.new()
		disc.mesh = plate
		disc.material_override = LabParts.material(one[1])
		disc.scale = Vector3(one[0], 1, one[0])
		disc.position = PAD + Vector3.UP * (0.012 + one[2])
		add_child(disc)
	for bar: Array in [[Vector3(-1.6, 0, 0), Vector3(0.7, 0.012, 5.2)], [Vector3(1.6, 0, 0), Vector3(0.7, 0.012, 5.2)], [Vector3.ZERO, Vector3(2.6, 0.012, 0.7)]]:
		add_child(LabParts.slab(PAD + bar[0] + Vector3.UP * 0.042, bar[1], LabParts.PLAIN))
	_rock()
	for one: Vector3 in TOWERS:
		LabParts.box(self, Vector3(one.x, 0, one.y), Vector3(8, one.z, 8), LabParts.WHITE)
	LabParts.box(self, Vector3(ROOF.x, 0, ROOF.z), Vector3(18, ROOF.y, 18), LabParts.GREY)
	LabParts.floor_words(self, "H", Vector3(ROOF.x, ROOF.y + 0.03, ROOF.z), 6.0, LabParts.ACCENT)
	var sock := WindSock.new()
	sock.position = PAD + Vector3(-PAD_WIDE - 3.0, 0, -4.0)
	add_child(sock)
	add_pad(&"up", UP_PAD, "↑", start, Words.of({title = "Get in", title_de = "Einsteigen"}, "title")).is_chosen = true


## A wall in steps, a ledge half way up.
func _rock() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i: int in 9:
		var high: float = ROCK_SIZE.y * random.randf_range(0.66, 1.0)
		var x: float = ROCK.x + (i - 4) * ROCK_SIZE.x / 9.0
		LabParts.box(self, Vector3(x, 0, ROCK.z - random.randf_range(0.0, 4.0)), Vector3(ROCK_SIZE.x / 9.0 + 0.4, high, ROCK_SIZE.z), LabParts.GREY if i % 2 == 0 else LabParts.WHITE)
	LabParts.box(self, ledge() - Vector3(0, LEDGE.y, 0), LEDGE, LabParts.ACCENT)


## The middle of the ledge, its upper side.
func ledge() -> Vector3:
	return Vector3(ROCK.x, LEDGE_HIGH, ROCK.z + ROCK_SIZE.z * 0.5 + LEDGE.z * 0.5)


func _ready() -> void:
	super()
	if craft == null:
		_put_up()


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	craft = _crafts.take() as Helicopter
	craft.kind = Helicopter.Kind.EASY if _way == &"easy" else Helicopter.Kind.FEELING
	craft.room = FlightRoom.of(Vector2(position.x, -130.0), Vector2(230.0, 250.0), 130.0)
	craft.position = PAD
	_loose.add_child(craft)
	person = _people.take() as RescuePerson
	person.position = ledge() + Vector3(1.0, 0, -0.8)
	person.rotation.y = PI
	_loose.add_child(person)
	craft.winch.hooked.connect(func(_who: Node3D) -> void: _go(Step.UP))
	craft.winch.aboard.connect(_aboard)
	craft.happened.connect(_heard)
	_from_the_start()


func _from_the_start() -> void:
	seconds = 0.0
	_counts = false
	_said_near = false
	step = Step.FLY


func _go(to: Step) -> void:
	step = to
	_hint()


## What to do next, in one short line.
func _hint() -> void:
	if hall == null or hall.current != id:
		return
	var texts: Dictionary[Step, Dictionary] = {
		Step.FLY: {t = "Fly to the orange smoke", t_de = "Flieg zum orangen Rauch"},
		Step.ROPE: {t = "Hover above them and let down the rope", t_de = "Schwebe über ihnen und lass das Seil hinunter"},
		Step.UP: {t = "Hold still, the rope comes up", t_de = "Ruhig bleiben, das Seil kommt herauf"},
		Step.HOME: {t = "Back to the H and land softly", t_de = "Zurück zum H und sanft landen"},
	}
	if texts.has(step):
		Prompt.tell(Words.of(texts[step], "t"))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(craft):
		return
	if _counts and step != Step.DONE:
		seconds += delta
	if step == Step.FLY and craft.flying and person.state == RescuePerson.State.WAITS:
		var off: Vector3 = craft.global_position - person.global_position
		if Vector2(off.x, off.z).length() < 16.0 and off.y > 2.0:
			_go(Step.ROPE)
			if not _said_near:
				_said_near = true
				Lines.say("rescue_call")


func _aboard(who: Node3D) -> void:
	if who != person:
		return
	person.sit_in(craft.body.bench)
	Lines.say("rescue_aboard")
	_go(Step.HOME)


func _heard(what: StringName) -> void:
	match what:
		&"rose":
			if not _counts:
				_counts = true
				_hint()
		&"landed":
			var off: Vector3 = craft.global_position - global_position - PAD
			if step == Step.HOME and Vector2(off.x, off.z).length() < PAD_WIDE + 2.0:
				_set_down()
		&"broke":
			# Whoever was in it waits on the ledge again: nobody dies in the lab.
			person.wait()
			_from_the_start()


func _set_down() -> void:
	_go(Step.DONE)
	person.walk_to(craft.global_transform * Vector3(1.9, 0, 0.6), craft.global_transform * Vector3(6.5, 0, -2.5))
	Lines.say("rescue_thanks")
	var best: float = _best.get(_way, INF)
	if seconds < best:
		_best[_way] = seconds


func put_back() -> void:
	_let_out()
	super()


func versions() -> Array[Dictionary]:
	return [{id = &"easy", title = "A: Point and hover", title_de = "A: Zeigen und schweben"},
			{id = &"feeling", title = "B: Lean and catch", title_de = "B: Neigen und abfangen", card = &"helicopter_b"}]


func chosen() -> StringName:
	return _way


func choose_version(version: StringName) -> void:
	_way = version
	if is_instance_valid(craft):
		craft.kind = Helicopter.Kind.EASY if version == &"easy" else Helicopter.Kind.FEELING


## In the seat at once, the whole rescue from the beginning.
func start() -> void:
	var who: Player = player()
	_let_out()
	craft.go_home()
	person.wait()
	_from_the_start()
	who.put_at(craft.global_position + Vector3(2.2, 0.05, -0.6), 0.0)
	who.get_node(^"CameraRig").set("yaw", 0.0)
	who.go_by(craft.taken_by())
	Prompt.hints(HowTo.pairs(HowTo.find(&"helicopter" if _way == &"easy" else &"helicopter_b")))


func _let_out() -> void:
	var who: Player = player()
	if who != null and who.other_way is Driving:
		who.on_foot()


## Whoever flies, or hangs on the parachute, still belongs here.
func keeps(who: Player) -> bool:
	return who.other_way is Piloting and is_instance_valid(craft) and craft.flying or who.other_way is WingSuit


func leave(_who: Player) -> void:
	_let_out()


func numbers() -> Array:
	if not is_instance_valid(craft):
		return []
	var best: float = _best.get(_way, INF)
	return [["speed", "%d km/h" % roundi(craft.speed * 3.6)], ["height", "%.0f m" % craft.above()], ["time", Race.clock(seconds)], ["best", Race.clock(best) if best < INF else "-"]]
