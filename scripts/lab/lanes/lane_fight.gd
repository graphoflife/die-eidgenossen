extends LabLane
## People who fight back: a round with few, one with more, then a wave. How they
## stand, warn, take turns, fall and run is FigureWill and FigureBlow; here are
## only the rounds. A few who can bear something, or many who fall at once.

const WAY: StringName = &"opponents"
const KINDS: Array[Dictionary] = [{"id": &"hard", "title": "A: Few and hard", "title_de": "A: Wenige harte"},
	{"id": &"weak", "title": "B: Many and weak", "title_de": "B: Viele schwache"}]
## Three rounds each, and in each the groups that come one after the other.
const ROUNDS: Dictionary[StringName, Array] = {&"hard": [[1], [3], [2, 2, 3]], &"weak": [[3], [6], [5, 5, 5]]}
## Who they are: kind and weapon, in turn.
const PEOPLE: Dictionary[StringName, Array] = {
	&"hard": [[Fighters.Kind.MERCENARY, &"sword"], [Fighters.Kind.MERCENARY, &"halberd"], [Fighters.Kind.MERCENARY, &"two_hander"]],
	&"weak": [[Fighters.Kind.ROBBER, &"cudgel"], [Fighters.Kind.ROBBER, &"dagger"], [Fighters.Kind.ROBBER, &"axe"],
		[Fighters.Kind.ROBBER, &"cudgel"], [Fighters.Kind.ROBBER, &"axe"], [Fighters.Kind.ROBBER, &"dagger"]],
}
## A usual blow of the sword takes 1.
const HARD: float = 4.5
const WEAK: float = 0.9
const RING := Vector3(0, 0, -15.5)
const RING_HALF := Vector2(7.6, 8.5)
## Where people step into the ring; the three furthest from the player count.
const GATES: Array[Vector3] = [Vector3(0, 0, -8), Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-7, 0, 3), Vector3(7, 0, 3)]
## They wait until one comes so close, metres.
const BEGINS_AT: float = 8.5
## Seconds between two who step in; the next group comes when so few are left.
const BETWEEN: float = 0.16
const NEXT_AT: int = 1
const BREATH: float = 1.6
## Who has lost runs so long, seconds, then is gone. So many lie there at most.
const RUNS_FOR: float = 3.0
const MOST_LYING: int = 8

enum State {WAITS, FIGHTS, BREATHES, OVER}

static var _best: Dictionary[StringName, float] = {}

var state: State = State.OVER
var round_now: int = 0
var beaten: int = 0
var seconds: float = 0.0

## For each version one spare for each place in PEOPLE.
var _people: Dictionary[StringName, Array] = {}
var _standing: Array[Figure] = []
## Those who are out of it, and for how many seconds.
var _lost: Dictionary[Figure, float] = {}
## Groups still to come in this round, and people of the present one.
var _groups: Array = []
var _to_come: int = 0
var _slot: int = 0
var _wait: float = 0.0
## Fought from the first round on without a fall: only that counts as a time.
var _whole: bool = true
var _here: bool = false


func _init() -> void:
	id = &"fight"
	title = "People who fight back"
	title_de = "Leute, die sich wehren"
	card = &"fight"
	wide = 18.0
	long = 31.0


