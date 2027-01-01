class_name Animal
extends RefCounted
## One living animal: where it is and what it is about to do. It decides
## nothing itself; its LifeKind moves it.

## The MultiMesh it is drawn with now, its place there, and how it was drawn last.
var crowd: LifeCrowd
var slot: int = -1
var drawn := Transform3D.IDENTITY
## Which of the looks of its kind it has.
var skin: int = 0
var size: float = 1.0
var at := Vector3.ZERO
var velocity := Vector3.ZERO
## Where it was one step ago, for those who look at whole corners.
var before := Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0
## Whatever its kind means by it.
var state: int = 0
## Seconds until the next decision.
var left: float = 0.0
var from := Vector3.ZERO
var goal := Vector3.ZERO
var home := Vector3.ZERO
var path: FlightPath
## 0-1, random and fixed for life.
var luck: float = randf()
var clock: float = randf() * 20.0
# --- What the shader poses the body with, see animal.gdshader ---
## Size of the wing beat.
var limb: float = 0.0
## Part of the stride, 0-1.
var phase: float = randf()
## 0 = stands, 1 = walks, 2 = runs, -1 = right front paw lifted.
var going: float = 0.0
## Head pushed forwards, metres; breast up, radians; body lowered, metres.
var thrust: float = 0.0
var lean: float = 0.0
var sink: float = 0.0
var fold: float = 1.0
var nod: float = 0.0
var turn: float = 0.0
var look: float = 0.0
## Grows from 0 to 1 when it appears far away.
var shown: float = 1.0
## Seconds until it takes fright, negative = calm.
var fright: float = -1.0
## 0-1: what it has borne of blows. Then it vanishes: seconds since its death, negative = alive.
var hurt: float = 0.0
var vanishing: float = -1.0
## Wants to leave: weather or time of day no longer suit it.
var leaving: bool = false
var gone: bool = false
## Time since its last step; distant animals move less often.
var late: float = 0.0
var steps: int = 0
var group: LifeGroup
## Where it last asked for the ground, and the ground's slope there.
var stood := Vector3.INF
var slope := Vector3.UP


## Turns the body towards a direction on the ground.
func face(direction: Vector3, speed: float, delta: float) -> void:
	if absf(direction.x) + absf(direction.z) > 0.0001:
		yaw = rotate_toward(yaw, atan2(-direction.x, -direction.z), speed * delta)


## Moves the legs on by a distance; `length` of a full stride at size 1.
func stride(metres: float, length: float) -> void:
	phase = fposmod(phase + metres / maxf(length * size, 0.001), 1.0)


func is_dead() -> bool:
	return vanishing >= 0.0


func pose() -> Color:
	return Color(phase if going > 0.001 else limb, fold, nod, turn)


func second_pose() -> Color:
	return Color(going, thrust, lean, sink)


func ahead() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func ease_to(value: float, wish: float, speed: float, delta: float) -> float:
	return lerpf(value, wish, 1.0 - exp(-speed * delta))
