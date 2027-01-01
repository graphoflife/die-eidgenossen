extends LabLane
## The jet: a runway, a wide sky, and towers to fly between. In here it flies at a third of its speed.

const RUNWAY := Vector2(18.0, 330.0)
const RUNWAY_FROM: float = 12.0
const STANDS: float = 16.0
## Towers in pairs, one flies through between them: distance ahead, middle, half the gap, height.
const TOWERS: Array[Vector4] = [Vector4(520, -30, 34, 90), Vector4(700, 40, 30, 110), Vector4(880, -20, 26, 130)]

static var _way: StringName = &"easy"

var jet: Jet

var _fastest: float = 0.0
var _jets := Spare.new(func() -> Node: return Jet.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_jets.drop()


func _init() -> void:
	id = &"jet"
	title = "Alpine Swift"
	title_de = "Alpensegler"
	card = &"jet"
	wide = 130.0
	long = 960.0
	haze = Vector2(220.0, 1500.0)


func furnish() -> void:
	_jets.make()
	var middle := Vector3(0, 0, -RUNWAY_FROM - RUNWAY.y * 0.5)
	add_child(LabParts.slab(middle + Vector3.UP * 0.012, Vector3(RUNWAY.x, 0.024, RUNWAY.y), LabParts.GREY))
	for i: int in 16:
		add_child(LabParts.slab(Vector3(0, 0.028, -RUNWAY_FROM - 20.0 - i * 20.0), Vector3(0.6, 0.012, 10.0), LabParts.WHITE))
	for side: float in [-1.0, 1.0]:
		add_child(LabParts.slab(middle + Vector3(side * RUNWAY.x * 0.5, 0.02, 0), Vector3(0.4, 0.04, RUNWAY.y), LabParts.ACCENT))
		for one: Vector4 in TOWERS:
			for k: int in 4:
				LabParts.box(self, Vector3(one.y + side * (one.z + 5.0), k * one.w * 0.25, -one.x), Vector3(10.0 - k, one.w * 0.25, 10.0 - k), LabParts.ACCENT if k == 3 else LabParts.WHITE)
	add_pad(&"up", UP_PAD, "↑", start, Words.of({title = "Get in", title_de = "Einsteigen"}, "title")).is_chosen = true


func _ready() -> void:
	super()
	if jet == null:
		_put_up()


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	jet = _jets.take() as Jet
	jet.kind = Jet.way
	jet.room = FlightRoom.of(Vector2(position.x, -500.0), Vector2(1250.0, 1250.0), 700.0)
	jet.position = Vector3(0.0, 0.0, -RUNWAY_FROM - STANDS)
	_loose.add_child(jet)


func put_back() -> void:
	_let_out()
	super()


func versions() -> Array[Dictionary]:
	return [{id = &"easy", title = "A: Point and fly", title_de = "A: Zeigen und fliegen"},
			{id = &"feeling", title = "B: Roll and pull", title_de = "B: Rollen und ziehen", card = &"jet_b"}]


func chosen() -> StringName:
	return _way


## Counts for the jet outside too.
func choose_version(version: StringName) -> void:
	_way = version
	Jet.way = Aeroplane.Kind.EASY if version == &"easy" else Aeroplane.Kind.FEELING
	if is_instance_valid(jet):
		jet.kind = Jet.way


## In the seat at once, at the beginning of the runway.
func start() -> void:
	var who: Player = player()
	_let_out()
	jet.go_home()
	who.put_at(jet.global_position + Vector3(-2.2, 0.05, -2.0), 0.0)
	who.get_node(^"CameraRig").set("yaw", 0.0)
	who.go_by(jet.taken_by())
	Prompt.hints(HowTo.pairs(HowTo.find(&"jet" if _way == &"easy" else &"jet_b")))


func _let_out() -> void:
	var who: Player = player()
	if who != null and who.other_way is Driving:
		who.on_foot()


func keeps(who: Player) -> bool:
	return who.other_way is Piloting and is_instance_valid(jet) and jet.flying or who.other_way is WingSuit


func arrive(_who: Player) -> void:
	_fastest = 0.0


func leave(_who: Player) -> void:
	_let_out()


func numbers() -> Array:
	if not is_instance_valid(jet):
		return []
	_fastest = maxf(_fastest, jet.velocity.length())
	return [["speed", "%d km/h" % roundi(jet.velocity.length() * 3.6)], ["fastest", "%d km/h" % roundi(_fastest * 3.6)], ["highest", "%.0f m" % jet.above()], ["throttle", "%d %%" % roundi(jet.throttle * 100.0)]]
