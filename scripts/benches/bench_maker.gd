class_name BenchMaker
extends RefCounted
## The benches of the kit. A style is a row of boards and what carries them:
##   alp      three boards and a back of two on four posts (Märis)
##   planks   two thick planks and a back of one on two blocks of wood
##   logs     half logs, wide feet against the snow, a back of one half log

const COLORS: Dictionary[String, Color] = {"larch": TodayProps.LARCH, "grey": TodayProps.GREY_WOOD, "honey": Color(0.330, 0.215, 0.105, 0.0)}


static func build(site: SiteSketch, foot: Vector3, out: Vector2, seat: Dictionary) -> void:
	var style: String = seat.get("style", "alp")
	if style == "alp":
		TodayProps.bench(site, foot, out)
		return
	var wide: float = width_of(seat)
	var wood: Color = COLORS[seat.get("color", "grey")]
	var turn := Basis(Vector3.UP, atan2(out.x, out.y))
	var high: float = TodayProps.BENCH_HIGH
	var rough: float = 0.012 if style == "logs" else 0.004
	var put := func(at: Vector3, size: Vector3, color: Color, tilt: float) -> void:
		site.base.hewn(foot - site.origin + turn * at, size, site.shade(color, 0.12), turn * Basis(Vector3.RIGHT, tilt), MeshSketch.ALL_FACES, site.rng, rough, 0.7)
	var thick: float = 0.10 if style == "logs" else 0.065
	for row: int in 2:
		put.call(Vector3(0, high - thick * 0.5 - row * 0.004, 0.10 - row * 0.212), Vector3(wide, thick, 0.200), wood, 0.03)
	put.call(Vector3(0, 0.79, -0.285), Vector3(wide, 0.21 if style == "logs" else 0.18, thick * 0.8), wood, -0.22)
	for side: float in [-0.36, 0.36]:
		var x: float = wide * side
		if style == "logs":
			put.call(Vector3(x, 0.17, -0.02), Vector3(0.26, 0.42, 0.40), wood * Color(0.85, 0.85, 0.85, 1.0), 0.0)
			put.call(Vector3(x, 0.00, 0.00), Vector3(0.34, 0.16, 0.72), wood * Color(0.75, 0.75, 0.75, 1.0), 0.0)
		else:
			put.call(Vector3(x, 0.19, -0.02), Vector3(0.20, 0.44, 0.36), wood * Color(0.85, 0.85, 0.85, 1.0), 0.0)
		put.call(Vector3(x, 0.58, -0.255), Vector3(0.10, 0.62, 0.07), wood, -0.20)
	site.solid(foot + Vector3.UP * 0.22, Vector3(wide, 0.48, 0.40), turn)
	site.solid(foot + turn * Vector3(0, 0.72, -0.30), Vector3(wide, 0.36, 0.08), turn)


static func width_of(seat: Dictionary) -> float:
	return seat.get("wide", TodayProps.BENCH_WIDE)
