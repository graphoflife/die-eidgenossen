class_name TracePlaces
extends RefCounted
## Decides where which trace lies. The land is cut into square cells; a cell
## always gets the same traces at the same time of year, so a den found once is
## still there tomorrow. Every trace follows the habitat of its animal in
## life_cast.gd. Few of each: a day's walk should hold a handful of finds.

const CELL: float = 32.0
const PLACEMENT_SEED: int = 1478
## Prints, see trace_print.gdshader.
enum Print {ROE, FOX, BIRD, CATTLE, DUCK, SOLE, TRODDEN, SPLASH}

## Chance per cell where the ground suits.
@export var molehills: float = 0.20
@export var ant_hills: float = 0.36
@export var dens: float = 0.055
@export var marmot_dens: float = 0.22
@export var deer_trails: float = 0.10
@export var nests: float = 0.16
@export var woodpecker_trees: float = 0.10
@export var feeding_places: float = 0.24
@export var feathers: float = 0.16
@export var antlers: float = 0.09
@export var old_bones: float = 0.022
@export var shells: float = 0.22
@export var cow_pats: float = 0.75
@export var shore_prints: float = 0.45
@export var wheel_webs: float = 0.40
@export var sheet_webs: float = 0.55

var sense: Surroundings
var eaves: Array[Transform3D] = []

var _makers: Array[StringName] = [&"_molehills", &"_ant_hill", &"_den", &"_marmot_den", &"_deer_trail", &"_feathers", &"_antler", &"_bones", &"_shells",
		&"_pasture", &"_shore", &"_wheel_web", &"_sheet_webs", &"_below_eaves", &"_in_trees"]
var _shape: TerrainShape = TerrainShape.shared()
var _town: bool = _shape.is_town()
var _rng := RandomNumberGenerator.new()
var _corner := Vector2.ZERO
var _into: Dictionary = {}


## Fills one cell: name of the trace > list of [Transform3D, custom, colour].
func fill(cell: Vector2i, into: Dictionary) -> void:
	for i: int in _makers.size():
		fill_part(cell, i, into)


func parts() -> int:
	return _makers.size()


## One kind of trace only, so that a cell can be spread over several frames.
func fill_part(cell: Vector2i, part: int, into: Dictionary) -> void:
	_into = into
	_corner = Vector2(cell) * CELL
	if not sense.is_inside_land(_corner.x + CELL * 0.5, _corner.y + CELL * 0.5):
		return
	# Each kind has its own dice: more of one never moves another.
	_rng.seed = hash([cell, part, PLACEMENT_SEED, _town])
	call(_makers[part])


# --- Helpers -------------------------------------------------------------------

func _spot() -> Vector3:
	return sense.on_ground(_corner.x + _rng.randf() * CELL, _corner.y + _rng.randf() * CELL)


func _dice(chance: float) -> bool:
	return _rng.randf() < chance


## Open sky or leaves above, no wall, no stone, off the lanes.
func _is_free(at: Vector3, from_lane: float) -> bool:
	return sense.is_inside_land(at.x, at.z) and not _shape.is_wet(at.x, at.z, 0.12) and _shape.building_distance(at.x, at.z) > 0.5 \
			and _shape.trodden_distance(at.x, at.z) >= from_lane and sense.is_open(at + Vector3.UP * 2.4, at + Vector3.UP * 0.07)


func _is_meadow(at: Vector3) -> bool:
	return LifeCast._meadow(at.x, at.z, at.y)


## Standing on the ground and leaning with it. yaw: turned to; INF = downhill.
func _lie(at: Vector3, yaw: float, size: float, upright: float = 0.0) -> Transform3D:
	var up: Vector3 = _shape.normal_at(at.x, at.z).lerp(Vector3.UP, upright).normalized()
	var ahead := Vector3(sin(yaw), 0, cos(yaw)) if yaw != INF else Vector3(up.x, 0, up.z).normalized()
	var side: Vector3 = up.cross(ahead).normalized()
	return Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3.ONE * size), at)


func _put(id: StringName, place: Transform3D, reach: float, color := Color.WHITE, mark: float = 0.0, brightness: float = 0.0) -> void:
	if not _into.has(id):
		_into[id] = []
	var bright: float = brightness if brightness > 0.0 else _rng.randf_range(0.82, 1.2)
	(_into[id] as Array).append([place, Color(bright, _rng.randf(), mark, reach), color])


