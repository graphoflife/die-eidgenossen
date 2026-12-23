extends Node3D
## Open tools/music_test_land.tscn and press F6, or run it with --headless. Asks
## real spots of the big map what an alphorn would hear there.

## Name, Swiss coordinates (LV03), should it answer?
const SPOTS: Array[Array] = [
	["shore of Lake Uri below the rocks", Vector2(687800, 202600), true],
	["under the north face of Pilatus", Vector2(662300, 204400), true],
	["flat fields near Sempach", Vector2(656200, 219500), false],
]
## The highest and steepest ground near a spot is no place to stand: search the flattest.
const SEARCH: float = 60.0

var _failures: int = 0


func _ready() -> void:
	for spot: Array in SPOTS:
		await _ask(spot)
	print("echo on the map: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _ask(spot: Array) -> void:
	OpenShape.choose(spot[1])
	TerrainShape.use(&"open")
	TerrainShape.forget()
	var shape: TrueShape = TerrainShape.shared()
	var at: Vector2 = shape.from_swiss(spot[1])
	var best: Vector2 = at
	for i: int in 40:
		var other: Vector2 = at + Vector2.from_angle(i * 2.4) * SEARCH * sqrt(i / 40.0)
		if shape.normal_at(other.x, other.y).y > shape.normal_at(best.x, best.y).y and not shape.is_wet(other.x, other.y, 0.3):
			best = other
	var finder := EchoFinder.new()
	finder.shape = shape
	finder.begin(shape.on_ground(best))
	var frames: int = 0
	var most: int = 0
	await get_tree().physics_frame
	while not finder.done:
		var began: int = Time.get_ticks_usec()
		finder.advance(get_world_3d().direct_space_state)
		most = maxi(most, Time.get_ticks_usec() - began)
		frames += 1
		await get_tree().physics_frame
	var heard: String = ", ".join(finder.echoes.map(func(e: Dictionary) -> String: return "%.0f m after %.2f s at %.0f dB" % [e.distance, e.delay, e.gain]))
	var good: bool = finder.echoes.is_empty() != bool(spot[2])
	_failures += 0 if good else 1
	print("%s  %s: %s   (%d frames, at most %.1f ms)" % ["ok  " if good else "FAIL", spot[0], heard if heard != "" else "silence", frames, most / 1000.0])
