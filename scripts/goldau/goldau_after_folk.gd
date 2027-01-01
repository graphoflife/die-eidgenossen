extends Node3D
## The few who are in the debris in 1807: one digs, one stands at the cross,
## an old man sits on the bench. They say nothing. Their clothes are only a
## rough guess at 1807: plain wool, hats and kerchiefs.

const DIGGER := Vector2(-44.0, -32.5)
const DIGGER_TURN: float = 200.0
## Seen from the cross.
const MOURNER := Vector2(2.5, -2.6)
const GREY := Color(0.105, 0.100, 0.095)
const BLACK := Color(0.038, 0.036, 0.038)

var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1807
	var digger := Digger.new()
	digger.look = _man(rng, &"man_5", GREY)
	digger.look.headwear = FigureLook.Headwear.FELT_HAT
	digger.position = _shape.on_ground(DIGGER)
	digger.rotation_degrees.y = DIGGER_TURN
	add_child(digger)

	var cross: Vector2 = GoldauAfterPlan.CROSS
	var woman := QuietPerson.new()
	woman.look = TownPeople.dress(TownPeople.Kind.MAID, rng)
	woman.look.face = &"woman_3"
	woman.look.headwear = FigureLook.Headwear.KERCHIEF
	woman.look.second_color = Color(0.070, 0.066, 0.066)
	woman.look.hat_color = woman.look.second_color
	woman.look.main_color = BLACK
	woman.look.carries = FigureLook.Carries.NOTHING
	woman.look.apron = false
	woman.pose = QuietPerson.Pose.FOLDED_HANDS
	woman.trade = &"mourner"
	woman.from_hour = 6.5
	_set_down(woman, cross + MOURNER, cross)

	var old := QuietPerson.new()
	old.look = _man(rng, &"old_man", BLACK)
	old.look.age = 0.9
	old.look.hair = Color(0.300, 0.280, 0.255)
	old.look.headwear = FigureLook.Headwear.NONE
	old.trade = &"survivor"
	var bench: Vector2 = cross + GoldauAfterThings.BENCH
	var to_cross: Vector2 = (cross - bench).normalized()
	var feet: Vector2 = bench + to_cross * 0.42 + to_cross.orthogonal() * 0.35
	# The ground slopes away in front of the bench.
	old.seat_height = clampf(_shape.on_ground(bench, GoldauAfterThings.BENCH_HIGH).y - _shape.on_ground(feet).y, 0.35, 0.62)
	_set_down(old, feet, cross)
	old.rotation_degrees.y = GoldauAfterThings.BENCH_TURN + 180.0


func _man(rng: RandomNumberGenerator, face: StringName, coat: Color) -> FigureLook:
	var look: FigureLook = TownPeople.dress(TownPeople.Kind.CRAFTSMAN, rng)
	look.face = face
	look.hair_style = &"short"
	look.apron = false
	look.main_color = coat
	look.hose_left = Color(0.090, 0.070, 0.050)
	look.hose_right = look.hose_left
	look.hat_color = BLACK
	return look


func _set_down(person: QuietPerson, at: Vector2, faces: Vector2) -> void:
	person.position = _shape.on_ground(at)
	person.rotation.y = atan2(at.x - faces.x, at.y - faces.y)
	add_child(person)
