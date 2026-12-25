class_name Ink
extends RefCounted
## The look of everything that is written on the screen: ink, parchment and one
## warm colour. Sizes are for a picture 1080 high; Godot scales them.

const PAPER := Color(0.957, 0.914, 0.820)
const FADED := Color(0.957, 0.914, 0.820, 0.62)
## Solid, for writing over the open picture.
const SOFT := Color(0.860, 0.800, 0.690)
const FAINT := Color(0.957, 0.914, 0.820, 0.22)
## Gold of weld: only for what is chosen right now.
const GOLD := Color(0.965, 0.745, 0.365)
const MADDER := Color(0.690, 0.235, 0.155)
const DARK := Color(0.047, 0.043, 0.051)

## Bars and counts of a skill stand so far above the lower edge, all in one place.
const MEASURE: float = 138.0

const HEADING: int = 40
const BIG: int = 30
const TEXT: int = 22
const SMALL: int = 17

static var _fonts: Dictionary[StringName, FontVariation] = {}


## The font that Godot brings along, in three cuts: plain, light for menus, and title.
static func font(cut: StringName = &"plain") -> Font:
	if not _fonts.has(cut):
		var made := FontVariation.new()
		made.base_font = ThemeDB.fallback_font
		match cut:
			&"light":
				made.variation_embolden = -0.45
				made.spacing_glyph = 1
			&"title":
				made.variation_embolden = -0.55
				made.spacing_glyph = 5
				made.spacing_space = 10
			&"plain":
				made.variation_embolden = -0.22
		_fonts[cut] = made
	return _fonts[cut]


static func label(text: String, size: int = TEXT, color: Color = PAPER, cut: StringName = &"plain") -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_override(&"font", font(cut))
	made.add_theme_font_size_override(&"font_size", size)
	made.add_theme_color_override(&"font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## Writing over the open picture: a soft dark edge keeps it readable on snow.
static func over_picture(on: Label) -> Label:
	on.add_theme_color_override(&"font_shadow_color", Color(DARK, 0.62))
	on.add_theme_constant_override(&"shadow_outline_size", 10)
	on.add_theme_constant_override(&"shadow_offset_x", 0)
	on.add_theme_constant_override(&"shadow_offset_y", 1)
	return on


## A soft dark breath behind writing, no box: even in the middle, and it fades
## within BREATH pixels at every side.
const BREATH: int = 60
static var _breath: ImageTexture


static func shade(strength: float = 0.55) -> NinePatchRect:
	var rect := NinePatchRect.new()
	rect.texture = breath()
	rect.modulate = Color(DARK, strength)
	for edge: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		rect.set_patch_margin(edge, BREATH)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## The same for whoever draws by hand.
static func breath_box(strength: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = breath()
	box.set_texture_margin_all(BREATH)
	box.modulate_color = Color(DARK, strength)
	return box


static func breath() -> Texture2D:
	if _breath == null:
		var side: int = BREATH * 2 + 2
		var picture := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
		for y: int in side:
			for x: int in side:
				var off := Vector2(maxf(absf(x - side * 0.5 + 0.5) - 1.0, 0.0), maxf(absf(y - side * 0.5 + 0.5) - 1.0, 0.0)) / BREATH
				picture.set_pixel(x, y, Color(1, 1, 1, pow(maxf(1.0 - off.length(), 0.0), 1.6) * (1.0 + 0.6 * minf(off.length(), 1.0))))
		_breath = ImageTexture.create_from_image(picture)
	return _breath


## Darkness that comes from the left, for menus over a picture.
static func dusk_from_left(reach: float = 0.55, strength: float = 0.94) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(DARK, strength))
	gradient.set_color(1, Color(DARK, 0.0))
	gradient.add_point(0.45, Color(DARK, strength * 0.86))
	gradient.add_point(0.75, Color(DARK, strength * 0.34))
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.width = 256
	picture.height = 4
	var rect := TextureRect.new()
	rect.texture = picture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.anchor_right = reach
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
