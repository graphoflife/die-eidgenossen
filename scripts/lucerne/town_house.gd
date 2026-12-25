class_name TownHouse
extends RefCounted
## Draws one house of the town: puts ground floor, upper floors and roof
## together in the style of the house. Holds no nodes, so it can work on any
## thread.

## Depth of the walk under an arcade; the collision leaves the same room.
const ARCADE_DEPTH: float = 2.3
const COVERED := LucernePlan.Side.COVERED
const SHOWN := LucernePlan.Side.SHOWN

var _brush := HouseBrush.new()
var _style: HouseStyle
## Where snow can lie; may stay empty.
var snow: MeshSketch
## The same house from afar, see house_brush.gd; may stay empty.
var far: MeshSketch
## Known after draw().
var ridge: Transform3D
var wall_top: float


## foot: middle of the house at street level. Returns the mouth of the chimney.
func draw(base: MeshSketch, near: MeshSketch, fine: MeshSketch, green: MeshSketch, house: Dictionary, foot: Vector3) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = house.seed
	_brush.base = base
	_brush.near = near
	_brush.fine = fine
	_brush.green = green
	_brush.far = far
	_brush.rng = rng
	_style = HouseStyle.from(house, rng)
	var sides: Array[int] = house.sides
	var w: float = house.size.x
	var d: float = house.size.y
	# Old houses lean a little, each its own way.
	var lean := Basis(Vector3.RIGHT, Vector3(rng.randf_range(-0.016, 0.016), 1.0, rng.randf_range(-0.004, 0.018)), Vector3.BACK)
	_brush.at = Transform3D(Basis(Vector3.UP, house.facing) * lean, foot)
	var luck: float = rng.randf()
	for sketch: MeshSketch in [base, near, fine] if far == null else [base, near, fine, far]:
		sketch.begin_house(foot.y, luck, true)
	var upper: int = int(house.floors) - 1
	var jetty: float = _style.jetty
	# Floors and their fronts: x = height, y = how far the front stands out.
	var y: float = _style.ground_high
	var front: float = d * 0.5
	_ground(house, w, d, jetty if upper > 0 else 0.0)
	var top: float = y + upper * _style.floor_high
	var gallery: bool = _style.gallery and upper > 0
	for number: int in upper:
		var last: bool = number == upper - 1
		var below: float = front
		if not (gallery and last):
			front += jetty * (1.0 if number == 0 else 0.7)
		var facade := TownFacade.new(_wall(0, w, d), _style, w, true)
		facade.draw_floor(y, front, below, last, _style.oriel and number == 0)
		if gallery and last:
			facade.draw_gallery(y, front, top)
		_other_walls(sides, y, w, d, front, last)
		y += _style.floor_high
	wall_top = y
	return _roof(house, y, w, d, front, gallery)


## Coordinates of one side (front, back, left, right); z = 0 in the middle.
func _wall(side: int, _w: float, _d: float) -> HouseBrush:
	var turn: float = [0.0, PI, -PI * 0.5, PI * 0.5][side]
	return _brush.seen_from(Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO))


func _ground(house: Dictionary, w: float, d: float, lean: float) -> void:
	var narrow: bool = _style.ground_high < 2.95
	var sides: Array[int] = house.sides
	# Ground at the corners: front left, front right, back right, back left.
	var ground: PackedFloat32Array = house.ground
	if house.arcade:
		TownGroundFloor.new(_wall(0, w, d), _style, w).draw_arcade(d * 0.5, ARCADE_DEPTH)
		TownGroundFloor.new(_wall(0, w, d), _style, w).draw_front(d * 0.5 - ARCADE_DEPTH, 0.6, true)
	else:
		var front := TownGroundFloor.new(_wall(0, w, d), _style, w)
		front.ground = Vector2(ground[0], ground[1])
		front.draw_front(d * 0.5, lean, narrow)
	for side: int in range(1, 4):
		var wide: float = w if side == 1 else d
		var out: float = (d if side == 1 else w) * 0.5
		if house.arcade and side > 1:
			_open_side(side, w, d, out)
			continue
		var floor_wall := TownGroundFloor.new(_wall(side, w, d), _style, wide)
		floor_wall.ground = [Vector2.ZERO, Vector2(ground[2], ground[3]), Vector2(ground[3], ground[0]), Vector2(ground[1], ground[2])][side]
		floor_wall.beside = true
		match sides[side]:
			COVERED:
				_brush.gloom(0.3, 0.5, 0.0, 3.0)
				_wall(side, w, d).sheet(-wide * 0.5, -2.6, wide * 0.5, _style.ground_high, out, _style.ground)
			SHOWN:
				floor_wall.draw_front(out, 0.0, true)
			_:
				floor_wall.draw_plain(out)


