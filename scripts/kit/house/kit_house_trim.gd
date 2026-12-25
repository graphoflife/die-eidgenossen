class_name KitHouseTrim
extends RefCounted
## What country houses have and town houses do not: log heads at the corners,
## small roofs over the windows, galleries under the eaves, beams that carry the roof.

const LOG: float = 0.24

var brush: HouseBrush
var look: KitLook


func _init(on: HouseBrush, with: KitLook) -> void:
	brush = on
	look = with


## The logs of two walls cross at the corner and stand out in turns.
func log_heads(from: float, to: float, w: float, d: float) -> void:
	var rows: int = maxi(roundi((to - from) / LOG), 1)
	var high: float = (to - from) / rows
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for i: int in rows:
				var y: float = from + (i + 0.5) * high
				var long: float = brush.rng.randf_range(0.17, 0.25)
				var tone: Color = brush.shade(look.boards * 0.95, 0.16)
				if i % 2 == 0:
					brush.block(Vector3(sx * (w * 0.5 + long * 0.5), y, sz * (d * 0.5 - 0.10)), Vector3(long, high * 0.9, 0.17), tone)
				else:
					brush.block(Vector3(sx * (w * 0.5 - 0.10), y, sz * (d * 0.5 + long * 0.5)), Vector3(0.17, high * 0.9, long), tone)


## Narrow roof along the wall above a row of windows.
func pent_roof(y: float, z: float, wide: float) -> void:
	const REACH: float = 0.92
	const DROP: float = 0.50
	var half: float = wide * 0.5 + 0.28
	var parts: int = maxi(roundi(half * 2.0 / 1.6), 2)
	for i: int in parts:
		var a: float = lerpf(-half, half, float(i) / parts)
		var b: float = lerpf(-half, half, float(i + 1) / parts)
		brush.face(brush.base, Vector3(a, y, z), Vector3(b, y, z), Vector3(b, y - DROP, z + REACH), Vector3(a, y - DROP, z + REACH), Vector3(0, 1, 0.6), look.tile)
	brush.gloom(0.4, 0.7, y - DROP, y)
	brush.face(brush.base, Vector3(-half, y - 0.07, z), Vector3(half, y - 0.07, z), Vector3(half, y - DROP - 0.07, z + REACH), Vector3(-half, y - DROP - 0.07, z + REACH), Vector3(0, -1, -0.4), look.beam * 1.4)
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	brush.slab(Vector3(0, y - DROP - 0.03, z + REACH), Vector3(half * 2.0, 0.09, 0.05), look.tile * Color(0.6, 0.6, 0.6, 0.0))
	var arms: int = maxi(roundi(wide / 2.2), 2)
	for i: int in arms + 1:
		brush.bracket(Vector3(lerpf(-half + 0.34, half - 0.34, float(i) / arms), y - DROP * 0.72, z), REACH * 0.7, 0.5, 0.11, look.beam)


## Purlins that carry the roof over the gable; carved arms help them.
func purlins(roof: TownRoof, y: float, z: float, out: float) -> void:
	for share: float in [-0.94, -0.5, 0.0, 0.5, 0.94]:
		var x: float = share * roof.span * 0.5
		var top: float = y + roof.height_at(x) - TownRoof.THICK - 0.16
		brush.block(Vector3(x, top, z + out * 0.5 - 0.12), Vector3(0.20, 0.22, out + 0.08), brush.shade(look.beam * 1.2))
		if absf(share) != 0.5 and out > 0.7:
			brush.bracket(Vector3(x, top - 0.10, z + 0.02), minf(out * 0.65, 0.95), 0.62, 0.14, look.beam * 1.2)


## Gallery along one eaves side, seen from there.
func side_gallery(y: float, z: float, long: float, high: float) -> void:
	const DEEP: float = 0.95
	var half: float = long * 0.5 - 0.1
	brush.solid(Vector3(0, y + 0.02, z + DEEP * 0.5), Vector3(half * 2.0, 0.10, DEEP))
	brush.solid(Vector3(0, y + 0.50, z + DEEP), Vector3(half * 2.0, 1.0, 0.12))
	brush.gloom(0.3, 0.7, y + 0.6, y + high)
	brush.block(Vector3(0, y + 0.02, z + DEEP * 0.5), Vector3(half * 2.0, 0.10, DEEP), brush.shade(look.boards * 0.85))
	var posts: int = maxi(roundi(long / 2.4), 2)
	for i: int in posts + 1:
		var x: float = lerpf(-half, half, float(i) / posts)
		brush.block(Vector3(x, y + high * 0.5, z + DEEP), Vector3(0.13, high, 0.13), brush.shade(look.beam * 1.2))
		brush.bracket(Vector3(x, y - 0.03, z), DEEP, 0.7, 0.13, look.beam * 1.2)
	brush.slab(Vector3(0, y + 0.95, z + DEEP), Vector3(half * 2.0 + 0.1, 0.09, 0.13), brush.shade(look.beam * 1.2))
	var boards: int = int(half * 2.0 / 0.26)
	for i: int in boards:
		brush.block(Vector3(((i + 0.5) / boards - 0.5) * half * 2.0, y + 0.52, z + DEEP), Vector3(0.215, 0.74, 0.035), brush.shade(look.boards, 0.18))
	brush.gloom(0.0, 0.0, 0.0, 1.0)
	if brush.chance(0.35):
		StreetProps.washing(brush.near, brush.at * Vector3(-half + 0.3, y + 1.72, z + DEEP + 0.03), brush.at * Vector3(half * 0.3, y + 1.70, z + DEEP + 0.03), brush.rng)
	elif brush.chance(0.5):
		StreetProps.firewood(brush.near, brush.at * Transform3D(Basis.IDENTITY, Vector3(-half * 0.4, y + 0.07, z + 0.32)), brush.rng, minf(half, 2.4), 6)
