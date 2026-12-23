class_name SunSeekers
extends LifeKind
## Wall lizards on warm stones and walls. They bask, dash a few steps, and are
## gone in a crack as soon as somebody comes close.

enum {BASK, DASH, HIDE}

@export var shyness: float = 1.8
@export var pace: float = 1.1


func find_place() -> Vector3:
	for i: int in 3:
		var ledge: Array = sense.ledge_near(somewhere(), 1.0, 0.12, 0.12, 1.0)
		if not ledge.is_empty():
			return ledge[0]
	return NOWHERE


func settle(animal: Animal, _number: int) -> void:
	animal.left = randf_range(2.0, 9.0)
	# Broadside to the sun.
	animal.yaw = randf() * TAU
	animal.goal = animal.at


## Another spot on the same stone.
func _next_spot(animal: Animal, least: float, most: float) -> Vector3:
	for i: int in 6:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(least, most)
		var level: bool = true
		for share: float in [0.35, 0.7, 1.0, 1.15]:
			var top: Dictionary = sense.hit(animal.at + way * share + Vector3.UP * 0.15, animal.at + way * share - Vector3.UP * 0.06)
			level = level and not top.is_empty() and top.normal.y > 0.9 and absf(top.position.y - animal.at.y) < 0.03
		if level:
			return animal.at + way
	return NOWHERE


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	match animal.state:
		BASK:
			animal.going = move_toward(animal.going, 0.0, delta * 10.0)
			animal.sink = animal.ease_to(animal.sink, 0.0035 * animal.size, 5.0, delta)
			animal.nod = animal.ease_to(animal.nod, -0.25 if sin(animal.clock * 0.7) > 0.2 else 0.0, 9.0, delta)
			if randf() < delta * 0.6:
				animal.look = randf_range(-0.8, 0.8)
			if sense.danger(animal.at, shyness) or animal.leaving:
				animal.state = HIDE
				animal.left = 0.45
				var away: Vector3 = _next_spot(animal, 0.12, 0.35)
				animal.goal = away if away != NOWHERE else animal.at
			elif animal.left <= 0.0:
				animal.left = randf_range(3.0, 14.0)
				var next: Vector3 = _next_spot(animal, 0.06, 0.45)
				if next != NOWHERE:
					animal.goal = next
					animal.state = DASH
		DASH, HIDE:
			animal.look = 0.0
			animal.sink = 0.0
			animal.going = move_toward(animal.going, 2.0, delta * 20.0)
			var way: Vector3 = animal.goal - animal.at
			animal.face(way, 16.0, delta)
			var metres: float = minf(pace * delta, way.length())
			animal.at += way.normalized() * metres
			animal.stride(metres, measure(animal, &"stride_run", 0.09))
			if animal.state == HIDE and animal.left < 0.15:
				animal.shown = maxf(animal.shown - delta * 8.0, 0.0)
				animal.gone = animal.shown <= 0.0
			elif way.length() < 0.005 and animal.state == DASH:
				animal.state = BASK
	animal.turn = animal.ease_to(animal.turn, animal.look, 16.0, delta)
