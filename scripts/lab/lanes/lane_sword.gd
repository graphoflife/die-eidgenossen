extends LabLane
## The sword: a partner who takes every blow and gets up again, two straw men
## on the left, where the camera does not swing,
## and people who fight back.

const RING: float = -21.0

## Who waits in the ring: kind and weapon.
const COMPANY: Array[Array] = [
	[Fighters.Kind.MERCENARY, &"sword"],
	[Fighters.Kind.ROBBER, &"cudgel"],
	[Fighters.Kind.GUARD, &"spear"],
]

## What one gets in the hand here.
var weapon: StringName = &"sword"

var _straw: Array[StrawMan] = []
var _fighters: Array[Figure] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	id = &"sword"
	title = "Sword"
	title_de = "Schwert"
	card = &"fight"
	_rng.seed = 1476


func furnish() -> void:
	add_pad(&"one", Vector3(-3.4, 0, -9.0), "1", fight.bind(1), "", {title = "Fight one", title_de = "Gegen einen"})
	add_pad(&"three", Vector3(2.6, 0, -9.0), "3", fight.bind(3), "", {title = "Fight three", title_de = "Gegen drei"})
	add_pad(&"stop", Vector3(4.8, 0, -9.0), "S", stopped_by.bind(3), "", {title = "Three bar the way", title_de = "Drei versperren den Weg"})
	_mark_ring()


func _mark_ring() -> void:
	for side: float in [-1.0, 1.0]:
		add_child(LabParts.slab(Vector3(side * 7.0, 0.0, RING), Vector3(0.10, 0.04, 18.0), LabParts.GREY))
		add_child(LabParts.slab(Vector3(0, 0.0, RING + side * 9.0), Vector3(14.1, 0.04, 0.10), LabParts.GREY))


func put_up_loose(to: Node3D) -> void:
	_straw.clear()
	_fighters.clear()
	for x: float in [-5.2, -3.2]:
		var one := StrawMan.new()
		one.position = Vector3(x, 0, -5.6)
		to.add_child(one)
		_straw.append(one)
	var partner: Figure = Fighters.make(Fighters.Kind.MERCENARY, _rng)
	partner.position = Vector3(0.0, 0, -5.4)
	partner.rotation.y = PI
	partner.ready.connect(func() -> void: partner.wake().stays = true)
	to.add_child(partner)


func versions() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for way: StringName in FightWay.ALL:
		all.append({id = way, title = FightWay.get_way(way).title})
	return all


func chosen() -> StringName:
	return Options.fight_way


func choose_version(version: StringName) -> void:
	FightWay.choose(version)
	if player().skill is Wielding:
		(player().skill as Wielding).use_way(FightWay.now())


func arrive(who: Player) -> void:
	who.gear.choose(weapon)
	if not who.gear.drawn:
		who.gear.draw()


func leave(who: Player) -> void:
	who.gear.sheathe()
	put_back()


func numbers() -> Array:
	var hits: int = 0
	for one: StrawMan in _straw:
		hits += one.hits
	return [["hits", str(hits)]]


## So many people who fight back, in the ring.
func fight(many: int) -> void:
	for one: Figure in _company(many):
		one.blow.will.fight(player())


## So many who only want to stop one: they wait, lose heart, give up, or go when
## the weapon is put away.
func stopped_by(many: int) -> void:
	var wills: Array[FigureWill] = []
	for one: Figure in _company(many):
		wills.append(one.blow.will)
	for one: FigureWill in wills:
		one.stop(player(), wills)


func _company(many: int) -> Array[Figure]:
	for old: Figure in _fighters:
		if is_instance_valid(old):
			old.queue_free()
	_fighters.clear()
	arrive(player())
	for i: int in many:
		var one: Figure = Fighters.make(COMPANY[i % COMPANY.size()][0], _rng)
		one.position = Vector3((i - (many - 1) * 0.5) * 3.0, 0, RING - 2.0 - i % 2)
		one.rotation.y = PI
		_loose.add_child(one)
		var will: FigureWill = one.wake()
		will.courage = 0.0
		will.weapon = COMPANY[i % COMPANY.size()][1]
		_fighters.append(one)
	return _fighters