## yaw: where the foot points to. size: width and length, metres.
func _print(kind: Print, at: Vector3, yaw: float, size: Vector2, depth: float, reach: float = 14.0) -> void:
	var place: Transform3D = _lie(sense.on_ground(at.x, at.z), yaw + PI, 1.0)
	place.basis = place.basis.scaled_local(Vector3(size.x, 1.0, size.y))
	if not _into.has(&"prints"):
		_into[&"prints"] = []
	(_into[&"prints"] as Array).append([place, Color(depth, float(kind), _rng.randf(), reach), Color.WHITE])


# --- On the ground ---------------------------------------------------------------

## A mole works its way along one tunnel: a winding row of hills.
func _molehills() -> void:
	if not _dice(molehills * (0.6 if Season.current == &"summer" else 1.0)):
		return
	var at: Vector3 = _spot()
	var yaw: float = _rng.randf() * TAU
	for i: int in _rng.randi_range(4, 11):
		if _is_meadow(at) and _shape.growing_height(at.y) < 235.0 and _is_free(at, 1.3):
			_put(&"molehill", _lie(at, _rng.randf() * TAU, _rng.randf_range(0.95, 1.55), 0.4), 58.0)
			if _dice(0.25):
				var beside: Vector3 = sense.on_ground(at.x + _rng.randfn() * 0.35, at.z + _rng.randfn() * 0.35)
				_put(&"molehill", _lie(beside, _rng.randf() * TAU, _rng.randf_range(0.6, 0.9), 0.4), 50.0)
		yaw += _rng.randfn() * 0.45
		at += Vector3(sin(yaw), 0, cos(yaw)) * _rng.randf_range(0.7, 2.2)
		at = sense.on_ground(at.x, at.z)


## Wood ants build where the forest opens to the south.
func _ant_hill() -> void:
	if _town or not _dice(ant_hills):
		return
	for i: int in 8:
		var at: Vector3 = _spot()
		var shade: float = _shape.forest_at(at.x, at.z, at.y)
		if shade > 0.12 and shade < 0.62 and _shape.forest_at(at.x, at.z + 9.0, at.y) < shade - 0.08 and _shape.normal_at(at.x, at.z).y > 0.84 \
				and _shape.building_distance(at.x, at.z) > 14.0 and _shape.growing_height(at.y) < 270.0 and _is_free(at, 1.8):
			_put(&"ant_hill", _lie(at, _rng.randf() * TAU, _rng.randf_range(0.8, 1.25), 0.5), 60.0, Color.WHITE, 0.0, _rng.randf_range(0.9, 1.1))
			return


## A fox lives behind one door, badgers behind several.
func _den() -> void:
	if not _dice(dens):
		return
	for i: int in 10:
		var at: Vector3 = _spot()
		var level: float = _shape.normal_at(at.x, at.z).y
		if _shape.forest_at(at.x, at.z, at.y) < 0.42 or level > 0.95 or level < 0.70 or _shape.building_distance(at.x, at.z) < 45.0 or not _is_free(at, 6.0):
			continue
		var badger: bool = _dice(0.45)
		var downhill: Vector3 = _lie(at, INF, 1.0).basis.z
		var across: Vector3 = downhill.cross(Vector3.UP).normalized()
		for k: int in _rng.randi_range(2, 3) if badger else 1:
			var door: Vector3 = at + across * (k * _rng.randf_range(3.2, 5.0)) + downhill * _rng.randfn() * 0.9
			door = sense.on_ground(door.x, door.z)
			if k == 0 or _is_free(door, 6.0):
				_put(&"badger_den" if badger else &"fox_den", _lie(door, INF, _rng.randf_range(0.9, 1.15)), 55.0, Color.WHITE, 0.0, 1.0)
		var front: Vector3 = at + downhill * 1.5
		if badger:
			# Badgers walk on their soles, always the same way.
			_walk(front, atan2(downhill.x, downhill.z) + 0.4, Print.SOLE, 26, 0.30, Vector2(0.055, 0.075), 0.10)
		else:
			_walk(front, atan2(downhill.x, downhill.z) - 0.4, Print.FOX, 34, 0.36, Vector2(0.046, 0.060), 0.02)
			for k: int in _rng.randi_range(1, 2):
				var rest: Vector3 = front + across * _rng.randf_range(-1.4, 1.4) + downhill * _rng.randf_range(0.2, 1.3)
				_feather(sense.on_ground(rest.x, rest.z), [&"hen", &"pigeon"].pick_random() if k == 0 else &"hen")
			if _dice(0.6):
				var bone: Vector3 = front + across * 0.9 + downhill * 0.7
				_put(&"bones", _lie(sense.on_ground(bone.x, bone.z), _rng.randf() * TAU, 0.8), 16.0)
		return


