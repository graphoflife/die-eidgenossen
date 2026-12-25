extends LabLane
## Swinging: a ring of shavings and one who waits in it. Close to him both grip
## by themselves. Two people look on.

const RING := Vector2(0.0, -11.0)

var _ring: WrestlingRing
var _wrestler: Wrestler
var _won: int = 0
var _lost: int = 0


func _init() -> void:
	id = &"swinging"
	title = "Swinging"
	title_de = "Schwingen"
	card = &"wrestling"
	long = 22.0


func furnish() -> void:
	_ring = WrestlingRing.new()
	_ring.place = Vector2(position.x, 0) + RING
	# The way in stays free.
	_ring.benches_turn = PI
	add_child(_ring)


func put_up_loose(to: Node3D) -> void:
	_won = 0
	_lost = 0
	var look: FigureLook = _plain(0.18, FigureLook.Garment.DOUBLET, Color(0.46, 0.40, 0.29))
	look.height = 1.03
	look.stoutness = 1.10
	look.beard = 0.35
	look.headwear = FigureLook.Headwear.NONE
	look.hose_left = Color(0.20, 0.14, 0.08)
	look.hose_right = Color(0.20, 0.14, 0.08)
	_wrestler = Wrestler.new()
	_stand(to, _wrestler, RING, look)
	var she: FigureLook = _plain(0.3, FigureLook.Garment.KIRTLE, Color(0.30, 0.10, 0.07))
	she.woman = true
	she.face = &"woman_5"
	_stand(to, CraftTeacher.new(), RING + Vector2(-5.0, -3.6), she)
	_stand(to, CraftTeacher.new(), RING + Vector2(5.0, -3.6), _plain(0.7, FigureLook.Garment.TUNIC, Color(0.11, 0.13, 0.17)))


func _stand(to: Node3D, who: CraftTeacher, at: Vector2, look: FigureLook) -> void:
	who.look = look
	who.position = Vector3(at.x, 0, at.y)
	who.rotation.y = PI
	to.add_child(who)


static func _plain(age: float, garment: FigureLook.Garment, color: Color) -> FigureLook:
	var it := FigureLook.new()
	it.has_cloak = false
	it.armed = false
	it.feather = false
	it.slashed_sleeves = false
	it.garment = garment
	it.main_color = color
	it.age = age
	it.face = &"old_man" if age > 0.6 else &"man_2"
	it.beard = 0.8 if age > 0.6 else 0.0
	return it


func _physics_process(_delta: float) -> void:
	if hall.current != id or _wrestler == null:
		return
	var bout: Wrestling = _wrestler.look_for(player(), _ring.middle())
	if bout != null:
		bout.bout_over.connect(_count)


func _count(won: bool) -> void:
	_won += 1 if won else 0
	_lost += 0 if won else 1


func versions() -> Array[Dictionary]:
	return [{id = Wrestling.WAYS[0], title = "A: The right moment", title_de = "A: Der richtige Moment"},
			{id = Wrestling.WAYS[1], title = "B: Strength", title_de = "B: Kraft"}]


func chosen() -> StringName:
	return PlayWays.of(Wrestling.LEVEL, Wrestling.WAYS[0])


func choose_version(version: StringName) -> void:
	PlayWays.choose(Wrestling.LEVEL, version)


## Nobody may hold on to somebody who is taken away.
func put_back() -> void:
	var who: Player = player()
	if who != null and who.skill is Wrestling:
		who.put_away()
	super()


func numbers() -> Array:
	return [["won", str(_won)], ["lost", str(_lost)]]
