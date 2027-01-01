extends "res://tools/body_look.gd"
## Open tools/outfits_look.tscn and press F6. Every outfit one can wear, and every kind of
## person in town, 1478 and about 1890, and the ski clothes: from the front, walking from the side, from behind,
## and with one arm up. One sheet for each group into .godot/body/outfits_*.png.

## Same people every time.
@export var dice: int = 7
@export var in_a_row: int = 4
## Only the outfits of this time on the sheets of men and women; empty = all.
@export var only: StringName = &""
## Which sheets.
@export var sheets: Array[String] = ["men", "women", "town", "1890", "ski"]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	Season.use(season)
	_build_stage()
	for woman: bool in [false, true]:
		var own: Array[FigureLook] = []
		for one: Dictionary in OwnPerson.all_outfits():
			if (only == &"" or StringName(one.time) == only) and one.get("for", "both") in ["both", "woman" if woman else "man"]:
				own.append(person(StringName(one.id), woman))
		await _sheet("women" if woman else "men", own)
	var town: Array[FigureLook] = []
	for kind: int in TownPeople.Kind.size():
		town.append(TownPeople.dress_1478(kind, _rng(kind)))
	await _sheet("town", town)
	town = []
	for kind: int in GlarusPeople.Kind.size():
		town.append(GlarusPeople.dress(kind, _rng(kind)))
	await _sheet("1890", town)
	await _sheet("ski", [person(&"mercenary", false), person(&"mercenary", true), person(&"mercenary", false), person(&"maid", true)], [SkiOutfit.Kind.RACE, SkiOutfit.Kind.RACE, SkiOutfit.Kind.JACKET, SkiOutfit.Kind.JACKET])
	get_tree().quit()


func _rng(plus: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice * 100 + plus
	return rng


## suits: what each one skis in, see SkiOutfit; empty = own clothes.
func _sheet(name_of: String, looks: Array[FigureLook], suits: Array[int] = []) -> void:
	if name_of not in sheets:
		return
	var sheet := Image.create_empty(cell.x * 4 * in_a_row, cell.y * ceili(float(looks.size()) / in_a_row), false, Image.FORMAT_RGB8)
	for i: int in looks.size():
		var figure := Figure.new()
		figure.look = looks[i]
		figure.exposed = 0.0
		figure.animate_itself = false
		_view.add_child(figure)
		figure.motion.gestures = false
		if not suits.is_empty():
			SkiOutfit.new().put_on(figure, suits[i] as SkiOutfit.Kind)
		var at := Vector2i(i % in_a_row * 4, floori(float(i) / in_a_row))
		_advance(figure, 2.0, 0.0)
		await _take(figure, -0.4, sheet, at)
		await _take(figure, PI - 0.5, sheet, at + Vector2i(2, 0))
		_advance(figure, 2.35, walk_speed)
		await _take(figure, -PI * 0.5 + 0.3, sheet, at + Vector2i(1, 0))
		figure.motion.gestures = false
		figure.motion.hands().guide(1, Vector3(0.24, 2.05, -0.10), Vector3(1.0, 0.0, -0.3), 1.0, 0.4)
		FigureJoints.follow(figure._bones)
		await _take(figure, -0.4, sheet, at + Vector2i(3, 0))
		print("%s %d: %d triangles" % [name_of, i, _all_triangles(figure)])
		figure.free()
	sheet.save_png(output_folder.path_join("outfits_%s.png" % name_of))
