class_name KitRoof
extends TownRoof
## Roof of a house of the kit: any overhang, straight and low under weights of
## stone, or steep with a kicked foot.

var look: KitLook


func _init(on: HouseBrush, with: KitLook, across: float, along: float) -> void:
	super(on, with, across, along)
	look = with
	# Every ridge hangs through a little, old ones more.
	_sag = minf(along * 0.024, 0.30) * on.rng.randf_range(0.7, 1.3) * lerpf(0.35, 1.9, with.age)
	if with.steepness < 0.34:
		# Low roofs run straight from ridge to eaves.
		_knee_high = rise * 0.22


func height_at(x: float) -> float:
	if look != null and look.steepness < 0.34:
		return rise * (1.0 - absf(x) / (span * 0.5))
	return super(x)


func draw(hips: Array[bool]) -> void:
	super(hips)
	for i: int in 2:
		if hips[i] and ends[i] > 0.1:
			_line_hip(i * 2.0 - 1.0, ends[i])


func draw_gable(out: float, shown: bool, hipped: bool, proud: float) -> void:
	brush.face_piece = 0.9
	super(out, shown, hipped, proud)
	brush.face_piece = 0.0


## Boards under the small slope at the end, or one sees the sky through the tip.
func _line_hip(out: float, reach: float) -> void:
	var x: float = _knee * 0.42
	var low: float = height_at(x) - THICK
	var foot: float = out * (long * 0.5 + reach)
	var wall: float = out * (long * 0.5 - 0.05)
	var tip := Vector3(0, rise - THICK - 0.03, out * (long * 0.5 + reach - x * 0.85))
	brush.gloom(0.6, 0.6, 0.0, 1.0)
	brush.face(brush.base, Vector3(-x, low, foot), Vector3(x, low, foot), tip, tip, Vector3(0, -1, -out), style.beam)
	for way: float in [-1.0, 1.0]:
		if reach < x * 0.85:
			# The slope runs on behind the wall: line it only as far as the wall.
			var edge := Vector3(way * x, low, foot)
			var end: Vector3 = edge.lerp(tip, (reach + 0.05) / (x * 0.85))
			brush.face(brush.base, edge, end, Vector3(way * x, low, wall), Vector3(way * x, low, wall), Vector3(-way, -1.5, 0), style.beam)
			continue
		brush.face(brush.base, Vector3(way * x, low, foot), tip, Vector3(0, rise - THICK - _sag * 0.6, wall), Vector3(way * x, low - _sag * 0.4, wall), Vector3(-way, -1.5, 0), style.beam)
	brush.gloom(0.0, 0.0, 0.0, 1.0)


## Poles and boulders hold the shingles down.
func draw_weights() -> void:
	for side: float in [-1.0, 1.0]:
		var foot: float = span * 0.5 + over[0] - 0.3
		for share: float in [0.30, 0.62, 0.95]:
			var x: float = foot * share
			var from: float = -long * 0.5 - ends[0] + 0.15
			var to: float = long * 0.5 + ends[1] - 0.15
			var parts: int = 4
			for i: int in parts:
				var a := Vector3(side * (x + brush.rng.randf_range(-0.04, 0.04)), height_at(x) + 0.10 - _sunk(lerpf(from, to, float(i) / parts)), lerpf(from, to, float(i) / parts))
				var b := Vector3(side * (x + brush.rng.randf_range(-0.04, 0.04)), height_at(x) + 0.10 - _sunk(lerpf(from, to, float(i + 1) / parts)), lerpf(from, to, float(i + 1) / parts))
				brush.base.stick(brush.at * a, brush.at * b, 0.065, 0.06, 6, brush.shade(BuildingParts.OLD_LOG, 0.1), true)
			var count: int = int((to - from) / 1.15)
			for i: int in count:
				var z: float = lerpf(from, to, (i + 0.5) / count) + brush.rng.randf_range(-0.3, 0.3)
				var size: float = brush.rng.randf_range(0.24, 0.42)
				var spot := Vector3(side * (x - 0.07 - size * 0.45), height_at(x - 0.07 - size * 0.45) + size * 0.26 - _sunk(z), z)
				StoneWork.boulder(brush.base, brush.at * Transform3D(Basis(Vector3.BACK, -side * atan2(rise, span * 0.5)) * Basis(Vector3.UP, brush.rng.randf() * TAU), spot), Vector3(size * 1.35, size * 0.72, size), brush.rng, StoneWork.tone(look.stone, brush.rng, 0.2))


func _sunk(z: float) -> float:
	var t: float = clampf(z / long + 0.5, 0.0, 1.0)
	return _sag * 0.6 * 4.0 * t * (1.0 - t)
