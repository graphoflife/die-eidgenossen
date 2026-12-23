class_name CrystalCleft
extends WorkRock
## A rock face with a white band of quartz. Somewhere behind it is a hollow
## with crystals: knock and listen. Hard blows open it, but inside only a light
## hand brings anything home.

signal emptied(whole: int)

enum State {CLOSED, OPEN, EMPTY}

@export var lid_bite: float = 0.34
@export var loosen_bite: float = 0.36
## Above this force a crystal breaks.
@export var breaks_from: float = 0.72

## Directions of the places along the band.
const PLACES: Array[Vector3] = [Vector3(-0.62, 0.30, 1.0), Vector3(0.02, 0.10, 1.0), Vector3(0.60, 0.26, 1.0)]

## What grows inside: [turn on the wall in degrees, depth, radius of the largest, how many, can be taken].
const GROUPS: Array[Array] = [
	[252.0, 0.42, 0.041, 7, true], [302.0, 0.40, 0.032, 6, true], [203.0, 0.46, 0.030, 6, true], [43.0, 0.44, 0.029, 6, true],
	[100.0, 0.52, 0.034, 8, false], [148.0, 0.45, 0.024, 6, false], [335.0, 0.55, 0.028, 7, false], [225.0, 0.66, 0.036, 8, false], [280.0, 0.68, 0.030, 8, false]]

var state: State = State.CLOSED
var hollow: Spot
var whole: int = 0

## Crystals beside their spots, in the same order.
var _crystals: Array[Node3D] = []
var _loose: Array[Node3D] = []
var inside: CleftHollow

var _inner_spots: Array[Spot] = []
var _closed: Array[Node3D] = []
var _opened: Array[Node3D] = []
var _look_inside: ShaderMaterial


func _init(size: Vector3, luck: int) -> void:
	super(size, luck)


func _ready() -> void:
	var marks := RockMarks.new()
	for vein: int in 3:
		var band: Array[Vector3] = []
		for i: int in 33:
			var x: float = lerpf(-1.25, 1.25, i / 32.0) * (1.0 - 0.22 * vein)
			band.append(Vector3(x, 0.10 + 0.47 * x * x + 0.11 * vein * (1.0 + 0.6 * x) + 0.03 * sin(i * 1.3 + vein * 2.2), 1.0))
		marks.add(along(band), RockMarks.Kind.QUARTZ, 0.05)
	wear(marks)
	for i: int in PLACES.size():
		spot_at(PLACES[i], 0.0)
	hollow = spots[_noise.seed % spots.size()]
	hollow.worth = 1.0
	# The hollow is there from the start, behind the closed skin: opening it costs nothing.
	inside = CleftHollow.new(Skill.pointing(hollow.at, hollow.out, Vector3.UP), 7)
	for side: float in [-1.0, 1.0]:
		var outside: ArrayMesh = half_mesh(side, false)
		var body: StaticBody3D = solid(outside)
		var closed: Node3D = draw_skin(outside, 0.7)
		var open: Node3D = draw_skin(inside.cut(outside), 0.7)
		body.add_child(closed)
		body.add_child(open)
		open.hide()
		_closed.append(closed)
		_opened.append(open)
		add_child(body)
	_look_inside = Quartz.material(global_basis * hollow.out, 1.0)
	inside.build(_look_inside, NoiseTextures.soft(), Patterns.stack())
	inside.hide()
	add_child(inside)
	_grow_crystals()
	_break_rim()
	recall_work()


# --- Coming back to it ----------------------------------------------------------------

## A crystal is still in the wall (0), loose (1) or gone (2).
func _to_memory() -> Dictionary:
	var crystals: Array[int] = []
	for i: int in _crystals.size():
		crystals.append(1 if _crystals[i] in _loose else (0 if _inner_spots[i].open else 2))
	return {state = state, depth = hollow.depth, whole = whole, crystals = crystals, depths = _inner_spots.map(func(it: Spot) -> float: return it.depth)}


func _recall(data: Dictionary) -> void:
	state = data.state
	hollow.depth = data.depth
	whole = data.whole
	for i: int in _crystals.size():
		var now: int = data.crystals[i]
		_inner_spots[i].open = now == 0
		_inner_spots[i].depth = data.depths[i]
		_crystals[i].visible = now != 2
		if now == 1:
			_loose.append(_crystals[i])
	if state != State.CLOSED:
		_show_open()


func strike(spot: Spot, force: float, good: bool) -> StringName:
	match state:
		State.CLOSED:
			if spot != hollow:
				return &"bad"
			if not good:
				return &"light"
			spot.depth += lid_bite * force
			SkillSounds.play(self, &"mallet", to_global(spot.at), 0.0, 0.7)
			if spot.depth >= 1.0:
				_open()
			return &"good"
		State.OPEN:
			var number: int = spots.find(spot)
			if force > breaks_from:
				_break(number)
				return &"bad"
			spot.depth += loosen_bite
			SkillSounds.play(self, &"anvil", to_global(spot.at), -14.0, 2.6)
			_crystals[number].rotate_object_local(Vector3.BACK, 0.10)
			if spot.depth >= 1.0:
				spot.open = false
				_loose.append(_crystals[number])
				_check_empty()
			return &"good"
	return &"light"


