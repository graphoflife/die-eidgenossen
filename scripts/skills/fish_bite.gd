class_name FishBite
extends RefCounted
## The bite as the float shows it. Each kind has its own play; whoever knows
## it strikes in the right moment. Pure numbers, no nodes.

## Seconds of the whole play, and the window in which a strike sits.
var from: float = 0.0
var until: float = 1.2
var kind: FishKind

var _warnings: Array[float] = []
var _side: float = 1.0


func _init(what: FishKind, rng: RandomNumberGenerator) -> void:
	kind = what
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	match kind.bite:
		FishKind.Bite.YANK:
			from = rng.randf_range(0.1, 0.5)
			until = from + 1.05
		FishKind.Bite.DIPS:
			var beat: float = rng.randf_range(0.42, 0.62)
			for i: int in rng.randi_range(2, 4):
				_warnings.append(0.1 + i * beat)
			from = 0.1 + _warnings.size() * beat + 0.15
			until = from + 1.2
		FishKind.Bite.WANDER:
			from = rng.randf_range(2.0, 3.2)
			until = from + 1.5
		FishKind.Bite.LIFT:
			from = rng.randf_range(1.6, 2.8)
			until = from + 1.6
		FishKind.Bite.TREMBLE:
			_warnings = [0.1, 0.38]
			from = rng.randf_range(0.9, 1.3)
			until = from + 1.15
		FishKind.Bite.RATTLE:
			from = rng.randf_range(0.7, 1.2)
			until = from + 1.3
		FishKind.Bite.SINK:
			from = rng.randf_range(1.2, 1.8)
			until = from + 2.2


func over(t: float) -> bool:
	return t > until


func sits(t: float) -> bool:
	return t >= from - 0.05 and t <= until


## How well the hook sits, 1 = in the middle of the window.
func firmness(t: float) -> float:
	return clampf(1.0 - 0.45 * absf(t - lerpf(from, until, 0.4)) / (until - from) * 1.6, 0.55, 1.0)


## Metres the float is under (above 0) or lifted (below 0).
func dip(t: float) -> float:
	var taken: float = smoothstep(0.0, 0.22, t - from)
	match kind.bite:
		FishKind.Bite.YANK:
			return 0.30 * taken
		FishKind.Bite.DIPS:
			return _nods(t, 0.075, 0.24) + 0.26 * taken
		FishKind.Bite.WANDER:
			return 0.012 * sin(t * 5.0) + 0.28 * smoothstep(0.0, 0.7, t - from)
		FishKind.Bite.LIFT:
			return -0.055 * smoothstep(0.0, 0.5, t - from) + 0.010 * sin(t * 31.0) * (1.0 - taken)
		FishKind.Bite.TREMBLE:
			return _nods(t, 0.028, 0.14) + 0.085 * smoothstep(0.0, 0.4, t - from)
		FishKind.Bite.RATTLE:
			return 0.030 * absf(sin(t * 26.0)) * (1.0 - taken) + 0.28 * taken
		_:
			return 0.24 * smoothstep(from - 0.9, from + 0.9, t)


## Metres the float is carried sideways.
func drift(t: float) -> float:
	match kind.bite:
		FishKind.Bite.WANDER:
			return _side * 0.42 * smoothstep(0.2, from + 0.6, t)
		FishKind.Bite.LIFT:
			return _side * 0.30 * smoothstep(from + 0.3, until, t)
		FishKind.Bite.DIPS, FishKind.Bite.RATTLE:
			return _side * 0.14 * smoothstep(from, until, t)
	return 0.0


## 0 = upright, 1 = lies flat on the water.
func lies(t: float) -> float:
	return smoothstep(from, from + 0.5, t) if kind.bite == FishKind.Bite.LIFT else 0.0


## True in the frame in which something plucks at it, for ring and sound.
func plucks(before: float, now: float) -> bool:
	for at: float in _warnings:
		if before < at and now >= at:
			return true
	return before < from and now >= from


func _nods(t: float, deep: float, long: float) -> float:
	var sum: float = 0.0
	for at: float in _warnings:
		var share: float = (t - at) / long
		if share > 0.0 and share < 1.0:
			sum += deep * sin(PI * share)
	return sum
