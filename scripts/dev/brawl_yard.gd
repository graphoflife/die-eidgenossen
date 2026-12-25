class_name BrawlYard
extends Node3D
## A trodden place in the test world where people fight back: one, or three at
## once. With whatever one has in hand, anywhere else it goes the same way.
## Three boards for the three ways of fighting, see FightWay; with a weapon in
## hand the interact button changes the way at once.

const MIDDLE := Vector2(-12.0, 52.0)
const CHANGES_IN: float = 25.0

var stations: Dictionary[StringName, Station] = {}

var _shape: TerrainShape = TerrainShape.shared()
var _fighters: Array[Figure] = []
var _rng := RandomNumberGenerator.new()
var _round: int = 0


func _ready() -> void:
	_rng.seed = 1476
	_station(&"brawl_one", Vector2(-20.0, 58.0), 135.0, "One who fights", "Draw, and fight", func() -> void: begin(1))
	for i: int in FightWay.ALL.size():
		var way: FightWay = FightWay.get_way(FightWay.ALL[i])
		_station(StringName("brawl_" + way.id), Vector2(-16.0 + i * 4.0, 60.8), 170.0 + i * 10.0, way.title, "Fight three this way", func() -> void: _try(way.id))


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> void:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(start)
	add_child(station)
	stations[id] = station


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for one: Station in stations.values():
		one.always = player != null and player.skill is Wielding
	if player == null or not player.skill is Wielding or player.global_position.distance_to(_shape.on_ground(MIDDLE)) > CHANGES_IN:
		return
	for one: Station in stations.values():
		if one.spot.global_position.distance_to(player.global_position) < one.spot.radius:
			return
	if Input.is_action_just_pressed(&"interact"):
		_tell(FightWay.next())


func _try(which: StringName) -> void:
	FightWay.choose(which)
	begin(3)
	_tell(FightWay.now())


func _tell(way: FightWay) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	(player.skill as Wielding).use_way(way)
	Prompt.tell(tr(way.title) + "\n" + tr(way.says), 4.0)


func fighters() -> Array[Figure]:
	return _fighters


func begin(number: int) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for old: Figure in _fighters:
		old.queue_free()
	_fighters.clear()
	if not player.skill is Wielding:
		if Gear.INFO[player.gear.chosen].kind == &"bow":
			player.gear.choose(&"sword")
		player.gear.draw()
	for i: int in number:
		var kind: Fighters.Kind = (_round + i) % Fighters.Kind.size() as Fighters.Kind
		var one: Figure = Fighters.make(kind, _rng)
		add_child(one)
		one.global_position = _shape.on_ground(MIDDLE + Vector2((i - (number - 1) * 0.5) * 3.0, -2.0 - i % 2))
		one.rotation.y = PI
		var will: FigureWill = one.wake()
		will.courage = 0.0
		will.weapon = Fighters.any_weapon(kind, _rng)
		will.fight(player)
		_fighters.append(one)
	_round += 1