## The colonies dig their own burrow, see shy_beasts.gd; these are the older ones around it.
func _marmot_den() -> void:
	if _town or not _dice(marmot_dens):
		return
	var at: Vector3 = _spot()
	for i: int in _rng.randi_range(1, 3):
		if LifeCast._high_meadow(at.x, at.z, at.y) and _is_free(at, 2.5):
			_put(&"marmot_den", _lie(at, INF, _rng.randf_range(0.85, 1.2)), 45.0, Color.WHITE, 0.0, 1.0)
			var toilet: Vector3 = sense.on_ground(at.x + 1.1, at.z + 0.7)
			_put(&"pellets", _lie(toilet, 0.0, 1.6), 9.0)
		at = sense.on_ground(at.x + _rng.randf_range(-7.0, 7.0), at.z + _rng.randf_range(-7.0, 7.0))


## One line of steps. straddle: how far left and right feet lie apart.
func _walk(from: Vector3, yaw: float, kind: Print, steps: int, stride: float, size: Vector2, straddle: float, depth: float = 0.62) -> void:
	var at: Vector3 = from
	for i: int in steps:
		var ahead := Vector3(sin(yaw), 0, cos(yaw))
		var side: Vector3 = ahead.cross(Vector3.UP) * straddle * (0.5 if i % 2 == 0 else -0.5)
		var foot: Vector3 = at + side
		if not sense.is_inside_land(foot.x, foot.z) or _shape.is_wet(foot.x, foot.z, 0.05):
			return
		if _shape.building_distance(foot.x, foot.z) > 0.6:
			_print(kind, foot, yaw + _rng.randfn() * 0.09, size * _rng.randf_range(0.93, 1.07), depth * _rng.randf_range(0.7, 1.0))
		at += ahead * stride * _rng.randf_range(0.88, 1.1)
		yaw += _rng.randfn() * 0.05


## Roe deer keep to their own narrow ways between cover and water or meadow.
func _deer_trail() -> void:
	if not _dice(deer_trails):
		return
	var at: Vector3 = _spot()
	if _shape.forest_at(at.x, at.z, at.y) < 0.35 or _shape.building_distance(at.x, at.z) < 22.0 or _shape.normal_at(at.x, at.z).y < 0.72:
		return
	# Along the slope, as deer walk.
	var down: Vector3 = _shape.normal_at(at.x, at.z)
	var yaw: float = atan2(down.x, down.z) + PI * 0.5 + _rng.randfn() * 0.3
	for i: int in 52:
		if not sense.is_inside_land(at.x, at.z) or _shape.is_wet(at.x, at.z, 0.2) or _shape.building_distance(at.x, at.z) < 12.0:
			break
		var ahead := Vector3(sin(yaw), 0, cos(yaw))
		_print(Print.TRODDEN, at, yaw, Vector2(0.24, 0.52) * _rng.randf_range(0.85, 1.2), 0.62, 24.0)
		for foot: int in 2:
			var step: Vector3 = at + ahead * _rng.randf_range(-0.25, 0.25) + ahead.cross(Vector3.UP) * _rng.randfn() * 0.06
			_print(Print.ROE, step, yaw + _rng.randfn() * 0.14, Vector2(0.024, 0.034) * _rng.randf_range(0.9, 1.1), 0.75, 11.0)
		if _dice(0.05):
			var aside: Vector3 = at + ahead.cross(Vector3.UP) * 0.3
			_put(&"pellets", _lie(sense.on_ground(aside.x, aside.z), 0.0, _rng.randf_range(0.9, 1.2)), 9.0)
		var here: Vector3 = _shape.normal_at(at.x, at.z)
		var level_way: float = atan2(here.x, here.z) + PI * 0.5
		yaw = lerp_angle(yaw, level_way, 0.10 * (1.0 - here.y) * 6.0) + _rng.randfn() * 0.09
		at += ahead * 0.44
		at = sense.on_ground(at.x, at.z)


