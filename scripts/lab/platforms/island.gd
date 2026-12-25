class_name Island
extends Node3D
## What the lab adds to a piece of wild land: white floor, the cut through the
## ground on all four sides, and the deck with plates for season, hour and weather.

const SEASONS: Array[Array] = [[&"spring", "Spring", "Frühling"], [&"summer", "Summer", "Sommer"], [&"autumn", "Autumn", "Herbst"], [&"winter", "Winter", "Winter"]]
const HOURS: Array[Array] = [[7.0, "Morning", "Morgen"], [12.5, "Midday", "Mittag"], [17.4, "Late light", "Spätes Licht"], [20.2, "Dusk", "Dämmerung"], [23.5, "Night", "Nacht"]]
const EDGE_SHADER: Shader = preload("res://shaders/island_edge.gdshader")
## The cut stands so far outside the skirt of the ground, metres.
const OUTSIDE: float = 0.03

var _shape: IslandShape
var _pads: Array[LabPad] = []
var _back: LabPad
var _weathers: Array = []


func _ready() -> void:
	Ahead.finish(self)
	_name_pads()
	Season.changed.connect(_name_pads.unbind(1))


func build_ahead() -> void:
	_shape = TerrainShape.shared() as IslandShape
	add_child(LabParts.slab(Vector3(0, -1.02, 0), Vector3(3000, 2, 3000), LabParts.FLOOR))
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	add_child(ground)
	_build_cut()
	_build_deck()
	_shape.furnish(self)


# --- The cut ------------------------------------------------------------------------

## UV = metres along the side, metres below the turf. Red = under water.
func _build_cut() -> void:
	var half: float = TerrainShape.HALF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in 4:
		var along := Vector2.RIGHT.rotated(side * PI * 0.5).round()
		var out := Vector2(-along.y, along.x)
		for i: int in int(half * 2.0):
			var ends: Array[Vector3] = []
			var depths: Array[Vector2] = []
			var wet: Array[Color] = []
			for step: int in 2:
				var at: Vector2 = along * (i + step - half) + out * half
				var top: float = _shape.height_at(at.x, at.y)
				var under: Color = Color.RED * smoothstep(-0.05, 0.05, _shape.water_level_at(at.x, at.y) - top)
				wet.append_array([under, under])
				var seen: Vector2 = at + out * OUTSIDE
				ends.append_array([Vector3(seen.x, top, seen.y), Vector3(seen.x, IslandShape.FLOOR - 0.05, seen.y)])
				depths.append_array([Vector2(side * 71.0 + i + step, 0.0), Vector2(side * 71.0 + i + step, top + 0.05)])
			for corner: int in [0, 2, 1, 1, 2, 3]:
				tool.set_normal(Vector3(out.x, 0, out.y))
				tool.set_uv(depths[corner])
				tool.set_color(wet[corner])
				tool.add_vertex(ends[corner])
	var material := ShaderMaterial.new()
	material.shader = EDGE_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"soil", _shape.soil())
	var cut := MeshInstance3D.new()
	cut.mesh = tool.commit()
	cut.material_override = material
	add_child(cut)


# --- The deck -----------------------------------------------------------------------

func _build_deck() -> void:
	var deck: Rect2 = _shape.deck()
	var middle: Vector2 = deck.get_center()
	var high: float = _shape.deck_height()
	LabParts.box(self, Vector3(middle.x, 0, middle.y), Vector3(deck.size.x, high, deck.size.y))
	# A ramp down to the floor, so that one can walk around the block.
	var long: float = high * 2.6
	var slope: float = atan2(high, long)
	LabParts.box(self, Vector3(deck.end.x + long * 0.5, high * 0.5, middle.y) - Vector3(sin(slope), cos(slope), 0) * 0.2, Vector3(Vector2(long, high).length(), 0.2, 2.6), LabParts.WHITE, Vector3(0, 0, -slope))
	for i: int in 3:
		var pad := LabPad.new(Vector3(deck.position.x + 1.3 + i * 1.9, high, deck.end.y - 1.3), ["1", "2", "3"][i], " ")
		pad.stepped_on.connect([_next_season, _next_hour, _next_weather][i])
		_pads.append(pad)
		add_child(pad)
	_back = LabPad.new(Vector3(deck.end.x - 1.2, high, deck.end.y - 1.3), "↓", " ")
	_back.is_chosen = true
	_back.stepped_on.connect(func() -> void:
		if not Journey.is_busy():
			Journey.travel(&"lab"))
	add_child(_back)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or Journey.is_busy():
		return
	for pad: LabPad in _pads:
		pad.look(player)
	_back.look(player)


func _next_season() -> void:
	var now: int = SEASONS.find_custom(func(one: Array) -> bool: return one[0] == Season.current)
	Season.use(SEASONS[(now + 1) % SEASONS.size()][0])
	Weather.jump_to(&"clear")
	_name_pads()


func _next_hour() -> void:
	DayClock.set_hours(HOURS[(_hour_now() + 1) % HOURS.size()][0])
	_name_pads()


func _next_weather() -> void:
	Weather.change_to(_weathers[(_weathers.find(Weather.target_state) + 1) % _weathers.size()])
	_name_pads()


## The hour of the list that is nearest to the clock.
func _hour_now() -> int:
	var best: int = 0
	for i: int in HOURS.size():
		if absf(HOURS[i][0] - DayClock.hours) < absf(HOURS[best][0] - DayClock.hours):
			best = i
	return best


func _name_pads() -> void:
	_weathers = SeasonWeather.states(Season.current).keys()
	var german: bool = Words.is_swiss()
	var season: Array = SEASONS.filter(func(one: Array) -> bool: return one[0] == Season.current)[0]
	_pads[0].words = season[2 if german else 1]
	_pads[1].words = HOURS[_hour_now()][2 if german else 1]
	_pads[2].words = String(Weather.target_state).capitalize()
