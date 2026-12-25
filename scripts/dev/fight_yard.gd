class_name FightYard
extends Node3D
## The fencing ground of the test world: a ring, a rack with practice weapons,
## straw men, and the people one can fence with.

const MIDDLE := Vector2(-13.0, 10.0)
const RACK := Vector2(-3.6, 12.5)
## Low wall at the edge of the ring, so that nobody can only walk backwards.
const WALL: Array[Vector2] = [Vector2(-19.6, 6.4), Vector2(-17.4, 3.6)]

@export var radius: float = 7.5
## Beyond this the people of the ring stand still, metres.
@export var asleep_from: float = 60.0

var master: Opponent
var youth: Opponent
var friend: Opponent
var halberdier: Opponent
var straw_men: Array[Node3D] = []
## What the player has taken from the rack.
var chosen: FightWeapon.Kind = FightWeapon.Kind.LONG_SWORD
var stations: Dictionary[StringName, Station] = {}

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1463
	add_to_group(&"fight_yard")
	master = _opponent(FightTemper.master(), Vector2(-13.0, 4.4))
	youth = _opponent(FightTemper.youth(), Vector2(-15.6, 3.9))
	friend = _opponent(FightTemper.friend(), Vector2(-17.0, 2.6))
	halberdier = _opponent(FightTemper.halberdier(), Vector2(-8.6, 4.2))
	_station(&"lesson", Vector2(-20.6, 18.2), 150.0, "First lesson", "Let the master show it", func() -> void: _begin(FightLesson.new(), [master]))
	_station(&"master", Vector2(-16.8, 19.4), 165.0, "The old master", "Fence with the master", func() -> void: fence([master]))
	_station(&"youth", Vector2(-13.0, 19.8), 180.0, "The hothead", "Fence with the hothead", func() -> void: fence([youth]))
	_station(&"two", Vector2(-9.2, 19.4), 195.0, "Two at once", "Fence with both", func() -> void: fence([youth, friend]))
	_station(&"halberdier", Vector2(-5.4, 18.2), 210.0, "The halberdier", "Fence with the halberdier", func() -> void: fence([halberdier]))
	_station(&"straw", Vector2(-22.6, 15.6), 100.0, "Straw men", "Practise alone", func() -> void: fence([]))
	_station(&"three", Vector2(-2.5, 16.8), 225.0, "Three at once", "Fence with three", func() -> void: fence([youth, friend, halberdier]))
	_station(&"feel", Vector2(-24.4, 19.4), 125.0, "Feel", "Compare: before, middle, light", _change_feel)
	stations[&"feel"].say_below("How quick, how hard.\nTry one, change, try again.")
	for i: int in 3:
		var man := StrawMan.new()
		man.position = _shape.on_ground(Vector2(-25.0 - i * 2.2, 12.0 + (i % 2) * 1.2))
		man.rotation.y = PI * 0.5
		add_child(man)
		straw_men.append(man)
	_furnish()


func _process(_delta: float) -> void:
	# With a weapon in hand one may go from board to board, but not in the middle of a fight.
	var skill := _player().skill as Fencing
	var free: bool = skill != null and skill.bout == null
	for one: Station in stations.values():
		one.always = free
	# Nobody sees them breathe from there.
	var far: bool = _player().global_position.distance_to(global_position + _shape.on_ground(MIDDLE)) > asleep_from
	for one: Opponent in [master, youth, friend, halberdier]:
		one.process_mode = PROCESS_MODE_DISABLED if far and one.state == Opponent.State.REST else PROCESS_MODE_INHERIT


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _opponent(who: FightTemper, at: Vector2) -> Opponent:
	var one := Opponent.new(who)
	one.position = _shape.on_ground(at, 0.05)
	one.rotation.y = PI
	add_child(one)
	return one


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> void:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(start)
	add_child(station)
	stations[id] = station


## Empty = alone with the straw men.
func fence(against: Array[Opponent]) -> Fencing:
	var skill := Fencing.new()
	skill.kind = chosen
	return _begin(skill, against)


func _begin(skill: Fencing, against: Array[Opponent]) -> Fencing:
	for one: Opponent in against:
		if one.state == Opponent.State.DOWN or one.state == Opponent.State.FLEE:
			Prompt.tell("Let him get his breath back first.", 2.4)
			skill.free()
			return null
	skill.targets = straw_men
	skill.opponents = against
	skill.ring = _shape.on_ground(MIDDLE)
	_player().take_up(skill)
	return skill


func _change_feel() -> void:
	var style: FightStyle = FightStyle.change()
	Prompt.tell({&"before": "Before: as it was", &"middle": "Middle: quick, with weight", &"light": "Light: quicker, bodies fly further"}[style.id], 4.0)


func _take(kind: FightWeapon.Kind) -> void:
	chosen = kind
	fence([])