## Who lost it: colour, size and whether it is barred like a jay's.
const FEATHERS: Dictionary = {
	&"crow": [Color(0.014, 0.015, 0.019), 1.25, 0.0], &"pigeon": [Color(0.20, 0.215, 0.245), 0.95, 0.0], &"hen": [Color(0.27, 0.115, 0.036), 0.80, 0.0],
	&"duck": [Color(0.185, 0.145, 0.095), 0.85, 0.0], &"jay": [Color(0.10, 0.27, 0.56), 0.42, 1.0], &"kite": [Color(0.30, 0.125, 0.048), 2.1, 0.0], &"goose": [Color(0.55, 0.53, 0.48), 1.3, 0.0],
}


func _feather(at: Vector3, bird: StringName) -> void:
	var look: Array = FEATHERS[bird]
	_put(&"feather", _lie(at + Vector3.UP * 0.003, _rng.randf() * TAU, look[1]), 13.0, look[0], look[2], _rng.randf_range(0.85, 1.15))


func _feathers() -> void:
	# Birds moult in summer.
	if not _dice(feathers * Season.pick(0.8, 1.6, 1.0, 0.5)):
		return
	var at: Vector3 = _spot()
	if not _is_free(at, 0.0):
		return
	var bird: StringName = &"crow"
	if LifeCast._near_houses(at.x, at.z, at.y):
		bird = &"pigeon" if _town else &"hen"
	elif _shape.is_wet(at.x, at.z, 4.0):
		bird = &"goose" if _town and _dice(0.4) else &"duck"
	elif _shape.forest_at(at.x, at.z, at.y) > 0.25:
		bird = &"jay"
	elif _dice(0.2):
		bird = &"kite"
	_feather(at, bird)


## Stags drop them at the end of winter; mice have eaten them by summer.
func _antler() -> void:
	if _town or Season.current != &"spring" or not _dice(antlers):
		return
	var at: Vector3 = _spot()
	var shade: float = _shape.forest_at(at.x, at.z, at.y)
	if shade > 0.05 and shade < 0.7 and _shape.building_distance(at.x, at.z) > 55.0 and _shape.growing_height(at.y) < 260.0 and _shape.normal_at(at.x, at.z).y > 0.80 and _is_free(at, 3.0):
		_put(&"antler", _lie(at, _rng.randf() * TAU, _rng.randf_range(0.85, 1.05)), 24.0)


func _bones() -> void:
	if not _dice(old_bones):
		return
	var at: Vector3 = _spot()
	if _shape.building_distance(at.x, at.z) > 45.0 and _shape.normal_at(at.x, at.z).y > 0.74 and _is_free(at, 4.0):
		_put(&"bones", _lie(at, _rng.randf() * TAU, 1.0), 18.0)


## At the foot of walls and on forest floor rich in lime.
func _shells() -> void:
	if not _dice(shells):
		return
	var at: Vector3 = _spot()
	var by_wall: bool = _shape.building_distance(at.x, at.z) < 3.0
	if _shape.growing_height(at.y) < 220.0 and (by_wall or _shape.forest_at(at.x, at.z, at.y) > 0.15) and _is_free(at, 0.5):
		for i: int in _rng.randi_range(1, 3):
			var spot: Vector3 = sense.on_ground(at.x + _rng.randfn() * 0.25, at.z + _rng.randfn() * 0.25)
			var place: Transform3D = _lie(spot - Vector3.UP * 0.004, _rng.randf() * TAU, _rng.randf_range(0.7, 1.1))
			place.basis = place.basis.rotated(place.basis.x.normalized(), _rng.randf_range(-0.5, 0.5))
			_put(&"snail_shell", place, 9.0)


