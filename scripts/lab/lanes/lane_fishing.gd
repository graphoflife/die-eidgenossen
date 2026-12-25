extends LabLane
## Fishing: a pond in the floor with fish one sees, and on the quay somebody and
## something to throw the catch at.

const NEAR: float = 7.0
const WATER := Vector2(24.0, 22.0)
const STRAW: Array[Vector3] = [Vector3(-9.0, 0, -5.0), Vector3(9.0, 0, -5.0)]
const SHELF := Vector3(11.5, 0, -5.6)
const KINDS: Array[Dictionary] = [{"id": &"quick", "title": "A: Quick", "title_de": "A: Flink"}, {"id": &"real", "title": "B: Real", "title_de": "B: Echt"}]

var _caught: int = 0
var _heaviest: float = 0.0
var _pond: FishPond


func _init() -> void:
	id = &"fishing"
	title = "Fishing"
	title_de = "Fischen"
	card = &"fishing"
	wide = 32.0
	long = 36.0
	paved = NEAR
	add_to_group(&"anglers")


func land() -> LabGround:
	return LabLake.ground(NEAR, WATER)


func furnish() -> void:
	var lake := LabLake.new(WATER)
	lake.position.z = -NEAR
	lake.build()
	add_child(lake)
	_pond = FishPond.new(Vector2(6.5, 5.0), 10, 2)
	_pond.position = Vector3(0, LabLake.LEVEL, -NEAR - 7.5)
	_pond.build()
	add_child(_pond)
	add_pad(&"rod", UP_PAD, "↑", to_the_water, "", {title = "To the water", title_de = "Ans Wasser"}).is_chosen = true
	LabParts.box(self, SHELF, Vector3(2.8, 0.9, 0.4), LabParts.GREY)


func put_up_loose(to: Node3D) -> void:
	for at: Vector3 in STRAW:
		var straw := StrawMan.new()
		straw.position = at
		to.add_child(straw)
	for i: int in 4:
		var jug := Jug.new()
		jug.position = SHELF + Vector3(-0.96 + i * 0.64, 0.9, 0)
		to.add_child(jug)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(QuickFishing.FISHING, QuickFishing.WAY)


func choose_version(version: StringName) -> void:
	PlayWays.choose(QuickFishing.FISHING, version)
	_show_fish()
	if hall.current == id:
		_take_rod(player())


## Whoever fishes by the signs on the water does not see the fish.
func _show_fish() -> void:
	var quick: bool = chosen() == QuickFishing.WAY
	_pond.visible = quick
	_pond.process_mode = Node.PROCESS_MODE_INHERIT if quick and hall.current == id else Node.PROCESS_MODE_DISABLED


func to_the_water() -> void:
	player().put_at(to_global(Vector3(0, 0, -NEAR + 0.9)), 0.0)
	_take_rod(player())


func _take_rod(who: Player) -> void:
	who.take_up(QuickFishing.usual())
	if who.skill is Fishing:
		(who.skill as Fishing).landed.connect(func(_kind: String, kilos: float) -> void: fish_landed(null, kilos))


func arrive(who: Player) -> void:
	_show_fish()
	_take_rod(who)


func leave(who: Player) -> void:
	if who.skill is QuickFishing or who.skill is Fishing:
		who.put_away()
	_away_with_fish(who)
	_show_fish()


func put_back() -> void:
	_away_with_fish(player())
	_caught = 0
	_heaviest = 0.0
	super()


func _away_with_fish(who: Player) -> void:
	for hand: int in 2:
		if who.hands.things[hand] is CaughtFish:
			who.hands.drop(hand)
	for one: Node in get_tree().get_nodes_in_group(CaughtFish.GROUP_CAUGHT):
		one.queue_free()


## Told by QuickFishing.
func fish_landed(_kind: FishKind, kilos: float) -> void:
	if hall.current == id:
		_caught += 1
		_heaviest = maxf(_heaviest, kilos)


func numbers() -> Array:
	return [["caught", str(_caught)], ["heaviest", "%.1f kg" % _heaviest]]
