class_name Talker
extends Node
## Makes a figure somebody one can talk to. Hang it below the figure with
## Talker.give(). Whoever moves the figure asks is_busy(), lets the body turn
## towards `partner`, and calls pose() right before the figure is animated:
## head, mouth, hands and face then belong to the talk and go back softly.
## Figures that animate themselves need nothing more.

## All of `errand` has been said. Which answer was given, -1 = none was asked for.
signal errand_done(answer: int)

const GROUP: StringName = &"talkers"
## How fast somebody turns to a talk and back to their own things, per second.
const ATTENTION: float = 3.2
## Height of the eyes, as a share of the figure's own height.
const EYES: float = 1.56
## So long people run from a death, seconds.
const FLEES_FOR: float = 9.0

## What they do for a living, as in the conditions of the lines: &"carrier" ...
var trade: StringName = &""
var age: StringName = &"grown"
var woman: bool = false
## How high the voice is, 1 = as recorded.
var pitch: float = 1.0

## Who is being talked to, null = nobody.
var partner: Node3D
## 0-1: the mouth moves.
var voice: float = 0.0
## 0-1: how much the head and the hands belong to the talk.
var held: float = 0.0
## Ids of the lines this one has said, and when the last talk ended, see Deeds.now.
var said: Array[String] = []
var left_at: float = -INF
## What happened to them or before their eyes: name and time, see Deeds.
var lived: Dictionary[StringName, float] = {}

## Lines they have to say before anything else, for quests. The last one may have
## answers. Stays until somebody has heard all of it.
var errand: Array[Dictionary] = []

var figure: Figure


static func give(to: Figure, called: StringName) -> Talker:
	var one := Talker.new()
	one.name = "Talker"
	one.figure = to
	one.trade = called
	var look: FigureLook = to.look
	one.woman = look.woman
	one.age = &"child" if look.childlike > 0.5 else (&"old" if look.age > 0.6 else &"grown")
	var own: float = (absi(hash(to.motion_seed)) % 100) / 100.0
	one.pitch = lerpf(0.90, 1.12, own)
	if one.age == &"child":
		one.pitch = lerpf(1.28, 1.45, own)
	elif one.age == &"old":
		one.pitch *= 0.93
	to.add_child(one)
	return one


func _ready() -> void:
	add_to_group(GROUP)
	# Before the figure moves.
	process_priority = -3
	set_process(figure.animate_itself)
	figure.struck.connect(_on_struck)


func _process(delta: float) -> void:
	pose(delta)


## All of the errand was heard; answer as in errand_done.
func finish_errand(answer: int) -> void:
	errand_done.emit(answer)


func is_busy() -> bool:
	return partner != null and is_instance_valid(partner)


func can_talk() -> bool:
	return figure.is_visible_in_tree() and not is_down()


## Knocked out or dead.
func is_down() -> bool:
	return figure.blow != null and figure.blow.is_down()


func is_dead() -> bool:
	return figure.blow != null and figure.blow.state == FigureBlow.State.DEAD


## Just now somebody died before their eyes: whoever can, runs.
func flees() -> bool:
	return since(&"death") < FLEES_FOR and not is_busy()


## Only what the player does counts against the player.
func _on_struck(hit: Hit) -> void:
	if not hit.by is Player:
		return
	if figure.blow != null and figure.blow.state == FigureBlow.State.DEAD:
		if not lived.has(&"died"):
			note(&"died")
			Deeds.death(figure)
		return
	Deeds.hit(figure)


## Their mouth, for the voice and for the offer above their head.
func mouth() -> Vector3:
	return figure.global_position + Vector3.UP * EYES * figure.look.height * (0.72 if figure.motion.act == &"rest" or figure.motion.sitting else 1.0)


## How far the body has to turn to look at the partner, as rotation.y.
func turn_to_partner(from: Vector3) -> float:
	var to: Vector3 = partner.global_position - from
	return atan2(-to.x, -to.z)


func begin(with: Node3D) -> void:
	partner = with


func end() -> void:
	partner = null
	voice = 0.0
	left_at = Deeds.now
	feel(&"calm")


## The face. Older figures without feelings only smile.
func feel(what: StringName, strength: float = 1.0, seconds: float = 0.0) -> void:
	if figure.has_method(&"feel"):
		figure.call(&"feel", what if what != &"" else &"calm", strength, seconds)


## Something happened to them or before their eyes.
func note(what: StringName) -> void:
	lived[what] = Deeds.now


func since(what: StringName) -> float:
	return Deeds.now - lived.get(what, -INF)


func pose(delta: float) -> void:
	held = move_toward(held, 1.0 if is_busy() else 0.0, delta * ATTENTION)
	if held <= 0.0:
		return
	var motion: FigureMotion = figure.motion
	var share: float = smoothstep(0.0, 1.0, held)
	if is_busy():
		var there: Vector3 = figure.to_local(partner.global_position + Vector3.UP * EYES) - figure.to_local(mouth())
		var wanted := Vector2(clampf(atan2(-there.x, -there.z), -1.2, 1.2), clampf(atan2(there.y, Vector2(there.x, there.z).length()), -0.5, 0.6))
		motion.look_at = motion.look_at.lerp(wanted, share)
		motion.look_weight = maxf(motion.look_weight, share)
	motion.talking = maxf(motion.talking * (1.0 - share), voice * share)
