class_name FlightPath
extends RefCounted
## A curved way through the air from one place to another that touches
## neither ground nor walls. Checked once before the bird takes off.

const PIECES: int = 14
## Free room a bird needs above its feet, metres.
const BODY: float = 0.35
## Free room to both sides on the way, so that nobody grazes a trail mark or a
## wayside cross, metres.
const ASIDE: float = 0.25

var length: float = 1.0
var done: float = 0.0
var _a: Vector3
var _b: Vector3
var _c: Vector3
var _d: Vector3


## high: how far the curve rises above the straight line. Null = no free way.
static func find(sense: Surroundings, start: Vector3, end: Vector3, high: float) -> FlightPath:
	for attempt: int in 3:
		var path := FlightPath.new()
		path._shape(start, end, high * (1.0 + attempt * 0.9))
		if path._is_free(sense):
			return path
	return null


## Up and away over everything. Null = no free way: the bird has to wait.
static func into_the_sky(sense: Surroundings, start: Vector3, away: Vector3) -> FlightPath:
	var path := FlightPath.new()
	for attempt: int in 7:
		var out: Vector3 = Vector3(away.x, 0, away.z).normalized().rotated(Vector3.UP, attempt * 0.9)
		var end: Vector3 = start + out * 95.0
		end.y = maxf(sense.shape.compute_height(end.x, end.z), start.y) + 42.0
		path._shape(start, end, 7.0)
		if path._is_free(sense):
			return path
	# Between houses or stalls: climb steeply first.
	for attempt: int in 8:
		var up: Vector3 = Vector3(away.x, 0, away.z).normalized().rotated(Vector3.UP, attempt * PI / 4.0)
		path._shape(start, start + up * 30.0 + Vector3.UP * 60.0, 40.0)
		if path._is_free(sense):
			return path
	# In a narrow yard: almost straight up.
	for attempt: int in 6:
		var up: Vector3 = Vector3(away.x, 0, away.z).normalized().rotated(Vector3.UP, attempt * PI / 3.0)
		path._shape(start, start + up * 5.0 + Vector3.UP * 60.0, 12.0)
		if path._is_free(sense):
			return path
	return null


func _shape(start: Vector3, end: Vector3, high: float) -> void:
	_a = start
	_d = end
	_b = start.lerp(end, 0.22) + Vector3.UP * high
	_c = start.lerp(end, 0.78) + Vector3.UP * high * 0.8
	length = 0.0
	for i: int in PIECES:
		length += at((i + 1.0) / PIECES).distance_to(at(float(i) / PIECES))


func _is_free(sense: Surroundings) -> bool:
	# Pieces of at most a metre and a half, so that no corner is cut.
	var pieces: int = maxi(PIECES, ceili(length / 1.5))
	var before: Vector3 = _a
	for i: int in range(1, pieces + 1):
		var next: Vector3 = at(float(i) / pieces)
		if i < pieces - 1 and i > 1 and next.y < maxf(sense.shape.height_at(next.x, next.z), sense.water_level(next.x, next.z)) + 0.4:
			return false
		if not sense.is_open(before + Vector3.UP * 0.2, next + Vector3.UP * 0.2) or not sense.is_open(before + Vector3.UP * BODY, next + Vector3.UP * BODY):
			return false
		if i > 1 and i < pieces and not sense.is_way_open(before, next, ASIDE, 0.2, 0.2):
			return false
		before = next
	return true


func at(share: float) -> Vector3:
	return _a.bezier_interpolate(_b, _c, _d, share)


func direction() -> Vector3:
	return _a.bezier_derivative(_b, _c, _d, clampf(done, 0.01, 0.99)).normalized()


## Is the very next stretch free? Something may have come into the way since.
func is_next_open(sense: Surroundings, metres: float) -> bool:
	var pace: float = maxf(_a.bezier_derivative(_b, _c, _d, done).length(), 0.5)
	var up: Vector3 = Vector3.UP * 0.2
	return sense.is_open(at(done) + up, at(minf(done + metres / pace, 1.0)) + up)


## Returns the new position.
func advance(metres: float) -> Vector3:
	var pace: float = maxf(_a.bezier_derivative(_b, _c, _d, done).length(), 0.5)
	done = minf(done + metres / pace, 1.0)
	return at(done)