func furnish() -> void:
	for side: float in [-1.0, 1.0]:
		add_child(LabParts.slab(RING + Vector3(side * RING_HALF.x, 0, 0), Vector3(0.10, 0.04, RING_HALF.y * 2.0), LabParts.GREY))
		add_child(LabParts.slab(RING + Vector3(0, 0, side * RING_HALF.y), Vector3(RING_HALF.x * 2.0 + 0.1, 0.04, 0.10), LabParts.GREY))
	add_pad(&"one", Vector3(3.0, 0, -5.8), "1", begin.bind(0), "", {title = "Round one", title_de = "Erste Runde"})
	add_pad(&"two", Vector3(4.8, 0, -5.8), "2", begin.bind(1), "", {title = "Round two", title_de = "Zweite Runde"})
	add_pad(&"wave", Vector3(6.6, 0, -5.8), "3", begin.bind(2), "", {title = "The wave", title_de = "Die Welle"})
	for way: StringName in PEOPLE:
		var all: Array[Spare] = []
		for i: int in PEOPLE[way].size():
			# Each its own dice: they are made on several cores at once.
			var dice := RandomNumberGenerator.new()
			dice.seed = 1476 + i * 7 + PEOPLE.keys().find(way) * 100
			var kind: Fighters.Kind = PEOPLE[way][i][0]
			var hard: bool = way == &"hard"
			var one := Spare.new(func() -> Node:
				var made: Figure = Fighters.make(kind, dice)
				_dress(made.look, hard)
				return made)
			one.make()
			all.append(one)
		_people[way] = all


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for all: Array in _people.values():
			for one: Spare in all:
				one.drop()


## From afar one sees who is dangerous: tall, broad, in red and gold with a cloak;
## or small and grey under a hood.
func _dress(look: FigureLook, hard: bool) -> void:
	if hard:
		look.height = 1.13
		look.stoutness = 1.24
		look.main_color = Color(0.34, 0.018, 0.012)
		look.second_color = Color(0.72, 0.42, 0.04)
		look.hose_left = look.main_color
		look.hose_right = Color(0.60, 0.33, 0.03)
		look.hat_color = Color(0.20, 0.012, 0.010)
		look.has_cloak = true
		look.cloak_color = Color(0.040, 0.030, 0.030)
		look.lining_color = Color(0.60, 0.33, 0.03)
	else:
		look.height *= 0.93
		look.stoutness = 0.96
		look.headwear = FigureLook.Headwear.HOOD


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	return PlayWays.of(WAY, KINDS[0].id)


func choose_version(version: StringName) -> void:
	PlayWays.choose(WAY, version)
	if _here:
		begin(0)


func arrive(who: Player) -> void:
	_here = true
	if not who.life.woke.is_connected(_up_again):
		who.life.woke.connect(_up_again)
	begin(0)


func leave(who: Player) -> void:
	_here = false
	who.life.woke.disconnect(_up_again)
	who.gear.sheathe()
	put_back()


func put_back() -> void:
	_clear()
	super()
	state = State.OVER
	if _here:
		begin(0)


func numbers() -> Array:
	var best: float = _best.get(chosen(), INF)
	return [["round", str(round_now + 1)], ["beaten", str(beaten)], ["best", Race.clock(best) if best < INF else "-"]]


## The first ones stand there and begin when one comes close, or strikes. Whoever
## is in the ring already sees them come from its edge.
func begin(which: int) -> void:
	_clear()
	beaten = 0
	seconds = 0.0
	_whole = which == 0
	_arm()
	_open(which, to_local(player().global_position).z > RING.z + RING_HALF.y - 1.0)


func _clear() -> void:
	for one: Figure in _standing + _lost.keys():
		one.queue_free()
	_standing.clear()
	_lost.clear()
	_groups.clear()
	_to_come = 0


## Who fell wakes in the lane again and has the same round before him.
func _up_again() -> void:
	hall.go_to(id)
	begin(round_now)
	_whole = false


func _arm() -> void:
	var gear: Gear = player().gear
	if Gear.INFO[gear.chosen].kind not in [&"blade", &"pole"]:
		gear.choose(&"sword")
	# `drawn` still says yes in the moment in which one has been put somewhere else.
	if not player().skill is Wielding:
		gear.draw()


func _open(which: int, waits: bool) -> void:
	round_now = which
	_groups = (ROUNDS[chosen()][which] as Array).duplicate()
	_slot = 0
	state = State.WAITS if waits else State.FIGHTS
	_next_group()


func _next_group() -> void:
	_to_come = _groups.pop_front()
	_wait = 0.0


