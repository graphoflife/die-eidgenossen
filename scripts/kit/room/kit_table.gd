class_name KitTable
extends Node3D
## A laid table with its two benches. Origin: middle of the table on the floor,
## the long side runs along x.

const GROUP: StringName = &"kit_tables"
const HIGH: float = 0.77
const LONG: float = 2.2
const WIDE: float = 1.76              ## with the benches
const BREAD := Vector3(-0.28, 0.05, 0.0)
const CLAY := Color(0.095, 0.045, 0.026, 0.35)
const LINEN := Color(0.50, 0.46, 0.38, 0.35)
const CRUST := Color(0.120, 0.062, 0.024, 0.35)

## How many have a place there.
var places: int = 1
var with_candle: bool = false
## A cloth of fresh linen on it.
var linen: bool = false

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()
var _drawn: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	Ahead.finish(self)


func build_ahead() -> void:
	add_child(_body)
	for end: float in [-1.0, 1.0]:
		BuildingParts.add_box(_body, Vector3(0, 0.23, end * 0.74), Vector3(LONG, 0.46, 0.28))
		add_child(RestSeat.new(Vector3(0, 0, end * 0.74), Vector3(0, 0, -end), LONG - 0.3, 0.46))
	BuildingParts.add_box(_body, Vector3(0, 0.38, 0), Vector3(LONG, 0.76, 0.8))
	_draw()
	if with_candle:
		_burn(Vector3(-0.65, HIGH, 0.0))


## Laid for somebody else, also while one plays.
func lay(for_so_many: int) -> void:
	if places == for_so_many:
		return
	places = for_so_many
	_drawn.queue_free()
	_draw()


func _draw() -> void:
	_rng.seed = 32
	_sketch = MeshSketch.new()
	for i: int in 3:
		_sketch.box(Vector3(0, HIGH - 0.03, (i - 1) * 0.27), Vector3(LONG, 0.06, 0.26), _wood())
	for end: float in [-1.0, 1.0]:
		_sketch.box(Vector3(end * 0.85, 0.36, 0), Vector3(0.09, 0.72, 0.6), _wood())
		_sketch.box(Vector3(0, 0.43, end * 0.74), Vector3(LONG, 0.06, 0.28), _wood())
		for leg: float in [-0.85, 0.85]:
			_sketch.box(Vector3(leg, 0.2, end * 0.74), Vector3(0.07, 0.42, 0.22), _wood(BuildingParts.LOG))
	if linen:
		_cloth()
	Turned.jug(_sketch, Vector3(0.12, HIGH, 0.02), CLAY, 0.6)
	Turned.draw(_sketch, Transform3D(Basis.IDENTITY, Vector3.UP * HIGH + BREAD), Turned.LOAF, CRUST)
	if places == 1:
		_place(Vector3(0.55, HIGH, 0.27), 1.0)
	else:
		for x: float in [-0.72, 0.0, 0.72]:
			_place(Vector3(x, HIGH, 0.27), 1.0)
		for x: float in [-0.42, 0.42]:
			_place(Vector3(x, HIGH, -0.27), -1.0)
	if with_candle:
		_candle(Vector3(-0.65, HIGH, 0.0))
	_drawn = BuildingParts.add_mesh(self, _sketch)


func _wood(tone: Color = BuildingParts.PLANK) -> Color:
	return BuildingParts.shade(tone, _rng)


## Hangs over the edges a little; short, so that nobody sits on it.
func _cloth() -> void:
	const LIES := Vector2(LONG - 0.24, 0.90)
	_sketch.box(Vector3(0, HIGH + 0.004, 0), Vector3(LIES.x, 0.012, LIES.y), LINEN)
	for side: float in [-1.0, 1.0]:
		_sketch.box(Vector3(0, HIGH - 0.085, side * LIES.y * 0.5), Vector3(LIES.x, 0.18, 0.012), LINEN)
		_sketch.box(Vector3(side * (LIES.x * 0.5 - 0.10), HIGH + 0.011, 0), Vector3(0.05, 0.004, LIES.y), Color(0.20, 0.055, 0.035, 0.35))


## Bowl, spoon and cup for one person.
func _place(at: Vector3, near: float) -> void:
	var tone: Color = _wood(BuildingParts.CUT_WOOD * 0.75)
	_sketch.stick(at, at + Vector3.UP * 0.055, 0.055, 0.105, 10, tone)
	_sketch.disc(at + Vector3.UP * 0.035, Vector3.UP, 0.088, 10, tone * 0.5)
	_sketch.box(at + Vector3(0.16, 0.008, 0.02 * near), Vector3(0.022, 0.012, 0.17), _wood(BuildingParts.CUT_WOOD * 0.6))
	var cup: Vector3 = at + Vector3(-0.15, 0, -0.10 * near)
	_sketch.stick(cup, cup + Vector3.UP * 0.095, 0.034, 0.043, 8, _wood(BuildingParts.CUT_WOOD * 0.6))


func _candle(at: Vector3) -> void:
	_sketch.stick(at, at + Vector3.UP * 0.03, 0.07, 0.085, 8, CLAY)
	_sketch.stick(at + Vector3.UP * 0.03, at + Vector3.UP * 0.12, 0.018, 0.015, 6, Color(0.5, 0.45, 0.33, 0.0))


## One small flame lights the table; without shadows, so it costs little.
func _burn(at: Vector3) -> void:
	var flame := MeshInstance3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.011
	drop.height = 0.05
	drop.radial_segments = 6
	drop.rings = 3
	flame.mesh = drop
	flame.position = at + Vector3.UP * 0.15
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.78, 0.42)
	flame.material_override = glow
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.80, 0.56)
	light.light_energy = 1.5
	light.omni_range = 6.0
	light.position = at + Vector3.UP * 0.35
	light.light_volumetric_fog_energy = 0.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 14.0
	light.distance_fade_length = 5.0
	add_child(light)
