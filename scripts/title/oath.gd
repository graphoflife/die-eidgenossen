class_name Oath
extends Node3D
## Three men in a circle on the Ruetli: the left hands joined in the middle, the
## right ones raised with three fingers, see OathHand. A legend, shown as one:
## no names, no words, no flag. The origin lies on the ground between them, -z
## looks to whoever watches.

## Distance from the middle to where each one stands, and at which angle,
## degrees; 0 = far side, 90 = on the right of whoever watches.
@export var apart: float = 0.60
@export var seats: PackedFloat32Array = [-72.0, 12.0, 82.0]
## Height at which the left hands meet, and the right hands seen from the body.
@export var join_height: float = 1.16
@export var raised := Vector3(0.30, 2.06, -0.24)
## The joined hands lie on each other, not in each other.
@export var hand_thick: float = 0.058
## The raised hands are a little larger than life, to be read from afar.
@export var hand_big: float = 1.22

const FACES: Array[StringName] = [&"man_7", &"old_man_2", &"man_1"]
const HEIGHTS: Array[float] = [1.03, 0.99, 1.0]
const STOUT: Array[float] = [1.08, 1.0, 1.0]
const AGES: Array[float] = [0.22, 0.70, 0.06]
## Madder, ochre and woad on wool; clothes of about 1300.
const COATS: Array[Color] = [Color(0.200, 0.038, 0.032), Color(0.390, 0.235, 0.070), Color(0.050, 0.115, 0.215)]
const CLOAKS: Array[Color] = [Color(0.070, 0.100, 0.085), Color(0.250, 0.085, 0.045), Color(0.300, 0.215, 0.120)]
const HOSES: Array[Color] = [Color(0.120, 0.090, 0.060), Color(0.150, 0.130, 0.105), Color(0.090, 0.085, 0.070)]
const HAIRS: Array[Color] = [Color(0.040, 0.022, 0.015), Color(0.360, 0.345, 0.320), Color(0.085, 0.048, 0.024)]
const EYES: Array[Color] = [Color(0.130, 0.080, 0.035), Color(0.150, 0.210, 0.240), Color(0.120, 0.190, 0.150)]
const BEARDS: Array[float] = [0.55, 0.85, 0.0]
const STYLES: Array[StringName] = [&"jaw", &"short", &"parted"]
## No two do quite the same.
const HIP_ASIDE: Array[float] = [0.02, -0.02, 0.015]
const HAND_ASIDE: Array[Vector3] = [Vector3.ZERO, Vector3(-0.03, 0.05, 0.05), Vector3(0.02, -0.04, 0.0)]
## Whom each one looks at.
const LOOKS_AT: Array[int] = [2, 0, 0]
## Light that only falls on them, see TitleStage.
const LIGHT_LAYER: int = 11

var men: Array[Figure] = []
var _seconds: float = 0.0


func _ready() -> void:
	# After the men have moved: then the palms are turned.
	process_priority = 10
	Ahead.finish(self)
	for man: Figure in men:
		(man.get("_cloak") as Cloak).reset()


## Needs the place where they stand: set position first.
func build_ahead() -> void:
	var stands: Vector3 = Ahead.placed(self).origin
	var shape: TerrainShape = TerrainShape.shared()
	for i: int in FACES.size():
		var man := Figure.new()
		man.look = _look(i)
		man.motion_seed = 31 + i * 17
		var turn: float = deg_to_rad(seats[i])
		var way := Vector3(sin(turn), 0, cos(turn))
		man.position = way * apart
		var spot: Vector3 = Ahead.placed(self) * man.position
		man.position.y = 0.6 * (shape.height_at(spot.x, spot.z) - stands.y)
		man.rotation.y = atan2(way.x, way.z)
		man.exposed = 0.9
		Ahead.adopt(self, man)
		OathHand.put_on(man, hand_big)
		# A summer morning before the sun is cool: they keep their cloaks on.
		for part: StringName in [&"_cloak", &"_cloak_top"]:
			(man.get(part) as Node3D).visible = true
		man.motion.has_cloak = true
		man.motion.act = &"given"
		man.motion.act_time = 1.0
		man.motion.gestures = false
		men.append(man)
		for part: Node in man.find_children("*", "VisualInstance3D", true, false):
			(part as VisualInstance3D).set_layer_mask_value(LIGHT_LAYER, true)