## Beside an arcade the wall ends at the shop fronts: one walks on under the next
## house. A beam carries the floor above. The collision is open here too.
func _open_side(side: int, w: float, d: float, out: float) -> void:
	const BEAM_LOW: float = 2.42
	# The street lies to the right on the left side, and the other way round.
	var way: float = 1.0 if side == 2 else -1.0
	var back: float = -way * d * 0.5
	var shops: float = way * (d * 0.5 - ARCADE_DEPTH)
	var wall: HouseBrush = _wall(side, w, d)
	wall.gloom(0.1, 0.3, 0.0, 3.0)
	wall.sheet(minf(back, shops), -2.6, maxf(back, shops), _style.ground_high, out, _style.ground)
	wall.slab(Vector3(shops + way * ARCADE_DEPTH * 0.5, (BEAM_LOW + _style.ground_high) * 0.5, out - 0.12), Vector3(ARCADE_DEPTH, _style.ground_high - BEAM_LOW, 0.24), _style.beam)


## Back and sides of an upper floor. The front leans out, so the sides grow.
func _other_walls(sides: Array[int], y: float, w: float, d: float, front: float, last: bool) -> void:
	var deep: float = d * 0.5 + front
	var shift: float = (front - d * 0.5) * 0.5
	for side: int in range(1, 4):
		var wide: float = w if side == 1 else deep
		var out: float = (d if side == 1 else w) * 0.5
		var wall: HouseBrush = _wall(side, w, d)
		if side == 2:
			wall = wall.seen_from(Transform3D(Basis.IDENTITY, Vector3(shift, 0, 0)))
		elif side == 3:
			wall = wall.seen_from(Transform3D(Basis.IDENTITY, Vector3(-shift, 0, 0)))
		if sides[side] == COVERED:
			wall.gloom(0.35, 0.2, y, y + _style.floor_high)
			wall.sheet(-wide * 0.5, y, wide * 0.5, y + _style.floor_high, out, _style.boards if _style.build == HouseStyle.Build.BOARDS else _style.wall)
		else:
			TownFacade.new(wall, _style, wide, sides[side] == SHOWN).draw_floor(y, out, out, last, false)


func _roof(house: Dictionary, y: float, w: float, d: float, front: float, gallery: bool) -> Vector3:
	var sides: Array[int] = house.sides
	var deep: float = d * 0.5 + front
	var middle := Vector3(0, y, (front - d * 0.5) * 0.5)
	var roof: TownRoof
	if _style.gable_to_street:
		roof = TownRoof.new(_brush.seen_from(Transform3D(Basis.IDENTITY, middle)), _style, w, deep)
		roof.snow = snow
		roof.over = [0.12 if sides[2] == COVERED else 0.8, 0.12 if sides[3] == COVERED else 0.8]
		roof.ends = [0.15, 1.05 if gallery else (-0.1 if _style.stepped else 0.62)]
		roof.draw([false, _style.hipped])
		roof.draw_gable(-1.0, false, false, 0.0)
		roof.draw_gable(1.0, true, _style.hipped, roof.ends[1])
	else:
		roof = TownRoof.new(_brush.seen_from(Transform3D(Basis(Vector3.UP, PI * 0.5), middle)), _style, deep, w)
		# The ridge runs along the street: +z of the roof is the right side.
		roof.snow = snow
		roof.over = [1.25 if gallery else 0.95, 0.8]
		roof.ends = [0.05 if sides[2] == COVERED else 0.5, 0.05 if sides[3] == COVERED else 0.5]
		var hips: Array[bool] = [_style.hipped and sides[2] != COVERED, _style.hipped and sides[3] != COVERED]
		roof.draw(hips)
		roof.draw_gable(-1.0, sides[2] == SHOWN, hips[0], roof.ends[0])
		roof.draw_gable(1.0, sides[3] == SHOWN, hips[1], roof.ends[1])
		if _brush.chance(0.7):
			roof.draw_dormers(0, 1 if _style.hoist else maxi(int(w / 3.0), 1))
	ridge = roof.ridge_seat()
	return roof.draw_chimneys(2 if w > 8.2 else 1)