func _furnish() -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	# Hazel stakes with a strip of cloth mark the ring.
	const STAKES: int = 14
	for i: int in STAKES:
		var a: float = TAU * (i + 0.5) / STAKES
		var foot: Vector3 = _shape.on_ground(MIDDLE + Vector2(sin(a), cos(a)) * (radius + 1.0))
		var lean := Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
		sketch.stick(foot + Vector3.DOWN * 0.3, foot + Vector3.UP * 1.15 + lean, 0.028, 0.020, 6, BuildingParts.OLD_LOG)
		var out := Vector3(cos(a), 0, -sin(a))
		var top: Vector3 = foot + Vector3.UP * 1.08 + lean
		var red: Color = Color(0.36, 0.05, 0.035, 0.35) if i % 2 == 0 else Color(0.60, 0.54, 0.40, 0.35)
		for back: bool in [false, true]:
			var p: Array[Vector3] = [top, top + out * 0.10, top + out * 0.13 + Vector3.DOWN * 0.32, top + out * 0.02 + Vector3.DOWN * 0.30]
			if back:
				p.reverse()
			sketch.quad(p[0], p[1], p[2], p[3], red)
	dry_wall(sketch, body, _shape.on_ground(WALL[0]), _shape.on_ground(WALL[1]), _rng)
	_rack(sketch, body)
	StreetProps.bench(sketch, Transform3D(Basis(Vector3.UP, PI * 0.5), _shape.on_ground(Vector2(-3.4, 7.4))), 2.2, _rng)
	StreetProps.barrel(sketch, Transform3D(Basis.IDENTITY, _shape.on_ground(Vector2(-3.7, 5.4))), _rng)
	BuildingParts.add_box(body, _shape.on_ground(Vector2(-3.7, 5.4), 0.4), Vector3(0.62, 0.8, 0.62))
	BuildingParts.add_mesh(self, sketch)


## Dry stone, knee-high to hip-high.
static func dry_wall(sketch: MeshSketch, body: StaticBody3D, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var along: Vector3 = (b - a).normalized()
	var turn := Basis(Vector3.UP.cross(along).normalized(), along.cross(Vector3.UP.cross(along).normalized()), along)
	var long: float = a.distance_to(b)
	for row: int in 3:
		var z: float = -0.12 * (row % 2)
		while z < long:
			var piece: float = rng.randf_range(0.28, 0.52)
			sketch.box(a + along * (z + piece * 0.5) + Vector3.UP * (0.12 + row * 0.24), Vector3(0.44 - row * 0.03, 0.235, piece - 0.015), BuildingParts.shade(BuildingParts.STONE, rng, 0.35), turn.rotated(Vector3.UP, rng.randf_range(-0.05, 0.05)))
			z += piece
	BuildingParts.add_box(body, (a + b) * 0.5 + Vector3.UP * 0.36, Vector3(0.46, 0.74, long), turn)


## Two trestles and two rails; each weapon stands in it with its name.
func _rack(sketch: MeshSketch, body: StaticBody3D) -> void:
	var foot: Vector3 = _shape.on_ground(RACK)
	for z: float in [-2.1, 2.1]:
		sketch.stick(foot + Vector3(0.22, -0.2, z), foot + Vector3(-0.02, 1.25, z), 0.05, 0.045, 7, BuildingParts.OLD_LOG)
		sketch.stick(foot + Vector3(-0.26, -0.2, z), foot + Vector3(0.02, 1.25, z), 0.05, 0.045, 7, BuildingParts.OLD_LOG)
	for up: float in [0.30, 1.08]:
		sketch.box(foot + Vector3(-0.04, up, 0), Vector3(0.09, 0.07, 4.4), BuildingParts.shade(BuildingParts.PLANK, _rng))
	BuildingParts.add_box(body, foot + Vector3(0, 0.6, 0), Vector3(0.4, 1.2, 4.4))
	for i: int in 4:
		var kind: FightWeapon.Kind = i as FightWeapon.Kind
		var z: float = 1.5 - i * 1.0
		var weapon := FightWeapon.make(kind)
		var shown: Node3D = weapon.draw()
		var lean := Basis(Vector3.BACK, -0.10)
		shown.transform = Transform3D(lean * Basis(Vector3.UP, PI), foot + Vector3(-0.13, 0.62 if kind == FightWeapon.Kind.HALBERD else 1.02, z))
		if kind != FightWeapon.Kind.HALBERD:
			# Blades hang with the point down.
			shown.transform.basis = lean * Basis(Vector3.RIGHT, PI)
		add_child(shown)
		if weapon.covers_all:
			var shield: Node3D = FightTools.buckler()
			shield.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), foot + Vector3(-0.12, 0.86, z - 0.32))
			add_child(shield)
		var spot := Interactable.new()
		spot.text = tr("Take: %s") % tr(weapon.title())
		spot.radius = 0.95
		spot.used.connect(_take.bind(kind))
		add_child(spot)
		spot.position = foot + Vector3(-0.75, 0, z)
