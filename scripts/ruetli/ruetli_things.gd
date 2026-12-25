extends SiteBuilder
## Little: a hut for hay, a log beside a fire place, planks at the shore.
## No monument, no flag, no swearing men. That story was written down about 170
## years later, and nobody mentions this meadow before.

## Trunks on which boats are pulled ashore: from and to, seen from the landing.
const SLIPS: Array[Vector4] = [Vector4(7.0, -1.9, 13.6, -3.1), Vector4(7.3, -0.4, 13.9, -1.6)]
const LOG_LONG: float = 3.2


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_hut()
	_seat()
	_landing()
	for spot: Vector2 in [Vector2(14, 34), Vector2(6, 92)]:
		YardParts.hay_pole(at(spot), spot, 1.1)
	show_all()


func _hut() -> void:
	var hut := LogHouse.new()
	var site: Dictionary = RuetliPlan.HUT
	hut.size = site.size
	hut.wood = BuildingParts.OLD_LOG
	hut.wall_height = 2.5
	hut.roof_rise = 1.15
	hut.base_height = 0.35
	hut.dressed = false
	hut.build_seed = 91
	hut.openings.assign([{side = LogHouse.Wall.FRONT, at = 0.3, width = 1.3, bottom = 0.0, height = 1.85, kind = "gate"}])
	hut.position = _shape.on_ground(site.at)
	hut.rotation_degrees.y = site.facing
	add_child(hut)


## The log lies across the view; whoever sits on it has the lake in front.
func _seat() -> void:
	var spot: Vector2 = RuetliPlan.LOOKOUT
	var site: SiteSketch = at(spot)
	var middle: Vector3 = _shape.on_ground(spot)
	var half := Vector3(0.25, 0.0, LOG_LONG * 0.5)
	site.base.cut_log(middle + Vector3(-half.x, 0.20, -half.z) - site.origin, middle + Vector3(half.x, 0.21, half.z) - site.origin, 0.23, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 10)
	site.solid(middle + Vector3.UP * 0.21, Vector3(0.42, 0.42, LOG_LONG), Basis(Vector3.UP, atan2(half.x, half.z)))
	var stump: Vector3 = _shape.on_ground(spot + Vector2(0.4, 2.7))
	site.base.cut_log(stump - Vector3.UP * 0.1 - site.origin, stump + Vector3.UP * 0.40 - site.origin, 0.17, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	site.solid(stump + Vector3.UP * 0.2, Vector3(0.4, 0.45, 0.4))
	var fire := HearthFire.new()
	fire.position = _shape.on_ground(RuetliPlan.FIRE, 0.06)
	fire.light_range = 9.0
	fire.light_energy = 3.0
	fire.flame_size = Vector2(0.8, 0.95)
	add_child(fire)
	for i: int in 10:
		var turn: float = i * TAU / 10.0
		site.thing(fire.position + Vector3(cos(turn) * 0.44, 0.02, sin(turn) * 0.44), Vector3(0.21, 0.19, 0.17) * site.rng.randf_range(0.8, 1.2), site.shade(YardParts.DRY_STONE, 0.3), Basis(Vector3.UP, turn))


## Two trunks as a slip, a post to tie a boat to.
func _landing() -> void:
	var spot: Vector2 = RuetliPlan.LANDING
	var site: SiteSketch = at(spot)
	for slip: Vector4 in SLIPS:
		var a: Vector2 = spot + Vector2(slip.x, slip.y)
		var b: Vector2 = spot + Vector2(slip.z, slip.w)
		site.base.cut_log(_shape.on_ground(a, 0.06) - site.origin, _shape.on_ground(b, 0.10) - site.origin, 0.13, site.shade(BuildingParts.OLD_LOG), BuildingParts.CUT_WOOD, 7)
	var post: Vector3 = _shape.on_ground(spot + Vector2(8.6, 2.2))
	site.pile(post - Vector3.UP * 0.5, post + Vector3.UP * 1.0, 0.11, site.shade(BuildingParts.OLD_LOG))
	site.solid(post + Vector3.UP * 0.4, Vector3(0.25, 1.2, 0.25))
