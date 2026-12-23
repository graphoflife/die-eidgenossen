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


## Both feet side by side again.
func plain() -> void:
	turn = Quaternion.IDENTITY
	curl = 0.0
	head = 0.0
	twist = 0.0
	look = 0.0
	closed = 0.35
	for i: int in 2:
		tilts[i] = 0.0
		yaws[i] = 0.0
		toes[i] = 0.0
