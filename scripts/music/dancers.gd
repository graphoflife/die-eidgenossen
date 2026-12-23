class_name Dancers
extends Node3D
## Four people of the alp. They hear music and turn to it; when it is lively
## they take hands and dance in a ring; when it was good one throws a coin.

signal coin_thrown

enum State {REST, HEAR, GATHER, DANCE, THANK}

const LOOKS: Array[Dictionary] = [
	{woman = true, face = &"woman_1", hair_style = &"tied", garment = FigureLook.Garment.KIRTLE, headwear = FigureLook.Headwear.KERCHIEF, main_color = Color(0.22, 0.05, 0.035), second_color = Color(0.55, 0.47, 0.34), height = 0.93, hair = Color(0.20, 0.10, 0.04), beard = 0.0},
	{face = &"man_2", hair_style = &"short", garment = FigureLook.Garment.TUNIC, headwear = FigureLook.Headwear.CAP, main_color = Color(0.10, 0.14, 0.06), height = 0.98, beard = 0.7, hair = Color(0.16, 0.09, 0.04)},
	{woman = true, face = &"woman_4", hair_style = &"long", garment = FigureLook.Garment.KIRTLE, headwear = FigureLook.Headwear.NONE, main_color = Color(0.06, 0.11, 0.16), second_color = Color(0.60, 0.52, 0.38), height = 0.91, hair = Color(0.36, 0.22, 0.08), hair_length = 0.3, beard = 0.0, age = 0.0},
	{face = &"man_4", hair_style = &"page", garment = FigureLook.Garment.TUNIC, headwear = FigureLook.Headwear.STRAW_HAT, main_color = Color(0.32, 0.20, 0.07), height = 1.0, beard = 0.0, hair = Color(0.30, 0.20, 0.09)}]
const RADIUS: float = 1.05
const PACE: float = 1.15
const WALK: float = 1.3

## How lively the music has to be to begin, and below which they stop.
@export var dance_from: float = 0.62
@export var dance_until: float = 0.16
@export var hears_until: float = 0.35
## Seconds of dance or listening that are worth a coin.
@export var worth_a_coin: float = 9.0

var state: State = State.REST
var coins: int = 0
var people: Array[Figure] = []

var _homes: Array[Vector3] = []
var _turned: float = 0.0
var _time: float = 0.0
var _enjoyed: float = 0.0
var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	for i: int in LOOKS.size():
		var person := Figure.new()
		var look := FigureLook.new()
		for key: StringName in LOOKS[i]:
			look.set(key, LOOKS[i][key])
		look.armed = false
		look.feather = false
		look.has_cloak = false
		look.slashed_sleeves = false
		look.tall_boots = false
		person.look = look
		person.motion_seed = 40 + i
		add_child(person)
		var angle: float = TAU * i / LOOKS.size() + 0.5
		_homes.append(_ground(global_position + Vector3(sin(angle), 0, cos(angle)) * (1.9 + 0.5 * (i % 2))))
		person.global_position = _homes[i]
		person.rotation.y = angle + 0.4
		person.settle()
		people.append(person)


func _ground(at: Vector3) -> Vector3:
	return _shape.on_ground(Vector2(at.x, at.z))


func _process(delta: float) -> void:
	_time += delta
	var effect := get_tree().get_first_node_in_group(MusicEffect.GROUP) as MusicEffect
	if effect == null:
		return
	var hears: bool = effect.heard_at(global_position) > hears_until
	_enjoyed = _enjoyed + delta if hears and state != State.THANK else _enjoyed
	match state:
		State.REST:
			if hears and effect.going_on > 1.5:
				_go(State.HEAR)
		State.HEAR:
			_look_at_player(effect)
			if effect.lively > dance_from and hears:
				_go(State.GATHER)
			elif effect.silence > 3.0:
				_go(State.THANK if _enjoyed > worth_a_coin else State.REST)
		State.GATHER:
			if _all_walk_to(_ring_place, delta) or _time > 6.0:
				_go(State.DANCE)
		State.DANCE:
			if effect.lively < dance_until or effect.silence > 1.6:
				_go(State.THANK if _enjoyed > worth_a_coin else State.HEAR)
			_dance(delta, effect)
		State.THANK:
			_look_at_player(effect)
			if _time > 0.8 and _time - delta <= 0.8:
				_throw_coin()
			if _time > 3.0:
				_go(State.REST)
	if state != State.GATHER and state != State.DANCE:
		_all_walk_to(func(i: int) -> Vector3: return _homes[i], delta)


func _go(next: State) -> void:
	state = next
	_time = 0.0
	for person: Figure in people:
		person.motion.smile = 0.7 if next == State.DANCE or next == State.THANK else 0.15
		if next != State.DANCE:
			person.motion.grip_weight = Vector2.ZERO
		if next == State.REST:
			person.motion.look_weight = 0.0
	if next == State.REST:
		_enjoyed = 0.0