func knock(spot: Spot) -> float:
	return 1.0 if spot == hollow and state == State.CLOSED else 0.0


func _open() -> void:
	state = State.OPEN
	var at: Vector3 = hollow.at
	var out: Vector3 = hollow.out
	SkillSounds.play(self, &"land_stone", to_global(at), 6.0, 0.7)
	WoodChips.burst(self, to_global(at), global_basis * out, WoodChips.Shape.GRIT, Color(0.60, 0.57, 0.50), 30, 2.4, 1.6, 50.0, 1.8)
	WoodChips.burst(self, to_global(at), global_basis * out, WoodChips.Shape.DUST, Color(0.52, 0.47, 0.38, 0.5), 14, 1.2, 2.0, 60.0, 1.3)
	_show_open()
	Lines.say("rock_crystals", 5.0)


func _show_open() -> void:
	for skin_closed: Node3D in _closed:
		skin_closed.hide()
	for skin_open: Node3D in _opened:
		skin_open.show()
	inside.show()
	look.set_shader_parameter(&"broken", Vector4(hollow.at.x, hollow.at.y, hollow.at.z, 0.52))
	spots.assign(_inner_spots)


## Four groups that can be taken, and others that sit too deep.
func _grow_crystals() -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = 5
	for group: Array in GROUPS:
		var place: Array[Vector3] = inside.wall_at(deg_to_rad(group[0]), group[1])
		var grown: Node3D = Quartz.cluster(group[2], group[3], _look_inside, chance)
		inside.add_child(grown)
		grown.transform = Skill.pointing(place[0] - place[1] * float(group[2]) * 0.8, place[1], Vector3.FORWARD)
		if not group[4]:
			continue
		var spot := Spot.new()
		var tip: Vector3 = place[0] + place[1] * float(group[2]) * 3.0
		spot.at = inside.transform * tip
		spot.out = (inside.basis * (place[1] + Vector3.UP * 0.8)).normalized()
		spot.worth = 1.0
		spot.known = 1.0
		_inner_spots.append(spot)
		_crystals.append(grown)


## Broken stones in the mouth and at the foot of the rock.
func _break_rim() -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = 7
	for i: int in 11:
		var chunk: MultiMeshInstance3D = draw(RockShapes.mesh(RockShapes.Kind.BLOCK, i % 3, 0), true, chance.randf())
		inside.add_child(chunk)
		chunk.scale = Vector3.ONE * chance.randf_range(0.035, 0.105)
		chunk.rotation = Vector3(chance.randf(), chance.randf(), chance.randf()) * TAU
		var ground: Vector3 = to_global(Vector3(hollow.at.x + chance.randf_range(-0.55, 0.55), 0, half.z + chance.randf_range(0.15, 0.75)))
		ground.y = TerrainShape.shared().height_at(ground.x, ground.z) + chunk.scale.x * 0.3
		chunk.position = inside.transform.affine_inverse() * to_local(ground)


func _break(number: int) -> void:
	var spot: Spot = spots[number]
	spot.open = false
	var at: Vector3 = to_global(spot.at)
	_crystals[number].hide()
	SkillSounds.play(self, &"anvil", at, 0.0, 3.2)
	WoodChips.burst(self, at, global_basis * spot.out, WoodChips.Shape.CHIP, Color(0.86, 0.92, 0.97), 22, 3.0, 1.4, 60.0, 0.7)
	Lines.say("rock_broken", 4.0)
	_check_empty()


func offer() -> String:
	return "Take the crystal" if not _loose.is_empty() else ""


func use_hands() -> void:
	if _loose.is_empty():
		return
	var crystal_taken: Node3D = _loose.pop_back()
	whole += 1
	SkillSounds.play(self, &"anvil", crystal_taken.global_position, -10.0, 2.9)
	var to: Vector3 = inside.to_local(player().global_position + Vector3.UP * 1.15)
	var lift: Tween = create_tween()
	# Out through the mouth first, then into the bag.
	lift.tween_property(crystal_taken, "position", Vector3(0.0, 0.22, 0.0), 0.5).set_trans(Tween.TRANS_SINE)
	lift.tween_interval(0.35)
	lift.tween_property(crystal_taken, "position", to, 0.35)
	lift.tween_callback(crystal_taken.hide)
	_check_empty()


func _check_empty() -> void:
	if state != State.OPEN or not _loose.is_empty():
		return
	for spot: Spot in spots:
		if spot.open:
			return
	state = State.EMPTY
	Lines.say("rock_fine" if whole >= 3 else ("rock_some" if whole > 0 else "rock_none"), 6.0)
	emptied.emit(whole)
