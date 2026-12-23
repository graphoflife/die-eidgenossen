class_name WaterWakes
extends RefCounted
## Paints the white water behind stones, piles and mill wheels into one picture
## for the water shader. All places are in the river's UV: x = metres across,
## y = metres upstream, so every trail runs towards -y.

const CELL: float = 0.4                ## metres per pixel
const ARM_SPREAD: float = 0.24         ## how far the two arms open per metre
const LONGEST: float = 18.0

var _area: Rect2
var _wide: int
var _high: int
var _pixels := PackedByteArray()


func _init(area: Rect2) -> void:
	_area = area
	_wide = ceili(area.size.x / CELL)
	_high = ceili(area.size.y / CELL)
	_pixels.resize(_wide * _high)


## length = metres until the trail has faded, strength = 0 to 1.
func add(at: Vector2, radius: float, length: float, strength: float) -> void:
	length = minf(length, LONGEST)
	var reach: float = radius + 0.8 + length * ARM_SPREAD
	var from := Vector2i(((at - _area.position - Vector2(reach, length)) / CELL).floor())
	var to := Vector2i(((at - _area.position + Vector2(reach, radius + 0.9)) / CELL).ceil())
	for iy: int in range(maxi(from.y, 0), mini(to.y, _high)):
		var down: float = at.y - (_area.position.y + (iy + 0.5) * CELL)
		var fade: float = strength * pow(1.0 - clampf(down / length, 0.0, 1.0), 1.4)
		var row: int = iy * _wide
		for ix: int in range(maxi(from.x, 0), mini(to.x, _wide)):
			var side: float = absf(_area.position.x + (ix + 0.5) * CELL - at.x)
			var foam: float
			if down < 0.0:
				# The cushion where the water piles up in front.
				foam = 0.8 * (1.0 - smoothstep(0.15, 0.75, sqrt(side * side + down * down) - radius))
			else:
				var arm: float = absf(side - radius * 0.9 - down * ARM_SPREAD)
				foam = maxf(0.75 * (1.0 - smoothstep(0.1, 0.45 + down * 0.05, arm)), 1.0 - smoothstep(radius * 0.4, radius * 1.1 + 0.2, side))
			var value: int = int(foam * fade * 255.0)
			if value > _pixels[row + ix]:
				_pixels[row + ix] = value


func apply_to(material: ShaderMaterial) -> void:
	var image: Image = Image.create_from_data(_wide, _high, false, Image.FORMAT_R8, _pixels)
	material.set_shader_parameter(&"wake_tex", ImageTexture.create_from_image(image))
	material.set_shader_parameter(&"wake_area", Vector4(_area.position.x, _area.position.y, _wide * CELL, _high * CELL))
