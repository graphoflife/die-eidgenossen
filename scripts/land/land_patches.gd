class_name LandPatches
extends RefCounted
## Relief, lakes and ground cover that were different in some years: rockslides,
## sunken lakes, earthworks, cleared woods. The measured heights are today's; a
## patch puts other ones over them. One small file per patch in data/land/patches/:
##
##   name, from, to   from and to as in Regions
##   picture          png beside the file: red + 256 x green = height in 0.25 m
##                    above the sea, blue 255 = lake, 0 = land, 128 = as today.
##                    Needs the import type "Image", like data/land/middle.png.
##   cover            grey png beside the file, also of type "Image": what grows
##                    there: 0 = bare rock and earth, 64 = cleared, no trees,
##                    128 = by rule, 255 = closed wood. Only over "middle".
##                    A patch has a picture, a cover, or both of the same size.
##   over             "middle" (every 25 m) or "wide" (every 100 m)
##   corner           Swiss coordinates of its north-western point; must be a
##                    point of the net it lies over
##   source           where the shape comes from, or "guessed"

const FOLDER: String = "res://data/land/patches/"


static func valid() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".json"):
			var patch: Dictionary = (load(FOLDER + file) as JSON).data
			if WorldTime.holds(patch):
				found.append(patch)
	return found


## Writes a patch into heights (two bytes each) and lake marks (one byte each)
## of a picture that is `across` values wide.
static func lay(patch: Dictionary, heights: PackedByteArray, lakes: PackedByteArray, across: int, corner: Vector2, step: float) -> void:
	var picture: Image = load(FOLDER + String(patch.picture))
	var bytes: PackedByteArray = picture.get_data()
	@warning_ignore("integer_division")
	var depth: int = bytes.size() / (picture.get_width() * picture.get_height())
	var column: int = roundi((float(patch.corner[0]) - corner.x) / step)
	var row: int = roundi((corner.y - float(patch.corner[1])) / step)
	for y: int in picture.get_height():
		for x: int in picture.get_width():
			var from: int = (y * picture.get_width() + x) * depth
			if bytes[from + 2] == 128:
				continue
			var to: int = (row + y) * across + column + x
			heights[to * 2] = bytes[from]
			heights[to * 2 + 1] = bytes[from + 1]
			lakes[to] = bytes[from + 2]


## The same for what grows there: writes into a picture of one byte each.
static func lay_cover(patch: Dictionary, cover: PackedByteArray, across: int, corner: Vector2, step: float) -> void:
	var picture: Image = (load(FOLDER + String(patch.cover)) as Image).duplicate()
	picture.convert(Image.FORMAT_R8)
	var bytes: PackedByteArray = picture.get_data()
	var wide: int = picture.get_width()
	var column: int = roundi((float(patch.corner[0]) - corner.x) / step)
	var row: int = roundi((corner.y - float(patch.corner[1])) / step)
	for y: int in picture.get_height():
		for x: int in wide:
			if bytes[y * wide + x] != SwissLand.BY_RULE:
				cover[(row + y) * across + column + x] = bytes[y * wide + x]
