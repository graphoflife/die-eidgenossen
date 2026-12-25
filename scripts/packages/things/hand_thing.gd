class_name HandThing
extends QuestThing
## "hand": an arm that reaches out between the blocks of the valley and holds a candle
## out to whoever is there, and somebody who coughs behind them.
##   at      a point near them
##   on      a fact: from then on it is there
##   off     a fact: with it, it is gone

const COUGHS: float = 7.0
## So high above the ground, metres.
const AT_HEIGHT: float = 1.2
## Looked for a gap so many steps to each side, metres.
const ACROSS: int = 4
const STEP: float = 0.2
## The hand reaches so far over the stones beside it; the arm is no longer than this, metres.
const REACHES: float = 0.60
const LONGEST: float = 1.15
## First the stones come to rest, seconds.
const SETTLES: float = 1.6
const SKIN := Color(0.74, 0.55, 0.43)
const SLEEVE := Color(0.58, 0.53, 0.44)
## A little larger than life, to be seen from where one strikes.
const LARGER: float = 1.4

var arm: Node3D

var _fingers: Array[Node3D] = []
var _long: float = 0.0
var _candle: Candle
var _time: float = 0.0
var _waits: float = SETTLES
var _next: float = 1.2


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["on", "off"] as Array[String]))
	check_points(what, ["at"], quest, c)
	c.one_of(what, "on", QuestFile.facts(quest))
	c.one_of(what, "off", QuestFile.facts(quest))


func _process(delta: float) -> void:
	var there: bool = run.facts.has(thing.on) and not run.facts.has(thing.off)
	_waits = maxf(_waits - delta, 0.0) if there else SETTLES
	if arm != null and not there:
		arm.queue_free()
		arm = null
		_fingers.clear()
	elif arm == null and there and _waits <= 0.0:
		_reach_out()
	if arm == null:
		return
	_time += delta
	_next -= delta
	if _next <= 0.0:
		_next = COUGHS * randf_range(0.8, 1.3)
		SkillSounds.play(self, &"cough", arm.global_position + Vector3.UP * 0.2, -1.0, 1.05)
		_candle.shake()
	_hold_out()


## In the deepest gap between the blocks, as far as over the stones beside it.
func _reach_out() -> void:
	var rock: ValleyRock = ValleyRock.here(get_tree())
	if rock == null:
		return
	var wall: RockWall = rock.wall
	var faces: Array[float] = []
	for i: int in ACROSS * 2 + 1:
		faces.append(_face_at(wall, (i - ACROSS) * STEP))
	var best: int = ACROSS
	for i: int in range(1, faces.size() - 1):
		if faces[i] < faces[best]:
			best = i
	var tip: float = maxf(faces[best], maxf(faces[best - 1], faces[best + 1])) + REACHES
	_long = minf(tip - faces[best] + 0.15, LONGEST)
	arm = Node3D.new()
	add_child(arm)
	arm.global_transform = Transform3D((Basis(Vector3.UP, PI) * wall.global_basis).scaled(Vector3.ONE * LARGER), wall.front() + wall.global_basis.x * (best - ACROSS) * STEP + wall.global_basis.z * tip + Vector3.UP * AT_HEIGHT)
	_draw()
	_candle = Candle.new()
	_candle.position = Vector3(-0.012, 0.012, -0.095)
	_candle.strength = 1.5
	_candle.scale = Vector3.ONE * 1.4
	_candle.reach = 5.0
	arm.add_child(_candle)


## The origin is the wrist, the fingers point along -z, the sleeve goes back into the gap.
func _draw() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0, 0.03), Vector3(0, -0.02, 0.12), 0.026, 0.032, 9, SKIN, true)
	sketch.stick(Vector3(0, -0.015, 0.09), Vector3(0, -0.04, 0.10 + _long / LARGER), 0.052, 0.068, 10, SLEEVE, true)
	sketch.stick(Vector3(0, 0, 0.03), Vector3(0, 0, -0.075), 0.030, 0.040, 9, SKIN, true)
	BuildingParts.add_mesh(arm, sketch)
	for i: int in 5:
		var joint := Node3D.new()
		var thumb: bool = i == 4
		joint.position = Vector3(-0.036, 0.0, -0.02) if thumb else Vector3(-0.030 + 0.020 * i, 0.005, -0.07)
		joint.rotation.y = 0.8 if thumb else 0.12 - 0.08 * i
		var finger := MeshSketch.new()
		var long: float = [0.070, 0.080, 0.075, 0.060, 0.055][i]
		finger.stick(Vector3.ZERO, Vector3(0, 0, -long * 0.55), 0.0105, 0.0095, 6, SKIN, true)
		finger.stick(Vector3(0, 0, -long * 0.55), Vector3(0, -0.012, -long), 0.0095, 0.007, 6, SKIN, true)
		BuildingParts.add_mesh(joint, finger)
		arm.add_child(joint)
		_fingers.append(joint)


## The fist closes round the candle; the arm grows tired and rises again.
func _hold_out() -> void:
	for i: int in _fingers.size():
		_fingers[i].rotation.x = -1.15 + 0.05 * sin(_time * 1.6 - i * 0.5) if i < 4 else -0.35
	arm.rotation.x = 0.10 + 0.07 * sin(_time * 0.7) + 0.02 * sin(_time * 5.1)


## How far the blocks stand out before the front, metres; loose stones do not count.
func _face_at(wall: RockWall, aside: float) -> float:
	var out: Vector3 = wall.global_basis.z
	var before: Vector3 = wall.front() + Vector3.UP * AT_HEIGHT + wall.global_basis.x * aside + out * 2.2
	var ray := PhysicsRayQueryParameters3D.create(before, before - out * 4.0)
	var passed: Array[RID] = [run.player.get_rid()]
	for i: int in 12:
		ray.exclude = passed
		var met: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if met.is_empty():
			break
		if not met.collider is RigidBody3D:
			return out.dot((met.position as Vector3) - wall.front())
		passed.append(met.rid)
	return -0.6
