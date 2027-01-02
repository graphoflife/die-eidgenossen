class_name GivenPose
extends RefCounted
## A pose somebody else thought up: skis, saddle, tiller or diving. All places
## are metres in the figure's own space (it looks along -z). Set
## FigureMotion.act to &"given" and fill FigureMotion.given every frame.

var hips := Vector3(0.0, 0.9, 0.0)
## Turn of the pelvis; everything above follows it.
var turn := Quaternion.IDENTITY
## Bend of the back and of the head, degrees forward.
var curl: float = 0.0
var head: float = 0.0
## Shoulders against hips, radians, positive = to the left; and the head.
var twist: float = 0.0
var look: float = 0.0
## Left and right: ankle, toes up (radians), toes turned inwards to the left (radians), bend of the toes.
var ankles: Array[Vector3] = [Vector3(-0.1, 0.09, 0), Vector3(0.1, 0.09, 0)]
var tilts: Array[float] = [0.0, 0.0]
var yaws: Array[float] = [0.0, 0.0]
var toes: Array[float] = [0.0, 0.0]
## Where the free hands are, where the elbows point, how far the fist is
## closed. Hands that hold something use FigureMotion.grips instead.
var hands: Array[Vector3] = [Vector3(-0.3, 0.95, -0.2), Vector3(0.3, 0.95, -0.2)]
var elbows: Array[Vector3] = [Vector3(-0.8, -0.6, 0.5), Vector3(0.8, -0.6, 0.5)]
var closed: float = 0.35
## Hands that lie on something: where the fingers point and where the palm looks. ZERO = hands hang as they like.
var fingers := Vector3.ZERO
var palm := Vector3.DOWN
## Sits astride on a saddle, 0-1: a skirt lies over its bow instead of over the knees.
var saddle: float = 0.0

## The pose of the physics step before, see keep().
var _before: GivenPose
var _shown: GivenPose
var _kept_at: int = -10


## For whoever sets the pose in the beat of the physics: call this before the new values. now() then runs
## smoothly from step to step, just as Smooth draws the figure itself.
func keep() -> void:
	if _before == null:
		_before = GivenPose.new()
		_shown = GivenPose.new()
	_before._mix(self, self, 0.0)
	_kept_at = Engine.get_physics_frames()


## The pose for this picture.
func now() -> GivenPose:
	if Engine.get_physics_frames() - _kept_at > 1:
		return self
	_shown._mix(_before, self, Engine.get_physics_interpolation_fraction())
	return _shown


func _mix(a: GivenPose, b: GivenPose, share: float) -> void:
	hips = a.hips.lerp(b.hips, share)
	turn = a.turn.slerp(b.turn, share)
	for id: StringName in [&"curl", &"head", &"twist", &"look", &"closed", &"saddle"]:
		set(id, lerpf(a.get(id), b.get(id), share))
	for i: int in 2:
		ankles[i] = a.ankles[i].lerp(b.ankles[i], share)
		hands[i] = a.hands[i].lerp(b.hands[i], share)
		elbows[i] = a.elbows[i].lerp(b.elbows[i], share)
		tilts[i] = lerpf(a.tilts[i], b.tilts[i], share)
		yaws[i] = lerp_angle(a.yaws[i], b.yaws[i], share)
		toes[i] = lerpf(a.toes[i], b.toes[i], share)


## Both feet side by side again.
func plain() -> void:
	turn = Quaternion.IDENTITY
	curl = 0.0
	head = 0.0
	twist = 0.0
	look = 0.0
	closed = 0.35
	fingers = Vector3.ZERO
	saddle = 0.0
	for i: int in 2:
		tilts[i] = 0.0
		yaws[i] = 0.0
		toes[i] = 0.0
