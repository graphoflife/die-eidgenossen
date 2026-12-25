extends LabLane
## Smithing: forge and anvil, and straw men close by for the weapon one has made.

## The smith looks away from the camera's way: the place is turned by a quarter.
const SMITHY := Vector3(-0.6, 0, -6.2)
const STRAW: Array[Vector3] = [Vector3(-2.2, 0, -14.0), Vector3(0.6, 0, -15.0), Vector3(3.4, 0, -14.0)]
const KINDS: Array[Dictionary] = [{"id": &"quick", "title": "A: Quick", "title_de": "A: Flink"}, {"id": &"real", "title": "B: Real", "title_de": "B: Echt"}]

var _place := SmithyPlace.new()
var _forged: int = 0


func _init() -> void:
	id = &"smithing"
	title = "Smithing"
	title_de = "Schmieden"
	card = &"smithing"
	long = 24.0


func furnish() -> void:
	_place.position = SMITHY
	_place.rotation.y = PI * 0.5
	add_child(_place)
	add_pad(&"forge", UP_PAD, "↑", forge, "", {title = "To the anvil", title_de = "An den Amboss"}).is_chosen = true
	LabParts.box(self, Vector3(0, 0, -20.5), Vector3(12.0, 3.0, 0.3))


func put_up_loose(to: Node3D) -> void:
	for at: Vector3 in STRAW:
		var straw := StrawMan.new()
		straw.position = at
		to.add_child(straw)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(QuickSmithing.SMITHING, QuickSmithing.WAY)


func choose_version(version: StringName) -> void:
	PlayWays.choose(QuickSmithing.SMITHING, version)
	if hall.current == id:
		forge()


func forge() -> void:
	var who: Player = player()
	var stand: Transform3D = _place.at_anvil
	var skill: Skill
	if chosen() == QuickSmithing.WAY:
		var quick := QuickSmithing.new()
		quick.place = _place
		quick.finished.connect(func(_what: StringName) -> void: _forged += 1)
		skill = quick
	else:
		var careful := Smithing.new()
		careful.place = _place
		careful.finished.connect(func(_quality: float) -> void: _forged += 1)
		skill = careful
		stand = _place.at_fire
	who.put_at(Vector3(stand.origin.x, 0.05, stand.origin.z), stand.basis.get_euler().y)
	who.take_up(skill)


func arrive(_who: Player) -> void:
	forge()


func leave(who: Player) -> void:
	if who.skill is QuickSmithing or who.skill is Smithing:
		who.put_away()
	who.gear.sheathe()


func put_back() -> void:
	_forged = 0
	super()


func numbers() -> Array:
	var skill := player().skill as QuickSmithing
	return [["blows", "%d / %d" % [skill.blows, skill.blows_needed] if skill != null else "–"], ["forged", str(_forged)]]


## Beside the anvil again: one more.
func _process(_delta: float) -> void:
	var who: Player = player()
	if hall.current != id or who == null or who.skill != null and not who.gear.drawn:
		return
	if who.global_position.distance_to(_place.at_anvil.origin) < 1.1:
		Prompt.offer("Forge something new", &"interact", _place.anvil.origin)
		if Input.is_action_just_pressed(&"interact"):
			forge()
