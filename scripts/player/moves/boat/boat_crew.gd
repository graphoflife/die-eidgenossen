class_name BoatCrew
extends Node3D
## Four oarsmen on two benches, each with one long oar. They sit with their
## back to the bow, pull together, and watch the helmsman.

const BENCHES: Array[float] = [-2.88, 0.66]
const SEAT: float = BoatShape.THWART * 1.15
const SIT: float = 0.44
const FLOOR: float = SEAT - SIT
const ASIDE: float = 0.60
const PIN := Vector3(1.50, 1.04, 0.47)
const INSIDE: float = 1.02
const OUTSIDE: float = 3.3
const DIP: float = 0.335
const SWING: float = 0.37

var boat: Nauen

var _figures: Array[Figure] = []
var _oars: Array[Node3D] = []
var _beat: float = 0.0
var _effort: float = 0.0
var _way: float = 1.0


func _ready() -> void:
	for b: int in 2:
		for side: float in [-1.0, 1.0]:
			_add_oar(BENCHES[b], side)
			var man := Figure.new()
			man.look = _look(_figures.size())
			man.motion_seed = 40 + _figures.size()
			# It moves its limbs in _process() and is only carried along.
			Smooth.off(man)
			add_child(man)
			man.position = Vector3(side * ASIDE, FLOOR, BENCHES[b])
			man.rotation.y = PI
			man.sit(SIT)
			man.motion.gestures = false
			_figures.append(man)


func _look(i: int) -> FigureLook:
	var it := FigureLook.new()
	it.face = [&"man_6", &"old_man", &"man_1", &"man_2"][i]
	it.hair_style = [&"short", &"jaw", &"page", &"parted"][i]
	it.age = [0.25, 0.60, 0.08, 0.42][i]
	it.beard = [0.2, 0.85, 0.0, 0.5][i]
	it.hair = [Color(0.10, 0.060, 0.03), Color(0.24, 0.22, 0.20), Color(0.30, 0.17, 0.06), Color(0.05, 0.034, 0.024)][i]
	it.main_color = [Color(0.16, 0.065, 0.032), Color(0.075, 0.095, 0.060), Color(0.052, 0.085, 0.135), Color(0.21, 0.155, 0.075)][i]
	it.second_color = Color(0.50, 0.43, 0.32)
	it.hose_left = [Color(0.13, 0.10, 0.07), Color(0.10, 0.10, 0.11), Color(0.20, 0.12, 0.05), Color(0.08, 0.09, 0.07)][i]
	it.hose_right = it.hose_left
	it.headwear = [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.HOOD, FigureLook.Headwear.NONE, FigureLook.Headwear.FELT_HAT][i]
	it.garment = FigureLook.Garment.TUNIC
	it.hat_color = [Color(0.10, 0.07, 0.04), Color(0.16, 0.05, 0.03), Color.BLACK, Color(0.07, 0.08, 0.06)][i]
	it.tall_boots = false
	it.stoutness = [1.0, 1.08, 0.95, 1.03][i]
	return it


func _add_oar(z: float, side: float) -> void:
	var oar := Node3D.new()
	oar.position = Vector3(PIN.x * side, PIN.y, z + PIN.z)
	var wood := MeshSketch.new()
	var pole: Color = BuildingParts.PLANK * 1.12
	pole.a = 0.0
	wood.stick(Vector3(-side * (INSIDE + 0.08), 0, 0), Vector3(side * (OUTSIDE - 0.7), 0, 0), 0.021, 0.034, 8, pole, true)
	for k: int in 12:
		var t: float = k / 11.0
		wood.box(Vector3(side * (OUTSIDE - 0.72 + k * 0.066), 0, 0), Vector3(0.068, lerpf(0.060, 0.19, smoothstep(0.0, 0.6, t)), lerpf(0.05, 0.018, t)), pole * 0.95)
	BuildingParts.add_mesh(oar, wood)
	add_child(oar)
	_oars.append(oar)
	var pin := MeshSketch.new()
	pin.stick(oar.position + Vector3(-side * 0.02, -0.16, 0.06), oar.position + Vector3(-side * 0.02, 0.15, 0.06), 0.02, 0.016, 6, BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(self, pin)


## Moves everybody on and says how hard they pull at this moment, -1 to 2.
func pull_now(delta: float, order: float, hard: bool) -> float:
	_effort = move_toward(_effort, absf(order), delta * 0.8)
	if absf(order) > 0.1:
		_way = signf(order)
	var before: float = fposmod(_beat, TAU)
	_beat += delta * TAU * boat.strokes_per_minute / 60.0 * (1.35 if hard else 1.0) * (1.0 if _effort > 0.05 else 0.0)
	var now: float = fposmod(_beat, TAU)
	var deep: float = smoothstep(-0.15, 0.35, sin(_beat))
	if _effort > 0.2 and now < before:
		SkillSounds.play(self, &"step_water", global_position, -8.0, 0.75)
		SkillSounds.play(self, &"ship_creak", global_position, -14.0, 1.3, 0.8)
	for i: int in _oars.size():
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var oar: Node3D = _oars[i]
		oar.rotation.y = side * SWING * cos(_beat) * _way * _effort
		oar.rotation.z = -side * (DIP - 0.13 * (1.0 - deep) * _effort - 0.17 * (1.0 - _effort))
		if _effort > 0.2 and deep > 0.8:
			WaterRipples.touch(oar.global_transform * Vector3(side * (OUTSIDE - 0.2), 0, 0), 0.26, 0.022 * _effort)
	# The mean over a whole stroke is one.
	return maxf(sin(_beat), 0.0) * PI * _way * _effort


func _process(delta: float) -> void:
	for i: int in _figures.size():
		var man: Figure = _figures[i]
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var points: Array[Vector3] = []
		var from_oar: Transform3D = Smooth.seen(man).affine_inverse() * Smooth.seen(_oars[i])
		for along: float in [INSIDE, INSIDE - 0.40]:
			points.append(from_oar * Vector3(-side * along, 0, 0))
		# They look aft, so left and right are changed.
		if points[0].x > points[1].x:
			points.reverse()
		man.motion.handles = points
		man.animate(delta)
