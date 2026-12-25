extends LabLane
## The car of about 1970: posts to weave through, a ramp, a gap, and a round to
## slide around.

const LONG: float = 200.0
const TOP: float = 2.2
const STEEP: float = 13.0
const GAP: float = 9.0
const BROAD: float = 8.0
const RING: float = 8.5
const RING_AT: float = -172.0

var car: Car

var _highest: float = 0.0
var _longest: float = 0.0
var _cars := Spare.new(func() -> Node: return Car.new())
var _people := Spare.new(func() -> Node: return Figure.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cars.drop()
		_people.drop()


func _init() -> void:
	id = &"car"
	title = "Car of 1970"
	title_de = "Auto von 1970"
	card = &"driving"
	long = LONG
	wide = 30.0


func furnish() -> void:
	_cars.make()
	_people.make()
	var angle: float = deg_to_rad(STEEP)
	var flat: float = TOP / tan(angle)
	LabParts.wedge(self, -BROAD * 0.5, BROAD * 0.5, -88.0, 0.0, -88.0 - flat, TOP)
	LabParts.floor_words(self, "%d°" % int(STEEP), Vector3(BROAD * 0.5 + 1.2, 0, -90.0), 0.6)
	var z: float = -88.0 - flat
	LabParts.floor_words(self, "%.0f m" % GAP, Vector3(0, 0, z - GAP * 0.5), 1.2)
	z -= GAP
	LabParts.wedge(self, -BROAD * 0.5, BROAD * 0.5, z, TOP, z - flat * 1.6, 0.0)
	# The round to slide around.
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = RING - 0.12
	mesh.outer_radius = RING + 0.12
	mesh.rings = 64
	ring.mesh = mesh
	ring.scale.y = 0.06
	ring.position = Vector3(0, 0.02, RING_AT)
	ring.material_override = LabParts.material(LabParts.ACCENT)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _ready() -> void:
	super()
	if car == null:
		_put_up()


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	car = _cars.take() as Car
	car.position = Vector3(1.6, 0.02, -8.0)
	_loose.add_child(car)
	for i: int in 6:
		_post(Vector3(0.0, 0, -26.0 - i * 9.5))
	for i: int in 6:
		var a: float = TAU * i / 6.0
		_post(Vector3(sin(a) * 1.2, 0, RING_AT + cos(a) * 1.2))
	var man := _people.take() as Figure
	man.position = Vector3(9.0, 0, -140.0)
	_loose.add_child(man)


func _post(at: Vector3) -> void:
	var post := KnockPost.new()
	post.position = at
	_loose.add_child(post)


func put_back() -> void:
	var who: Player = player()
	if who != null and who.other_way is Driving:
		who.on_foot()
	super()
	if who != null and hall.current == id:
		OwnCar.of(who).adopt(car)


func arrive(who: Player) -> void:
	OwnCar.of(who).adopt(car)
	_highest = 0.0
	_longest = 0.0


func numbers() -> Array:
	if not is_instance_valid(car):
		return []
	_highest = maxf(_highest, car.global_position.y - global_position.y)
	_longest = maxf(_longest, car.sliding)
	return [["speed", "%d km/h" % roundi(car.velocity.length() * 3.6)], ["highest", "%.1f m" % _highest], ["longest slide", "%.1f s" % _longest]]
