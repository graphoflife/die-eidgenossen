class_name TreeChoice
extends RefCounted
## Which tree grows on a spot: the kinds of data/plants.json by height and place, and each more often
## in its own parts of the wood. Used by forest.gd and TreeSpots.

## Each kind gathers in its own parts of the wood: least and most compared with the average.
const GATHERING := Vector2(0.15, 2.0)
## The same in the stands of a wood.
const STAND_GATHERING := Vector2(0.05, 2.8)

var shape: TerrainShape
var rng: RandomNumberGenerator
var stands: ForestStands
var trees: Array[PlantBook.Species]
## Added to every spot before the patterns are asked: with TrueShape.pattern_zero() they are fixed
## to the country, whatever zero a place has.
var off := Vector3.ZERO

var _noise: Image = NoiseTextures.soft_image()


func _init(land: TerrainShape, dice: RandomNumberGenerator, of: ForestStands, species: Array[PlantBook.Species]) -> void:
	shape = land
	rng = dice
	stands = of
	trees = species


## Which tree by height and place. Empty = none can live here.
func kind_of(at: Vector3, forest: float, shore: bool, by_house: bool) -> String:
	if by_house:
		var dice: float = rng.randf()
		return "cherry" if dice < 0.42 else ("apple" if dice < 0.78 else "pear")
	var sea: float = shape.sea_height(at.y)
	if shore:
		return pick(at, sea, PlantBook.SHORE, true)
	var open: int = PlantBook.EDGE | PlantBook.MEADOW | PlantBook.PASTURE
	var kind: String = ""
	if rng.randf() < shape.leaf_wood_at(at.x, at.z, at.y) * (1.0 if forest > 0.3 else 1.5):
		kind = pick(at, sea, PlantBook.LEAF_FOREST if forest > 0.5 else open, true)
	if kind == "":
		kind = pick(at, sea, PlantBook.NEEDLE_FOREST, false)
	# In the dark of the wood the lower boughs have died.
	return "forest_spruce" if kind == "spruce" and forest > 0.75 and rng.randf() < 0.85 else kind


## Which tree stands in a wood here: the same table, but whole stands together.
func kind_of_stand(at: Vector3, forest: float, usual: String) -> String:
	var sea: float = shape.sea_height(at.y)
	var kind: String = ""
	if stands.is_leafy(at + off, shape.leaf_wood_at(at.x, at.z, at.y)):
		kind = pick(at, sea, PlantBook.LEAF_FOREST, true, stands.dice.randf())
	if kind == "":
		kind = pick(at, sea, PlantBook.NEEDLE_FOREST, false, stands.dice.randf())
	if kind == "":
		return usual
	return "forest_spruce" if kind == "spruce" and forest > 0.75 and stands.dice.randf() < 0.85 else kind


## dice: 0 to 1 for a tree in a stand; below 0 = roll here. That first choice also
## decides how the dice roll on: keep it as it is, or every tree moves.
func pick(at: Vector3, sea: float, places: int, leafy: bool, dice: float = -1.0) -> String:
	var shares := PackedFloat32Array()
	var sum: float = 0.0
	var inner: bool = shape.is_inner_alps(at.x, at.z)
	var stand: bool = dice >= 0.0
	var gathering: Vector2 = STAND_GATHERING if stand else GATHERING
	for i: int in trees.size():
		var tree: PlantBook.Species = trees[i]
		var share: float = 0.0
		if tree.places & places and TreeKinds.is_leafy(tree.id) == leafy and (inner or not tree.inner_alps):
			var here: float = _noise.get_pixel(posmod(int((at.x + off.x) * 0.9 + i * 71.0), NoiseTextures.SIZE), posmod(int((at.z + off.z) * 0.9 + i * 37.0), NoiseTextures.SIZE)).r
			share = tree.common * tree.at_height(sea) * lerpf(gathering.x, gathering.y, smoothstep(0.42, 0.60, here))
			if stand and tree.id == "fir":
				share *= stands.firs(_normal(at))
		shares.append(share)
		sum += share
	if sum <= 0.0:
		return ""
	dice = (dice if dice >= 0.0 else rng.randf()) * sum
	for i: int in shares.size():
		dice -= shares[i]
		if dice < 0.0 and shares[i] > 0.0:
			return trees[i].id
	return ""


func _normal(at: Vector3) -> Vector3:
	return shape.normal_at(at.x, at.z)
