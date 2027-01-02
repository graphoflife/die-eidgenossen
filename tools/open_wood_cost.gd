extends "res://tools/platform_look.gd"
## Open tools/open_wood_cost.tscn and press F6 (needs a window): what a picture in the densest wood of
## the open land costs, part by part. Finds the wood itself. Million cycles of the chip: divided by 1.95 they are ms at its full clock.

## Swiss coordinates around which the densest wood is looked for, and how far.
@export var near := Vector2(647000, 200000)
@export var within: float = 4000.0


func _ready() -> void:
	OpenShape.choose(_densest())
	super()


## The square with the most wood in the middle and around it, by the map of the country.
func _densest() -> Vector2:
	var best := near
	var most: float = -1.0
	var step: float = OpenShape.GRID
	var count: int = int(within / step)
	for row: int in range(-count, count + 1):
		for column: int in range(-count, count + 1):
			var at: Vector2 = ((near + Vector2(column, row) * step) / step).round() * step
			var sum: float = 0.0
			for i: int in 49:
				var here: Vector2 = at + Vector2(i % 7 - 3, floori(i / 7.0) - 3) * 60.0
				sum += CoverMap.share_at(here.x, here.y, CoverMap.Kind.WOOD) if CoverMap.has(here.x, here.y) else 0.0
			if sum > most:
				most = sum
				best = at
	print("WOOD at %s, %.0f %% covered" % [best, most / 49.0 * 100.0])
	return best


func _costs(tree: SceneTree, screen: RID, id: String) -> void:
	print("LOAD %s" % FileAccess.open("/proc/loadavg", FileAccess.READ).get_line())
	await super(tree, screen, id)
	var woods: Node = Journey.stream.land.woods
	if is_instance_valid(woods):
		await _compare(tree, screen, id, "woods outside the place", func(on: bool) -> void: (woods as Node3D).visible = on)
	var own: StringName = level
	for other: StringName in Quality.LEVELS:
		if other != own:
			await _compare(tree, screen, id, "%s instead of %s" % [other, own], func(on: bool) -> void: Quality.use(own if on else other))
	print("LOAD %s" % FileAccess.open("/proc/loadavg", FileAccess.READ).get_line())


func _compare(tree: SceneTree, screen: RID, id: String, what: String, turn: Callable) -> void:
	var with := PackedFloat32Array()
	var without := PackedFloat32Array()
	for i: int in rounds:
		await _collect(tree, screen, with)
		turn.call(false)
		await _collect(tree, screen, without)
		turn.call(true)
	print("COST %s, %s: %.2f of %.1f M cycles" % [id, what, _middle(with) - _middle(without), _middle(with)])