func _process(delta: float) -> void:
	_seconds += delta
	for i: int in men.size():
		_show_palm(men[i])
		_pose(i)


## The hand goes on straight from the arm; only its palm turns to whoever watches.
func _show_palm(man: Figure) -> void:
	var bones: Skeleton3D = man.get("_bones")
	var arm: Basis = (bones.global_transform * bones.get_bone_global_pose(FigureRig.FOREARM_R)).basis.orthonormalized()
	var way: Vector3 = arm.inverse() * -global_basis.z
	bones.set_bone_pose_rotation(FigureRig.HAND_R, Quaternion(Vector3.UP, atan2(way.z, -way.x)))


func _look(i: int) -> FigureLook:
	var look := FigureLook.new()
	look.fine = true
	look.armed = false
	look.feather = false
	look.slashed_sleeves = false
	look.tall_boots = false
	look.trimmed = false
	look.garment = FigureLook.Garment.TUNIC
	look.headwear = FigureLook.Headwear.NONE
	look.face = FACES[i]
	look.height = HEIGHTS[i]
	look.stoutness = STOUT[i]
	look.main_color = COATS[i]
	look.second_color = COATS[i].darkened(0.3)
	look.cloak_color = CLOAKS[i]
	look.lining_color = CLOAKS[i] * 0.25
	look.hose_left = HOSES[i]
	look.hose_right = HOSES[i]
	look.hair = HAIRS[i]
	look.hair_style = STYLES[i]
	look.eyes = EYES[i]
	look.beard = BEARDS[i]
	look.stubble = 0.7
	look.age = AGES[i]
	return look


## Weight on one leg, breath, a slow sway; nobody stands like a post.
func _pose(i: int) -> void:
	var man: Figure = men[i]
	var it: GivenPose = man.motion.given
	var breath: float = sin(_seconds * 1.25 + i * 2.1)
	var sway: float = sin(_seconds * 0.37 + i * 1.7)
	it.plain()
	it.hips = Vector3(0.018 * sway + HIP_ASIDE[i], 0.915, 0.02)
	it.curl = 4.0 + 0.5 * breath
	it.twist = -0.16
	it.closed = 0.12
	it.ankles[0] = Vector3(-0.13, FigureFeet.ANKLE, -0.10)
	it.ankles[1] = Vector3(0.14, FigureFeet.ANKLE, 0.09)
	it.yaws[0] = 0.12
	it.yaws[1] = -0.30
	# The same point for all three, seen by each from his own side.
	var meet: Vector3 = man.to_local(to_global(Vector3(0, join_height + (i - 1) * hand_thick + 0.004 * sin(_seconds * 1.1), 0)))
	it.hands[0] = meet + Vector3(0.0, 0.0, 0.045)
	it.hands[1] = raised + Vector3(0.012 * sway, 0.012 * breath, 0.0) + HAND_ASIDE[i]
	it.elbows[0] = Vector3(-0.7, -0.9, 0.2)
	it.elbows[1] = Vector3(0.95, -0.25, -0.05)
	var other: Vector3 = man.to_local(men[LOOKS_AT[i]].global_position + Vector3.UP * 1.62)
	it.look = clampf(atan2(-other.x, -other.z), -0.8, 0.8)
	man.motion.look_at = Vector2(it.look, 0.03 + 0.03 * sway)
	man.motion.look_weight = 1.0
	man.motion.smile = 0.0
