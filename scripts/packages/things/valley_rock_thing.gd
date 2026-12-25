class_name ValleyRockThing
extends QuestThing
## "valley_rock": the blocks that close the road of the valley, see ValleyRock. They
## come down in layers, and the dust settles on everybody who stands close.
##   at            the point before them
##   on            a fact: from then on they can be broken
##   sets          a fact for each layer that is down
##   sets_struck   facts of the first blow
##   shut          a fact: they lie there again, and stay

## Who stands closer than this gets the dust, metres, and coughs so often, seconds.
const DUSTY: float = 11.0
const COUGHS := Vector2(5.0, 15.0)
const DIRT_EACH: float = 0.30
const DUST := Color(0.50, 0.47, 0.42)

var rock: ValleyRock
## Figures in the dust, and seconds until each coughs.
var _coughs: Dictionary[Figure, float] = {}
var _dirt: Dictionary[Figure, float] = {}


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["on", "sets", "sets_struck", "shut"] as Array[String]))
	check_points(what, ["at"], quest, c)
	for field: String in ["on", "shut"]:
		c.one_of(what, field, QuestFile.facts(quest), field == "on")
	QuestFile.check_sets(what, c)
	QuestFile.check_sets(what, c, "sets_struck")
	if c.list(what, "sets", 1, 20).size() != 3:
		c.say("\"sets\" needs three facts, one for each layer")


func _ready() -> void:
	rock = ValleyRock.here(get_tree())
	if rock == null:
		push_warning("a quest wants the rock of the valley, but there is none here")
		set_process(false)
		return
	run.learned.connect(_on_learned)
	_put_up()


func _put_up() -> void:
	var shut: bool = run.facts.has(thing.get("shut", ""))
	var down: int = 0 if shut else (thing.sets as Array).filter(func(fact: String) -> bool: return run.facts.has(fact)).size()
	var wall: RockWall = rock.put_up(down)
	wall.blow_fell.connect(func(_share: float) -> void: run.learn(thing.get("sets_struck", [])))
	wall.stage_broken.connect(_on_layer)
	rock.allow(run.facts.has(thing.on) and not shut)


func _on_learned(fact: String) -> void:
	if fact == thing.on:
		rock.allow(true)
	elif fact == thing.get("shut", ""):
		_put_up()


func _on_layer(number: int) -> void:
	var at: Vector3 = rock.wall.front() + Vector3.UP * 1.5
	WoodChips.burst(self, at, Vector3(1, 0.4, 0), WoodChips.Shape.DUST, DUST, 26, 5.0, 3.0, 80.0, 3.0)
	for node: Node in get_tree().get_nodes_in_group(Hit.GROUP):
		var one := node as Figure
		if one == null or not one.is_visible_in_tree() or _place(one).distance_to(at) > DUSTY:
			continue
		_dirt[one] = minf(_dirt.get(one, 0.0) + DIRT_EACH, 0.9)
		one.soil(_dirt[one])
		_coughs[one] = randf_range(0.6, 3.5)
	run.learn([thing.sets[number - 1]])


static func _place(one: Figure) -> Vector3:
	return one.blow.held().origin if one.blow != null else one.global_position


func _process(delta: float) -> void:
	for one: Variant in _coughs.keys():
		if not is_instance_valid(one):
			_coughs.erase(one)
			continue
		var figure: Figure = one
		_coughs[figure] -= delta
		if _coughs[figure] <= 0.0:
			_coughs[figure] = randf_range(COUGHS.x, COUGHS.y)
			if figure.is_visible_in_tree() and (figure.blow == null or not figure.blow.is_down()):
				cough(figure, _place(figure))


static func cough(one: Figure, at: Vector3) -> void:
	SkillSounds.play(one, &"cough", at + Vector3.UP * 1.6, -2.0, 1.2 if one.look.woman else 0.95)
	one.feel(&"pain", 0.45, 0.8)
