class_name MemoryWatch
extends Node
## Says every so many seconds what the game holds: the program as the system sees it (own memory, files, shared with the
## graphics chip), what the engine asked for, pictures and nets on the chip, objects; and every store in the scripts
## that lasts as long as the game, the large ones by name. Hang it into a test: add_child(MemoryWatch.new(20.0)).

## Stores with fewer entries than this are not named.
@export var names_from: int = 60

var _every: float
var _next: float = 0.0
## [script, name] of each static store that can grow.
var _stores: Array[Array] = []


func _init(every: float = 20.0) -> void:
	_every = every
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for about: Dictionary in ProjectSettings.get_global_class_list():
		if not String(about.path).begins_with("res://scripts/"):
			continue
		var script := load(about.path) as GDScript
		for line: String in script.source_code.split("\n"):
			if line.begins_with("static var "):
				_stores.append([script, line.trim_prefix("static var ").get_slice(":", 0).get_slice("=", 0).strip_edges()])


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now >= _next:
		_next = now + _every
		print("MEMORY %4.0f s: %s" % [now, line()])


func line() -> String:
	var system: Dictionary[String, float] = {}
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)
	while file != null and not file.eof_reached():
		var text: String = file.get_line()
		if text.begins_with("Rss") or text.begins_with("VmRSS") or text.begins_with("VmSwap"):
			system[text.get_slice(":", 0)] = text.to_int() / 1024.0
	var big: Array[String] = []
	for store: Array in _stores:
		var size: int = _size(store[0].get(store[1]))
		if size >= names_from:
			big.append("%s.%s %d" % [(store[0] as GDScript).resource_path.get_file().get_basename(), store[1], size])
	var heights: TrueHeights = TrueHeights.shared()
	return "whole %.0f MB (own %.0f, files %.0f, shared %.0f, swapped %.0f), engine %.0f, chip %.0f (pictures %.0f, nets %.0f); objects %d, nodes %d, orphans %d, resources %d; heights %d, measured %d\n        %s" % [
			system.get("VmRSS", 0.0), system.get("RssAnon", 0.0), system.get("RssFile", 0.0), system.get("RssShmem", 0.0), system.get("VmSwap", 0.0), OS.get_static_memory_usage() / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			heights._tiles.size() if heights != null else 0, heights._measured.size() if heights != null else 0, ", ".join(big)]


static func _size(of: Variant) -> int:
	if of is Dictionary or typeof(of) >= TYPE_ARRAY:
		return of.size()
	return 0
