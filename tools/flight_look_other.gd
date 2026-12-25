extends Node
## Pictures of the other ways of a journey, one every `every` seconds: another
## year at the same spot, clouds to and from the practice world, mist at a border.

enum Way { YEAR, CLOUDS, BORDER }
@export var way: Way = Way.YEAR
@export var from: StringName = &"lucerne_1478"
@export var to_year: int = 1950
@export var to: StringName = &"ruetli_1291"
@export var every: float = 1.0
@export var limit: float = 140.0

const FOLDER: String = "res://.godot/flight/other/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER + file))
	get_tree().create_timer(limit).timeout.connect(get_tree().quit)
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(1478)
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	if way == Way.BORDER:
		OpenShape.choose(Vector2(612500, 200500))
	get_tree().change_scene_to_file(Journey.scene_of(&"open" if way == Way.BORDER else from))
	await get_tree().create_timer(2.5).timeout
	match way:
		Way.YEAR:
			Journey.change_year(to_year)
		Way.CLOUDS:
			Journey.travel(to)
		Way.BORDER:
			var player: Player = get_tree().get_first_node_in_group(&"player")
			var edge: float = TerrainShape.HALF - 20.0
			player.put_at(TerrainShape.shared().on_ground(Vector2(edge, 0), 0.1), -PI * 0.5)
			await get_tree().create_timer(0.3).timeout
			Journey.walk_on((TerrainShape.shared() as TrueShape).to_swiss(edge, 0.0))
	var began: int = Time.get_ticks_msec()
	var next: float = 0.0
	var number: int = 0
	var rest: float = 1.0
	while Journey.is_busy() or rest > 0.0:
		await RenderingServer.frame_post_draw
		var gone: float = (Time.get_ticks_msec() - began) / 1000.0
		if not Journey.is_busy():
			rest -= get_process_delta_time()
		if gone >= next:
			next = gone + every
			get_viewport().get_texture().get_image().save_jpg(FOLDER + "%03d.jpg" % number, 0.85)
			number += 1
	print("there after %.1f s by %s, %d pictures" % [(Time.get_ticks_msec() - began) / 1000.0, Journey.last_way, number])
	get_tree().quit()
