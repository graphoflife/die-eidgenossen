class_name CourseRibbon
extends PisteRibbon
## The groomed snow of a whole SkiCourse, in pieces that all cores make together.
## As wide as the course says, with blue lines along both sides.

## Length of a piece, metres.
const PIECE: float = 160.0
## The groomed snow goes on so far beyond start and finish.
const BEYOND: float = 16.0
## The blue line lies so far inside the edge.
const LINE_INSIDE: float = 1.2


static func all_of(course: SkiCourse) -> Array[CourseRibbon]:
	var count: int = ceili((course.long + BEYOND * 2.0) / PIECE)
	var ribbons: Array[CourseRibbon] = []
	for i: int in count:
		ribbons.append(CourseRibbon.new())
	var make: Callable = func(i: int) -> void:
		var from: float = i * PIECE - BEYOND
		ribbons[i]._make(course, from, minf(from + PIECE, course.long + BEYOND))
	Ahead.wait_for_group(Ahead.add_group(make, count))
	for ribbon: CourseRibbon in ribbons:
		ribbon.finish()
	return ribbons


func _make(course: SkiCourse, from: float, to: float) -> void:
	_begin()
	var widest: float = 0.0
	for k: int in 9:
		widest = maxf(widest, course.half_at(lerpf(from, to, k / 8.0)))
	var rows: int = ceili((to - from) / ALONG)
	var columns: int = ceili((widest + 2.0) * 2.0 / ACROSS)
	for i: int in rows + 1:
		var down: float = lerpf(from, to, float(i) / rows)
		var at: Vector2 = course.middle(down)
		var ahead: Vector2 = course.ahead_at(down)
		var right := Vector2(-ahead.y, ahead.x)
		var half: float = course.half_at(down) + 2.0
		var color: Color = _color_at(course, down)
		var ends: float = smoothstep(-BEYOND, -BEYOND + 4.0, down) * smoothstep(course.long + BEYOND, course.long, down)
		for k: int in columns + 1:
			var x: float = lerpf(-half, half, float(k) / columns)
			color.a = smoothstep(0.0, RIM, half - absf(x)) * ends
			_point(at + right * x, Vector2(x, down), color, 0.0)
	_weave(0, rows, columns)
	_count += (rows + 1) * (columns + 1)
	for side: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for i: int in ceili((to - from) / 3.0) + 1:
			var down: float = minf(from + i * 3.0, to)
			var ahead: Vector2 = course.ahead_at(down)
			line.append(course.middle(down) + Vector2(-ahead.y, ahead.x) * side * (course.half_at(down) - LINE_INSIDE))
		dye(line, 0.40)
	for mark: Dictionary in course.card.get("marks", []):
		if not mark.get("edge", false):
			continue
		# Two lines warn before an edge.
		for before: float in [14.0, 9.0]:
			var down: float = course.marks[StringName(mark.id)] - before
			if down > from and down <= to:
				_across(course, down)


func _across(course: SkiCourse, down: float) -> void:
	var ahead: Vector2 = course.ahead_at(down)
	var right: Vector2 = Vector2(-ahead.y, ahead.x) * (course.half_at(down) - LINE_INSIDE)
	dye(PackedVector2Array([course.middle(down) - right, course.middle(down) + right]), 0.30)


## Ice, soft snow, ruts: softened along the way.
func _color_at(course: SkiCourse, down: float) -> Color:
	var c := Color(0, 0, 0, 1)
	for off: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		var at: Vector2 = course.middle(down + off)
		match course.snow(at.x, at.y):
			SkiSnow.Kind.ICE:
				c.r += 0.2
			SkiSnow.Kind.SOFT, SkiSnow.Kind.DEEP, SkiSnow.Kind.WET:
				c.g += 0.2
			SkiSnow.Kind.RUTS:
				c.b += 0.2
	return c
