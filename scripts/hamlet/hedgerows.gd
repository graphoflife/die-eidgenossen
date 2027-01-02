extends Node3D
## Hedges along the borders of fields: hazel, with a tree left standing here
## and there. Gaps where a way goes through and where cattle have broken out.

@export var gaps: float = 0.10
@export var tree_share: float = 0.05
## Free ground beside ways and houses, metres.
@export var beside_way: float = 1.6
@export var beside_house: float = 4.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	if shape.hamlet == null or shape.hamlet.mosaic == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1596
	var trees := PlantedTrees.new()
	var line := PackedVector2Array()
	for pair: Vector2i in shape.hamlet.mosaic.hedged:
		line.append_array(shape.hamlet.mosaic.border_line(pair))
	for at: Vector2 in line:
		at += Vector2(rng.randfn(0.0, 0.25), rng.randfn(0.0, 0.25))
		if rng.randf() < gaps or shape.trodden_distance(at.x, at.y) < beside_way or shape.building_distance(at.x, at.y) < beside_house \
				or shape.is_wet(at.x, at.y, 1.0) or shape.forest_at(at.x, at.y, shape.height_at(at.x, at.y)) > 0.5:
			continue
		trees.add(&"hedge", shape.on_ground(at), rng.randf_range(0.65, 1.15))
		if rng.randf() < tree_share:
			trees.add(&"cherry" if rng.randf() < 0.5 else &"pear", shape.on_ground(at), rng.randf_range(0.6, 0.95))
	add_child(trees)
	trees.grow()