func _physics_process(delta: float) -> void:
	if not _here:
		return
	_wait -= delta
	_send_off(delta)
	if state == State.OVER:
		return
	if state == State.BREATHES:
		if _wait <= 0.0:
			_open(round_now + 1, false)
		return
	if _to_come > 0 and _wait <= 0.0:
		_wait = BETWEEN
		_to_come -= 1
		_step_in()
	if state == State.WAITS:
		if _to_come == 0 and _standing.any(_is_disturbed):
			state = State.FIGHTS
			for one: Figure in _standing:
				one.blow.will.fight(player())
		return
	seconds += delta
	for one: Figure in _standing.duplicate():
		if _has_lost(one):
			_standing.erase(one)
			_lost[one] = 0.0
			beaten += 1
		elif not one.blow.will.is_against() and not one.blow.is_down() and not player().life.is_down():
			# Tired, or too far away: nobody goes home before it is decided.
			one.blow.will.fight(player())
	if _to_come > 0:
		return
	if not _groups.is_empty() and _standing.size() <= NEXT_AT:
		_next_group()
	elif _standing.is_empty():
		_won()
	elif _groups.is_empty() and _standing.size() == 1 and _slot > 1:
		# The last one has seen enough: after one more wound he runs.
		_standing[0].blow.will.had_enough = 0.8


func _is_disturbed(one: Figure) -> bool:
	return one.blow.busy() or one.global_position.distance_to(player().global_position) < BEGINS_AT


func _has_lost(one: Figure) -> bool:
	return one.blow.life <= 0.0 or one.blow.will.wish == FigureWill.Wish.FLEE


func _won() -> void:
	if round_now < ROUNDS[chosen()].size() - 1:
		state = State.BREATHES
		_wait = BREATH
		return
	state = State.OVER
	if _whole:
		_best[chosen()] = minf(_best.get(chosen(), INF), seconds)
	Prompt.tell(tr("All beaten") + "\n" + Race.clock(seconds), 4.0)


## Who runs is gone after a while; who lies there stays, until there are too many.
func _send_off(delta: float) -> void:
	var lying: int = 0
	var all: Array[Figure] = _lost.keys()
	all.reverse()
	for one: Figure in all:
		var runs: bool = not one.blow.is_down()
		if runs:
			_lost[one] += delta
			if one.blow.will.wish == FigureWill.Wish.NONE:
				# Knocked out by something blunt, and up again.
				one.blow.will.flee(player().global_position)
		else:
			lying += 1
		if runs and _lost[one] > RUNS_FOR or lying > MOST_LYING:
			_lost.erase(one)
			one.queue_free()


## In a row if they wait; otherwise from the edge of the ring, never close to the player.
func _step_in() -> void:
	var way: StringName = chosen()
	var which: int = _slot % PEOPLE[way].size()
	var one := (_people[way][which] as Spare).take() as Figure
	var count: int = ROUNDS[way][round_now][0]
	if state == State.WAITS:
		one.position = RING + Vector3((_slot - (count - 1) * 0.5) * (2.6 if count < 5 else 2.0), 0, -1.0 - 0.8 * (_slot % 2))
	else:
		var here: Vector3 = to_local(player().global_position)
		var gates: Array[Vector3] = []
		gates.assign(GATES.map(func(at: Vector3) -> Vector3: return RING + at))
		gates.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(here) > b.distance_to(here))
		one.position = gates[_slot % 3]
	one.rotation.y = PI
	_loose.add_child(one)
	_temper(one, way == &"hard", PEOPLE[way][which][1])
	_standing.append(one)
	_slot += 1
	if state == State.FIGHTS:
		one.blow.will.fight(player())


func _temper(one: Figure, hard: bool, weapon: StringName) -> void:
	var will: FigureWill = one.wake()
	will.courage = 0.0
	will.weapon = weapon
	will.had_enough = 0.0
	will.steady = hard
	will.rests = 0.8 if hard else 0.6
	one.blow.full = HARD if hard else WEAK
	one.blow.life = one.blow.full
