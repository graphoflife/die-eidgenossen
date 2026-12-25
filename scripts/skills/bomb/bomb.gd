class_name Bomb
extends Carried
## A clay pot full of powder. As soon as it leaves the hand the fuse burns; then
## see Blast. One can also lie anywhere, be taken, thrown, set down, and lit by a blow.

signal burst_open

## Two ways to compare, kept in PlayWays: after a short time, or where it lands.
const LEVEL: StringName = &"bomb"
const FUSE: StringName = &"fuse"
const LANDS: StringName = &"lands"

const CLAY := Color(0.30, 0.19, 0.13, 0.0)
const DARK := Color(0.17, 0.12, 0.09, 0.0)
const CORD := Color(0.66, 0.54, 0.34, 0.0)
const GLOW := Color(1.0, 0.62, 0.20)
const FUSE_TOP := Vector3(0.05, 0.335, 0.0)
const HISS_DB: float = -3.0
## Outline from below: radius, height.
const OUTLINE: Array[Vector2] = [Vector2(0.060, 0.0), Vector2(0.105, 0.035), Vector2(0.130, 0.095), Vector2(0.128, 0.150), Vector2(0.098, 0.205), Vector2(0.050, 0.235), Vector2(0.048, 0.262), Vector2(0.062, 0.275)]

static var fuse_seconds: float = 2.2
## Another bomb or a blow lights it: then it goes quickly.
static var chain_seconds: float = 0.16

var _left: float = -1.0
var _by: Node3D
var _by_impact: bool = false
var _spark: Node3D
var _light: OmniLight3D
var _hiss: AudioStreamPlayer3D
var _look := Node3D.new()
var _since_spit: float = 0.0


func _init() -> void:
	title = "bomb"
	weight = 0.35


func _ready() -> void:
	super()
	add_child(_look)
	draw(_look)


static func draw(to: Node3D) -> void:
	var pot := MeshSketch.new()
	for i: int in OUTLINE.size() - 1:
		pot.stick(Vector3(0, OUTLINE[i].y, 0), Vector3(0, OUTLINE[i + 1].y, 0), OUTLINE[i].x, OUTLINE[i + 1].x, 16, CLAY if i != 5 else DARK, i == OUTLINE.size() - 2)
	# Cord round the belly holds the lid down.
	for y: float in [0.088, 0.128]:
		pot.stick(Vector3(0, y - 0.007, 0), Vector3(0, y + 0.007, 0), 0.135, 0.135, 16, CORD)
	pot.stick(Vector3(0, 0.27, 0), Vector3(0.02, 0.315, 0), 0.010, 0.009, 6, CORD)
	pot.stick(Vector3(0.02, 0.315, 0), FUSE_TOP, 0.009, 0.007, 6, CORD, true)
	BuildingParts.add_mesh(to, pot)


func is_lit() -> bool:
	return _left >= 0.0


## The fuse burns from now on. A shorter time wins.
func light(seconds: float) -> void:
	if state == State.GONE:
		return
	if is_lit():
		_left = minf(_left, seconds)
		return
	_left = seconds
	_spark = Node3D.new()
	_spark.position = FUSE_TOP
	_look.add_child(_spark)
	var ember := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.022
	ball.height = 0.044
	ball.radial_segments = 8
	ball.rings = 4
	ember.mesh = ball
	ember.material_override = Blast.glow(Color(1.0, 0.85, 0.5))
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spark.add_child(ember)
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 3.0
	_light.light_energy = 1.0
	_spark.add_child(_light)
	_hiss = Sounds.player_3d(self, &"bomb_fuse", HISS_DB, 4.0, Sounds.NEAR, true)
	_hiss.play()


func _process(delta: float) -> void:
	if not is_lit():
		return
	_left -= delta
	# Quicker and quicker, and in the end it swells.
	var near: float = clampf(1.0 - _left / fuse_seconds, 0.0, 1.0)
	_hiss.pitch_scale = 0.9 + 0.7 * near
	var beat: float = absf(sin(Time.get_ticks_msec() * 0.001 * lerpf(8.0, 34.0, near * near)))
	_light.light_energy = lerpf(0.8, 3.0, near) * (0.4 + 0.6 * beat)
	_look.scale = Vector3.ONE * (1.0 + 0.16 * smoothstep(0.75, 1.0, near) * (0.5 + 0.5 * beat))
	_since_spit += delta
	if _since_spit > 0.07:
		_since_spit = 0.0
		WoodChips.burst(get_parent(), _spark.global_position, Vector3.UP, WoodChips.Shape.GRIT, Blast.SPARK, 2, 2.2, 0.35, 70.0, 0.55)
	if _left < 0.0:
		_left = 0.0
		burst()


func burst() -> void:
	if state == State.GONE:
		return
	if hands != null:
		hands.hand_over(hands.things.find(self))
	var parent: Node = get_parent()
	var at: Vector3 = global_position + Vector3.UP * 0.12
	be_gone()
	_left = -1.0
	burst_open.emit()
	Blast.at(parent, at, _by)
	queue_free()


## Whoever sets it down or lets it fall means it.
func _put_down() -> void:
	light(fuse_seconds)


func _let_go() -> void:
	light(fuse_seconds)


## Who has to answer for it.
func whose(who: Node3D) -> void:
	_by = who


func be_thrown(way: Vector3, by: Node3D) -> void:
	_by = by
	_by_impact = PlayWays.of(LEVEL, FUSE) == LANDS
	super(way, by)


func _meets(delta: float) -> bool:
	var met: bool = super(delta)
	if met and _by_impact:
		burst()
	return met


func _drop(delta: float) -> void:
	super(delta)
	if thrown and state == State.FALLS:
		var across: Vector3 = Vector3.UP.cross(velocity).normalized()
		if across.is_normalized():
			global_basis = Basis(across, 8.0 * delta) * global_basis


func _land(speed: float, on_water: bool) -> void:
	if state == State.GONE:
		return
	if on_water:
		# Wet powder does nothing.
		WoodChips.burst(get_parent(), global_position, Vector3.UP, WoodChips.Shape.DUST, Color(0.85, 0.87, 0.88, 0.6), 6, 1.0, 0.8, 40.0, 0.6)
		be_gone()
		queue_free()
		return
	if _by_impact:
		burst()
		return
	global_basis = Basis(Vector3.UP, global_basis.get_euler().y)
	SkillSounds.play(self, &"clay_clink", global_position, -4.0, 0.7)
	super(speed, on_water)


func take_hit(hit: Hit) -> StringName:
	if hit.tool == Blast.TOOL:
		light(chain_seconds)
	else:
		_by = hit.by
		super(hit)
	return &"clay"


func grip() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0.20, 0.03))


func footprint() -> float:
	return 0.14


func force() -> float:
	return 0.5


func spring() -> float:
	return 0.30


func throw_speed() -> float:
	return 17.0


func can_ride() -> bool:
	return not is_lit()