## Where the cattle stand: pats, hoof prints, and mud around the trough.
func _pasture() -> void:
	if _town or Season.current == &"winter":
		return
	if _shape.hamlet != null and Rect2(_corner, Vector2.ONE * CELL).has_point(_shape.hamlet.trough):
		var trough := Vector3(_shape.hamlet.trough.x, 0, _shape.hamlet.trough.y)
		for i: int in 26:
			var mud: Vector3 = trough + Vector3(_rng.randfn() * 1.5, 0, _rng.randfn() * 1.5)
			if _is_free(sense.on_ground(mud.x, mud.z), 0.0):
				_print(Print.TRODDEN, mud, _rng.randf() * TAU, Vector2(0.62, 0.62) * _rng.randf_range(0.7, 1.3), 0.50, 34.0)
		for i: int in 64:
			var hoof: Vector3 = trough + Vector3(_rng.randfn() * 1.7, 0, _rng.randfn() * 1.7)
			if _is_free(sense.on_ground(hoof.x, hoof.z), 0.0):
				_print(Print.CATTLE, hoof, _rng.randf() * TAU, Vector2(0.050, 0.055) * _rng.randf_range(0.85, 1.1), 0.72)
		for i: int in 3:
			var pat: Vector3 = sense.on_ground(trough.x + _rng.randf_range(-3.4, 3.4), trough.z + _rng.randf_range(1.6, 3.6))
			if _is_free(pat, 0.0):
				_put(&"cow_pat", _lie(pat, _rng.randf() * TAU, _rng.randf_range(0.8, 1.1)), 26.0)
	if not _dice(cow_pats):
		return
	for i: int in 9:
		var at: Vector3 = _spot()
		if not LifeCast._pasture(at.x, at.z, at.y) or not _is_free(at, 1.4):
			continue
		if _dice(0.62):
			_put(&"cow_pat", _lie(at, _rng.randf() * TAU, _rng.randf_range(0.75, 1.15)), 26.0)
			_print(Print.TRODDEN, at, 0.0, Vector2(0.50, 0.42), 0.42, 24.0)
		else:
			_put(&"pellets", _lie(at, 0.0, _rng.randf_range(1.0, 1.3)), 9.0)


## Soft mud keeps the feet of all who come to drink.
func _shore() -> void:
	if not _dice(shore_prints):
		return
	for i: int in 14:
		var at: Vector3 = _spot()
		if not LifeCast._waterside(at.x, at.z, at.y) or _shape.normal_at(at.x, at.z).y < 0.88 or not _is_free(at, 0.3) or (_town and _shape.is_paved(at.x, at.z)):
			continue
		# Along the water: across the slope of the bank.
		var down: Vector3 = _shape.normal_at(at.x, at.z)
		var along: float = atan2(down.x, down.z) + PI * 0.5 * (1.0 if _dice(0.5) else -1.0)
		match _rng.randi_range(0, 3):
			0: _walk(at, along, Print.BIRD, 14, 0.30, Vector2(0.072, 0.086), 0.05)
			1: _walk(at, along + 0.2, Print.DUCK, 24, 0.115, Vector2(0.030, 0.034), 0.08)
			2: _walk(at, along, Print.FOX, 22, 0.36, Vector2(0.024, 0.031), 0.03)
			3: _walk(at, along - 0.3, Print.ROE, 18, 0.40, Vector2(0.024, 0.034), 0.10)
		return


# --- Webs ------------------------------------------------------------------------

func _has_webs() -> bool:
	return Season.current == &"autumn" or Season.current == &"summer"


## Between two dry stalks at the edge of meadow and wood.
func _wheel_web() -> void:
	if not _has_webs() or not _dice(wheel_webs):
		return
	for i: int in _rng.randi_range(1, 3):
		var at: Vector3 = _spot()
		if _shape.forest_at(at.x, at.z, at.y) > 0.5 or _shape.building_distance(at.x, at.z) < 3.0 or _shape.normal_at(at.x, at.z).y < 0.86 or _shape.growing_height(at.y) > 240.0 or not _is_free(at, 1.0):
			continue
		var place: Transform3D = _lie(at, _rng.randf() * TAU, _rng.randf_range(0.92, 1.12), 0.8)
		_put(&"web_stalks", place, 26.0)
		var web: Transform3D = place.translated_local(Vector3.UP * TraceMeshes.WEB_HEIGHT)
		web.basis = web.basis.scaled_local(Vector3.ONE * TraceMeshes.WEB_SIDE)
		_put(&"webs", web, 11.0, Color.WHITE, 0.0, 0.001)