func _look_at_player(effect: MusicEffect) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var there: Vector3 = effect.player_place() if effect.player_place() != Vector3.INF else player.global_position
	for person: Figure in people:
		var way: Vector3 = there - person.global_position
		if way.length_squared() < 0.01:
			continue
		if person.motion.velocity.length() < 0.1:
			var turn: float = angle_difference(person.global_rotation.y, atan2(-way.x, -way.z))
			person.motion.look_at = Vector2(clampf(turn, -0.9, 0.9), 0.0)
			person.motion.look_weight = 1.0
			if absf(turn) > 0.6:
				person.global_rotation.y += clampf(turn, -1.6, 1.6) * get_process_delta_time()


func _ring_place(i: int) -> Vector3:
	var angle: float = _turned + TAU * i / people.size()
	return _ground(global_position + Vector3(sin(angle), 0, cos(angle)) * RADIUS)


## Everybody walks to their place. True when all are there.
func _all_walk_to(place: Callable, delta: float) -> bool:
	var there: bool = true
	for i: int in people.size():
		var person: Figure = people[i]
		var way: Vector3 = (place.call(i) as Vector3) - person.global_position
		way.y = 0.0
		if way.length() < 0.12:
			person.motion.velocity = person.motion.velocity.move_toward(Vector3.ZERO, delta * 6.0)
			continue
		there = false
		var speed: float = minf(WALK, way.length() * 2.5)
		person.motion.velocity = person.motion.velocity.move_toward(way.normalized() * speed, delta * 4.0)
		person.global_position = _ground(person.global_position + person.motion.velocity * delta)
		person.global_rotation.y = lerp_angle(person.global_rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-6.0 * delta))
	return there


## The ring turns to the left with every phrase, hands joined, faces half inwards.
func _dance(delta: float, effect: MusicEffect) -> void:
	var onset: float = smoothstep(0.0, 0.8, _time)
	var pace: float = PACE * lerpf(0.75, 1.25, clampf(effect.lively, 0.0, 1.0)) * onset
	_turned += pace / RADIUS * delta
	var hop: float = absf(sin(_time * TAU * 1.05))
	for i: int in people.size():
		var person: Figure = people[i]
		var place: Vector3 = _ring_place(i)
		var out: Vector3 = ((place - global_position) * Vector3(1, 0, 1)).normalized()
		var along: Vector3 = Vector3.UP.cross(out)
		person.global_position = person.global_position.lerp(place, 1.0 - exp(-14.0 * delta))
		person.motion.velocity = along * pace
		var facing: Vector3 = (along * 0.75 - out * 0.65).normalized()
		person.global_rotation.y = lerp_angle(person.global_rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-8.0 * delta))
		person.motion.crouch = 0.16 * hop
		person.motion.look_at = Vector2(0.35, 0.0)
		person.motion.look_weight = 1.0
	for i: int in people.size():
		_join_hands(people[i], people[(i + 1) % people.size()], people[posmod(i - 1, people.size())], onset, hop)


## Both see the same handle in the middle between them.
func _join_hands(person: Figure, next: Figure, last: Figure, share: float, hop: float) -> void:
	var inside: Transform3D = person.global_transform.affine_inverse()
	var grips: Array[Transform3D] = []
	for other: Figure in [last, next]:
		var middle: Vector3 = (person.global_position + other.global_position) * 0.5 + Vector3.UP * (0.98 + 0.05 * hop)
		# A little outside of the straight line between the bodies.
		middle += ((middle - global_position) * Vector3(1, 0, 1)).normalized() * 0.10
		grips.append(inside * Transform3D(Basis.IDENTITY, middle))
	# Whoever stands to the left gets the left hand.
	if grips[0].origin.x > grips[1].origin.x:
		grips.reverse()
	person.motion.grips = grips
	person.motion.grip_weight = Vector2.ONE * share


func _throw_coin() -> void:
	coins += 1
	coin_thrown.emit()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var giver: Figure = people[randi() % people.size()]
	var from: Vector3 = giver.global_position + Vector3.UP * 1.1
	var to: Vector3 = _ground(player.global_position + (from - player.global_position).normalized() * 0.8)
	var coin := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.012
	disc.bottom_radius = 0.012
	disc.height = 0.002
	coin.mesh = disc
	coin.material_override = Tools.metal(Color(0.72, 0.68, 0.58), 0.3)
	add_child(coin)
	var fly: Tween = create_tween()
	fly.tween_method(func(t: float) -> void:
		coin.global_position = from.lerp(to, t) + Vector3.UP * (1.1 * sin(t * PI) + 0.01)
		coin.rotation.x = t * 40.0, 0.0, 1.0, 0.75)
	fly.tween_callback(func() -> void:
		coin.rotation.x = 0.1
		SkillSounds.play(self, &"coin", to, -8.0))
	Lines.say("music_coin", 3.0)
