class_name Murmeli
extends Car
## The "Murmeli", a small electric car of about 2020: quiet, strong from the first
## moment, and its tyres hold. Where the old car slides, this one leaps: the slide
## button is a short surge ahead, and in a bend it brakes itself round.

@export_group("Surge")
@export var surge_gives: float = 11.0
@export var surge_seconds: float = 0.7
## Seconds until the next one.
@export var surge_rests: float = 2.6

## 1 = ready for a surge.
var charge: float = 1.0

var _surging: float = 0.0
var _held: bool = false


func _init() -> void:
	super()
	usual = 25.0
	fastest = 42.0
	pull = 25.0
	brakes = 36.0
	rolls_out = 6.0
	tightest = 4.0
	turns = 2.15
	turns_fast = 1.2
	steer_response = 9.0
	grip = 17.0
	slide_grip = 6.0
	slide_turns = 1.45
	slide_usual = 20.0
	slide_most = 0.35
	push_after = INF
	stiff = 130.0
	damp = 13.0
	seat = Vector3(-0.36, 0.585, 0.16)
	feet = Vector3(-0.36, 0.36, -0.66)
	sound_start = &"murmeli_start"
	ways_out = [Vector3(-1.45, 0, -0.1), Vector3(1.45, 0, -0.1), Vector3(-1.45, 0, 1.1), Vector3(1.45, 0, 1.1), Vector3(0, 0, 2.6)]


func _make_body() -> CarBody:
	return MurmeliBody.new()


func _make_sound() -> Node3D:
	return MurmeliSound.new(self)


func _process(delta: float) -> void:
	super(delta)
	(body as MurmeliBody).shine(driver != null, brake if speed > 0.5 else 0.0, delta)


func _slide(delta: float) -> void:
	charge = minf(charge + delta / surge_rests, 1.0)
	var pressed: bool = slide and not _held
	_held = slide
	if absf(_steer) > 0.25 or sliding > 0.0:
		super(delta)
		return
	if pressed and charge >= 1.0 and speed > -0.5:
		charge = 0.0
		_surging = surge_seconds
		_going.x += 1.0
		SkillSounds.play(self, &"murmeli_surge", global_position, 0.0)
		Rumble.hit(0.35)
		happened.emit(&"pushed")
	if _surging > 0.0:
		_surging -= delta
		speed = minf(speed + surge_gives / surge_seconds * delta, fastest * 1.15)