## Hundreds of small mats hang in the grass; only dew shows them.
func _sheet_webs() -> void:
	if not _has_webs() or not _dice(sheet_webs):
		return
	for i: int in 26:
		var at: Vector3 = _spot()
		if not _is_meadow(at) or _shape.growing_height(at.y) > 260.0 or not _is_free(at, 1.6):
			continue
		var place: Transform3D = _lie(at + Vector3.UP * _rng.randf_range(0.16, 0.34), _rng.randf() * TAU, 1.0)
		place.basis = place.basis * Basis.from_euler(Vector3(-PI * 0.5 + _rng.randfn() * 0.12, 0, 0)).scaled_local(Vector3.ONE * _rng.randf_range(0.07, 0.15))
		_put(&"webs", place, 16.0, Color.WHITE, 0.0, 1.0)


# --- On houses and trees ------------------------------------------------------------

## Barn swallows come back to the same nests; below them the ground is white.
func _below_eaves() -> void:
	for seat: Transform3D in eaves:
		if Rect2(_corner, Vector2.ONE * CELL).has_point(Vector2(seat.origin.x, seat.origin.z)):
			_put(&"swallow_nest", seat, 24.0)
			if Season.current == &"spring" or Season.current == &"summer":
				var below: Vector3 = seat.origin + seat.basis.z.normalized() * 0.10
				_print(Print.SPLASH, below, _rng.randf() * TAU, Vector2(0.20, 0.18), 0.80, 14.0)


func _in_trees() -> void:
	var trees: Array[Array] = TreeWood.in_area(Rect2(_corner, Vector2.ONE * CELL))
	if trees.is_empty():
		return
	if _dice(nests):
		for i: int in 5:
			var tree: Array = trees[_rng.randi() % trees.size()]
			var kind: TreeWood.Kind = tree[1]
			if kind.forks.is_empty():
				continue
			var place := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.2)), (tree[0] as Transform3D) * kind.forks[_rng.randi() % kind.forks.size()])
			_put(&"stick_nest", place, 42.0)
			# Broken shells under the trees tell of the young ones.
			if Season.current == &"spring":
				var shell: Vector3 = sense.on_ground(place.origin.x + _rng.randfn() * 1.3, place.origin.z + _rng.randfn() * 1.3)
				if _is_free(shell, 0.3):
					_put(&"egg_shell", _lie(shell, _rng.randf() * TAU, 1.0), 7.0, Color.WHITE, 0.0, 1.0)
			break
	var leafy: Array[Array] = trees.filter(func(tree: Array) -> bool: return not (tree[1] as TreeWood.Kind).conifer)
	if _dice(woodpecker_trees) and not leafy.is_empty():
		var tree: Array = leafy[_rng.randi() % leafy.size()]
		var kind: TreeWood.Kind = tree[1]
		var place: Transform3D = tree[0]
		var first: int = _rng.randi() % maxi(kind.holes.size(), 1)
		for i: int in mini(kind.holes.size(), _rng.randi_range(1, 3)):
			var hole: Transform3D = kind.holes[(first + i) % kind.holes.size()]
			var out: Vector3 = (place.basis * hole.basis.y).normalized()
			var side: Vector3 = out.cross(Vector3.UP).normalized()
			_put(&"woodpecker_hole", Transform3D(Basis(side, out, side.cross(out)), place * hole.origin + out * 0.002), 26.0, Color.WHITE, 0.0, 1.0)
			if i == 0 and Season.current == &"spring":
				var foot: Vector3 = sense.on_ground(place.origin.x + out.x * 0.75, place.origin.z + out.z * 0.75)
				if _is_free(foot, 0.3):
					_put(&"wood_chips", _lie(foot, _rng.randf() * TAU, 1.0), 12.0)
	if _dice(feeding_places * Season.pick(0.7, 0.6, 1.4, 1.2)):
		for i: int in 5:
			var tree: Array = trees[_rng.randi() % trees.size()]
			if (tree[1] as TreeWood.Kind).conifer:
				var foot: Vector3 = (tree[0] as Transform3D).origin
				var angle: float = _rng.randf() * TAU
				foot = sense.on_ground(foot.x + sin(angle) * 0.85, foot.z + cos(angle) * 0.85)
				if _is_free(foot, 0.3):
					_put(&"gnawed_cones", _lie(foot, _rng.randf() * TAU, _rng.randf_range(0.9, 1.15)), 13.0)
				return
