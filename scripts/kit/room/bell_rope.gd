class_name BellRope
extends Node3D
## The rope of the bell: pull it and the bell in the turret rings over the land.
## Origin: on the floor below it.

const HEMP := Color(0.34, 0.26, 0.15, 0.0)
const HANDS: float = 1.35             ## height of the grip, metres
const STROKE: float = 0.42            ## how far it comes down
const LASTS: float = 1.9              ## seconds until it hangs still

var long: float = 4.4
## Where the bell hangs, seen from the origin.
var bell := Vector3(0, 7, 0)

var _hanging := Node3D.new()
var _since: float = LASTS
var _voice: AudioStreamPlayer3D
var _spot := Interactable.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0.55, 0), Vector3(0, long + STROKE, 0), 0.013, 0.013, 6, HEMP)
	sketch.stick(Vector3(0, HANDS - 0.28, 0), Vector3(0, HANDS + 0.28, 0), 0.024, 0.024, 8, Color(0.34, 0.075, 0.045, 0.35), true)
	sketch.stick(Vector3(0, 0.44, 0), Vector3(0, 0.56, 0), 0.034, 0.022, 7, HEMP, true)
	BuildingParts.add_mesh(_hanging, sketch)
	add_child(_hanging)
	_voice = Sounds.player_3d(self, &"chapel_bell_1", -6.0, 24.0, Sounds.FAR)
	_voice.max_polyphony = 4
	_voice.position = bell
	_spot.text = "Ring the bell"
	_spot.radius = 1.1
	_spot.position = Vector3(0, 1.0, 0)
	_spot.used.connect(ring)
	add_child(_spot)


func ring() -> void:
	_since = 0.0
	_voice.stream = Sounds.pick(&"chapel_bell")
	_voice.play()


func _process(delta: float) -> void:
	if _since >= LASTS:
		return
	_since += delta
	var share: float = minf(_since / LASTS, 1.0)
	_hanging.position.y = -STROKE * absf(sin(share * PI * 2.5)) * (1.0 - share)
	_hanging.rotation.z = 0.02 * sin(_since * 7.0) * (1.0 - share)
