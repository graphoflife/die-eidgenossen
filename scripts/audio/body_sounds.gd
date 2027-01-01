class_name BodySounds
extends Node
## What one hears of the player's own body besides the steps: the push of a jump, the
## roll, sliding, hands on an edge. Swimming: see SwimSounds. Each falls on its moment of the
## movement. All real recordings, see tools/cut_moves.py.

## For tests.
signal played(what: String)

@export_group("Loudness, dB")
@export var jump_db: float = -11.0
@export var tumble_db: float = -8.0
@export var hand_db: float = -10.0
@export var haul_db: float = -13.0
@export var stroke_db: float = -11.0
@export var rustle_db: float = -11.0
## At full speed.
@export var slide_db: float = -7.0
@export_group("Slide")
## Slower than this it is silent, and from here on fully loud, m/s.
@export var slide_speeds := Vector2(0.4, 9.0)
## The loop follows the body so quickly, per second.
@export var slide_follows: float = 14.0
@export var slide_pitch := Vector2(0.88, 1.10)
@export_group("Moments, share of the move")
## Shoulder and hip touch the ground.
@export var roll_beats: Array[float] = [0.26, 0.58]
@export var vault_hand: float = 0.20
## Beats of the slow stroke: the arms pull, the legs kick.
@export var stroke_beats: Array[float] = [0.24, 0.60]

const LOOPS: Dictionary[String, String] = {"gravel": "rough", "stone": "rough", "cobbles": "rough", "wood": "smooth", "bridge": "smooth", "lab": "smooth"}
const SILENT: float = 0.002
## Upward speed that only a jump has, m/s.
const JUMPS_FROM: float = 2.5

var _voices := MoveVoices.new()
var _slide: AudioStreamPlayer
var _slides_on: String = ""
var _slide_loud: float = 0.0
var _kind: Moves.Kind = Moves.Kind.NONE
var _time: float = 0.0
var _stood: bool = true
var _air_jumps: int = 0

@onready var _player: Player = get_parent()
@onready var _steps: Footsteps = _player.get_node("Footsteps")


func _ready() -> void:
	add_child(_voices)
	_slide = AudioStreamPlayer.new()
	_slide.bus = Sounds.STEPS
	add_child(_slide)
	MoveVoices.prepare(["jump", "tumble", "tumble_hard", "hand", "haul", "rustle"])


func _physics_process(delta: float) -> void:
	if _player.moves == null:
		return
	if not _player.moves.edge.is_connected(_on_edge):
		_player.moves.edge.connect(_on_edge)
	var moves: Moves = _player.moves
	var on_foot: bool = _player.other_way == null and _player.is_physics_processing()
	var kind: Moves.Kind = moves.kind if on_foot else Moves.Kind.NONE
	if kind != _kind:
		_kind = kind
		_time = -0.001
		if kind in [Moves.Kind.ROLL, Moves.Kind.SLIDE, Moves.Kind.SPIN]:
			_say("rustle", rustle_db)
	_beats(kind, moves.time)
	_time = moves.time
	_slip(delta, kind == Moves.Kind.SLIDE)
	_jump(on_foot and kind == Moves.Kind.NONE)


func _beats(kind: Moves.Kind, time: float) -> void:
	match kind:
		Moves.Kind.ROLL:
			for i: int in roll_beats.size():
				if _passes(roll_beats[i], time):
					_say("tumble_hard" if LOOPS.has(_steps.surface()) and _steps.surface() != "gravel" else "tumble", tumble_db - 2.0 * i + _steps.ground_db.get(_steps.surface(), 0.0))
		Moves.Kind.VAULT:
			if _passes(vault_hand, time):
				_say("hand", hand_db)
				_say("rustle", rustle_db)
		Moves.Kind.SWIM:
			var beat: float = fposmod(time / FigureActs.STROKE_SECONDS, 1.0)
			var before: float = fposmod(_time / FigureActs.STROKE_SECONDS, 1.0)
			for i: int in stroke_beats.size():
				if before < stroke_beats[i] and beat >= stroke_beats[i] and _level_speed() > 0.25:
					_say("stroke", stroke_db - 2.0 - 3.0 * i, 0.92)


func _passes(beat: float, time: float) -> bool:
	return _time < beat and time >= beat


## Hands, pull, and the first foot on top, see Moves.edge.
func _on_edge(what: StringName, _at: Vector3) -> void:
	match what:
		&"caught":
			_say("hand", hand_db)
			_say("rustle", rustle_db - 3.0)
		&"pulls":
			_say("haul", haul_db)
		&"foot":
			_steps.put_down()


func _slip(delta: float, on: bool) -> void:
	var speed: float = _player.velocity.length() if on and _player.is_on_floor() else 0.0
	var fast: float = clampf(inverse_lerp(slide_speeds.x, slide_speeds.y, speed), 0.0, 1.0)
	_slide_loud = lerpf(_slide_loud, sqrt(fast), 1.0 - exp(-slide_follows * delta))
	if on:
		var kind: String = LOOPS.get(_steps.surface(), "soft")
		if kind != _slides_on or not _slide.playing:
			_slides_on = kind
			_slide.stream = Sounds.load_sound("%sslide_%s_1" % [MoveVoices.FOLDER, kind], true)
			_slide.volume_linear = 0.0
			_slide.play(randf() * 2.0)
			played.emit("slide_" + kind)
	if not _slide.playing:
		return
	if not on and _slide_loud < SILENT:
		_slide.stop()
		return
	_slide.volume_linear = _slide_loud * db_to_linear(slide_db)
	_slide.pitch_scale = lerpf(slide_pitch.x, slide_pitch.y, fast)


func _jump(may: bool) -> void:
	var stands: bool = _player.is_on_floor()
	if may and _stood and not stands and _player.velocity.y > JUMPS_FROM:
		_say("jump", jump_db + _steps.ground_db.get(_steps.surface(), 0.0))
		_steps.push_off()
	_stood = stands
	# In the air and off a wall there is nothing but cloth and a wall.
	var jumps: int = _player.acrobat.jumps + _player.acrobat.wall_jumps if _player.acrobat != null else 0
	if jumps > _air_jumps:
		_say("jump", jump_db)
	_air_jumps = jumps


func _level_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _say(id: String, loud: float, pitch: float = 1.0) -> void:
	_voices.say(id, loud, pitch)
	played.emit(id)
