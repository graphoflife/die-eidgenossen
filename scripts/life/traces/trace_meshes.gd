class_name TraceMeshes
extends RefCounted
## The shapes of all animal traces. Measures in metres, standing on y = 0;
## what lies on a slope has its downhill side towards +z.

const EARTH := Color(0.215, 0.150, 0.092)
const FRESH_EARTH := Color(0.175, 0.116, 0.070)
const HOLE := Color(0.004, 0.003, 0.002)
const BONE := Color(0.50, 0.455, 0.35)
const TWIG := Color(0.105, 0.080, 0.056)


## Loose, crumbly, freshly thrown up from below; no hole to be seen.
static func molehill() -> ArrayMesh:
	var s := TraceSketch.new(3)
	s.heap([Vector2(0.24, -0.06), Vector2(0.215, 0.012), Vector2(0.175, 0.062), Vector2(0.13, 0.108), Vector2(0.075, 0.142), Vector2(0.03, 0.156), Vector2(0.0, 0.158)],
			26, 0.09, [EARTH, EARTH, FRESH_EARTH, FRESH_EARTH, FRESH_EARTH * 1.15])
	for i: int in 130:
		# Loose crumbs all over it; some have rolled down.
		var angle: float = s.rng.randf() * TAU
		var away: float = sqrt(s.rng.randf()) * 0.24 if i < 105 else s.rng.randf_range(0.22, 0.34)
		var up: float = maxf(0.158 * (1.0 - pow(away / 0.235, 1.75)), -0.004)
		_crumb(s, Vector3(sin(angle) * away, up, cos(angle) * away), 0.007 + 0.021 * pow(s.rng.randf(), 2.0), FRESH_EARTH * s.rng.randf_range(0.7, 1.7))
	return s.commit()


static func _crumb(s: TraceSketch, at: Vector3, size: float, color: Color) -> void:
	var turn := Basis.from_euler(Vector3(s.rng.randf(), s.rng.randf(), s.rng.randf()) * TAU)
	s.sheet(3, 5, true, func(row: int, column: int) -> Array:
		var angle: float = TAU * column / 5.0
		var ring: float = [0.25, 1.0, 0.25][row]
		return [at + turn * Vector3(sin(angle) * ring, (row - 1) * 0.8, cos(angle) * ring) * size, color])


## Dome of needles and small twigs over an old stump. Its outline is known to
## ants.gdshader, too: height = HILL.y * (1 - (away / HILL.x)^2)^0.9.
const HILL := Vector2(0.62, 0.52)

static func ant_hill() -> ArrayMesh:
	var s := TraceSketch.new(5)
	var needles := Color(0.265, 0.190, 0.115)
	var profile: Array[Vector2] = [Vector2(HILL.x * 1.22, -0.30), Vector2(HILL.x * 1.12, -0.10), Vector2(HILL.x * 1.05, -0.02)]
	for i: int in 9:
		var share: float = 1.0 - i / 8.0
		profile.append(Vector2(HILL.x * share, 0.02 + HILL.y * pow(1.0 - share * share, 0.9)))
	s.heap(profile, 30, 0.035, [needles * 0.55, needles * 0.65, needles * 0.8, needles, needles, needles * 1.12])
	for i: int in 1000:
		var angle: float = s.rng.randf() * TAU
		var share: float = sqrt(s.rng.randf()) * 1.08
		var at := Vector3(sin(angle) * HILL.x * share, 0.02 + HILL.y * pow(maxf(1.0 - share * share, 0.0), 0.9), cos(angle) * HILL.x * share)
		var along := Vector3(s.rng.randfn(), s.rng.randfn() * 0.35 - 0.1, s.rng.randfn()).normalized() * s.rng.randf_range(0.012, 0.034)
		s.stick(at - along + Vector3.UP * 0.004, at + along + Vector3.UP * 0.007, 0.0016, 0.0011, needles * s.rng.randf_range(0.5, 2.0), 3)
	return s.commit()


## Mouth of a burrow in a slope, with the earth thrown out below it.
## wide: of the opening. The dark inside lies above the ground, under a roof
## of soil that runs back into the hill.
static func den(wide: float, shape_seed: int) -> ArrayMesh:
	var s := TraceSketch.new(shape_seed)
	# Clear colour marks turf: old snow stays lying on it, see trace.gdshader.
	var turf := Color(0.082, 0.092, 0.026, 0.0)
	var high: float = wide * 0.78
	var bumps := PackedFloat32Array()
	for i: int in 200:
		bumps.append(s.rng.randf_range(-1.0, 1.0))
	# Row by row: from the hill to the lip, over it and into the dark.
	var rows: Array = [[-4.2, 3.2, -0.05, turf], [-2.8, 3.0, 0.34, turf], [-1.5, 2.4, 0.82, turf * 0.9], [-0.5, 1.55, 1.14, EARTH], [-0.02, 1.0, 1.20, EARTH * 0.8], [0.06, 0.74, 1.0, FRESH_EARTH * 0.7],
			[-0.12, 0.60, 0.88, FRESH_EARTH * 0.25], [-0.5, 0.52, 0.76, HOLE], [-1.1, 0.30, 0.42, HOLE], [-1.3, 0.0, 0.1, HOLE]]
	s.sheet(rows.size(), 15, false, func(row: int, column: int) -> Array:
		var part: Array = rows[row]
		var angle: float = lerpf(-1.0, 1.0, column / 14.0) * PI * 0.5
		var bump: float = 1.0 + bumps[row * 15 + column] * (0.09 if row < 6 else 0.03)
		var foot: float = pow(absf(sin(angle)), 5.0)
		return [Vector3(sin(angle) * wide * 0.5 * part[1] * bump, cos(angle) * high * part[2] * bump - foot * 0.07 * float(row < 6), part[0] * wide * 0.5 + foot * wide * 0.12), part[3]])
	# The dark floor of the opening, then the fan of earth in front of it.
	s.sheet(2, 2, false, func(row: int, column: int) -> Array:
		return [Vector3((column - 0.5) * wide * 1.25, 0.018, (row * 1.5 - 0.7) * wide), HOLE if row == 0 else FRESH_EARTH * 0.6])
	s.sheet(9, 24, true, func(row: int, column: int) -> Array:
		var share: float = row / 8.0
		var angle: float = TAU * column / 24.0
		var bump: float = 1.0 + bumps[90 + (row * 24 + column * 7) % 110] * 0.10 * minf(row, 2.0) * 0.5
		var down: float = cos(angle) * share * bump
		var aside: float = sin(angle) * share * bump
		# A groove leads out of the door through the heap.
		var groove: float = 0.45 * exp(-aside * aside * 22.0) * smoothstep(0.6, -0.8, down)
		var y: float = wide * 0.34 * pow(maxf(1.0 - share * share, 0.0), 1.3) * (1.0 - groove) - 0.03 * smoothstep(0.8, 1.0, share)
		return [Vector3(aside * wide * (1.50 + 0.10 * down), y, (1.25 + down * 1.60) * wide), FRESH_EARTH.lerp(EARTH * 1.3, share) * (0.75 + 0.35 * bump)])
	for i: int in 46:
		_crumb(s, Vector3(s.rng.randfn() * wide * 0.7, 0.10 * wide * s.rng.randf(), s.rng.randf_range(0.9, 3.7) * wide), s.rng.randf_range(0.01, 0.035), EARTH * s.rng.randf_range(0.7, 1.7))
	return s.commit()


## Flat rings of dung, dry at the rim.
static func cow_pat() -> ArrayMesh:
	var s := TraceSketch.new(9)
	var dung := Color(0.165, 0.130, 0.062)
	s.heap([Vector2(0.155, -0.02), Vector2(0.150, 0.014), Vector2(0.128, 0.027), Vector2(0.112, 0.019), Vector2(0.092, 0.031), Vector2(0.066, 0.026), Vector2(0.044, 0.037), Vector2(0.0, 0.034)],
			18, 0.07, [dung * 1.5, dung * 1.4, dung * 1.25, dung * 0.8, dung, dung * 0.8, dung * 1.1])
	return s.commit()


## A small heap of round droppings: deer, hare, goat; the size comes with it.
static func pellets() -> ArrayMesh:
	var s := TraceSketch.new(11)
	for i: int in 22:
		var away: float = absf(s.rng.randfn()) * 0.055
		var angle: float = s.rng.randf() * TAU
		_pellet(s, Vector3(sin(angle) * away, 0.006, cos(angle) * away), Vector3(s.rng.randfn(), 0.1, s.rng.randfn()).normalized(), 0.0075, 0.0055, Color(0.040, 0.032, 0.016) * s.rng.randf_range(0.6, 1.4))
	return s.commit()


static func _pellet(s: TraceSketch, at: Vector3, along: Vector3, half: float, thick: float, color: Color) -> void:
	s.tube([at - along * half, at - along * half * 0.6, at + along * half * 0.5, at + along * half], [0.0, thick, thick, 0.0], 6, [color])


## Twisted, with a drawn-out tip and hairs in it; foxes put it where all see it.
static func fox_scat() -> ArrayMesh:
	var s := TraceSketch.new(13)
	var grey := Color(0.085, 0.074, 0.056)
	s.tube([Vector3(-0.045, 0.009, 0.0), Vector3(-0.034, 0.010, 0.004), Vector3(-0.012, 0.010, 0.010), Vector3(0.012, 0.010, 0.004), Vector3(0.034, 0.010, -0.008), Vector3(0.062, 0.012, -0.014)],
			[0.0, 0.009, 0.0105, 0.0095, 0.008, 0.0], 8, [grey, grey * 0.8, grey * 1.1, grey * 0.7])
	s.tube([Vector3(-0.02, 0.009, -0.026), Vector3(-0.008, 0.010, -0.022), Vector3(0.014, 0.010, -0.024), Vector3(0.030, 0.010, -0.032)], [0.0, 0.0095, 0.009, 0.0], 8, [grey * 0.9])
	return s.commit()


## Platform of dry sticks with a lined bowl: crow, magpie.
static func stick_nest() -> ArrayMesh:
	var s := TraceSketch.new(17)
	s.heap([Vector2(0.05, -0.13), Vector2(0.17, -0.07), Vector2(0.215, 0.01), Vector2(0.18, 0.052), Vector2(0.135, 0.050), Vector2(0.095, 0.005), Vector2(0.0, -0.02)], 16, 0.13, [TWIG * 0.5, TWIG * 0.5, TWIG * 0.6, TWIG * 0.8, TWIG, TWIG * 1.15])
	for i: int in 190:
		# Each stick lies across the rim, never pointing at the middle.
		var angle: float = s.rng.randf() * TAU
		var up: float = s.rng.randf_range(-0.10, 0.085)
		var away: float = lerpf(0.13, 0.225, smoothstep(-0.10, 0.0, up)) * lerpf(1.0, 0.72, smoothstep(0.03, 0.085, up)) * s.rng.randf_range(0.92, 1.12)
		var at := Vector3(sin(angle) * away, up, cos(angle) * away)
		var along: Vector3 = Vector3(cos(angle), s.rng.randfn() * 0.22, -sin(angle)).rotated(Vector3.UP, s.rng.randfn() * 0.38) * s.rng.randf_range(0.09, 0.21)
		s.stick(at - along, at + along, s.rng.randf_range(0.0035, 0.0065), 0.002, TWIG * s.rng.randf_range(0.6, 1.9))
	return s.commit()


## Half bowl of mud pellets under the eaves, open at the top. +z = away from
## the wall, y = 0 at its rim.
static func swallow_nest() -> ArrayMesh:
	var s := TraceSketch.new(19)
	var mud := Color(0.185, 0.140, 0.092)
	var rows: Array = [[-0.105, 0.012], [-0.088, 0.042], [-0.058, 0.066], [-0.026, 0.078], [0.0, 0.080], [0.004, 0.070], [-0.03, 0.055], [-0.06, 0.0]]
	s.sheet(rows.size(), 17, false, func(row: int, column: int) -> Array:
		var angle: float = lerpf(-1.0, 1.0, column / 16.0) * PI * 0.5
		var lump: float = s.rng.randf_range(-1.0, 1.0) * 0.0045 * float(row < 5)
		var away: float = rows[row][1] + lump
		return [Vector3(sin(angle) * away * 1.05, rows[row][0] + lump, maxf(cos(angle) * away * 1.1, -0.01)), mud * s.rng.randf_range(0.72, 1.25) if row < 5 else mud * 0.35])
	for i: int in 7:
		# Straws that were built in and hang out.
		var at := Vector3(s.rng.randf_range(-0.05, 0.05), s.rng.randf_range(-0.06, 0.0), 0.075)
		s.stick(at, at + Vector3(s.rng.randfn() * 0.03, -s.rng.randf_range(0.02, 0.07), 0.012), 0.0012, 0.0008, Color(0.33, 0.26, 0.12), 3)
	return s.commit()


## A spruce cone the squirrel has bitten off down to the frayed spindle, and
## the heap of scales it left.
static func gnawed_cones() -> ArrayMesh:
	var s := TraceSketch.new(23)
	var scale_brown := Color(0.215, 0.135, 0.075)
	for i: int in 3:
		var at := Vector3(s.rng.randf_range(-0.12, 0.12), 0.011, s.rng.randf_range(-0.12, 0.12))
		var along := Vector3(s.rng.randfn(), 0.05, s.rng.randfn()).normalized()
		s.tube([at - along * 0.055, at - along * 0.05, at, at + along * 0.034], [0.004, 0.0065, 0.0055, 0.006], 6, [scale_brown * 0.9, scale_brown * 1.3, scale_brown])
		for k: int in 44:
			# Frayed stumps of the scales all along it.
			var root: Vector3 = at + along * lerpf(-0.052, 0.030, k / 44.0)
			var out: Vector3 = along.cross(Vector3.UP).rotated(along, k * 2.4)
			s.stick(root, root + out * s.rng.randf_range(0.008, 0.012) + along * 0.003, 0.0020, 0.0008, scale_brown * s.rng.randf_range(0.8, 1.8), 3)
		# The untouched tip still has its scales.
		s.heap_at(at + along * 0.05, along, 0.013, 0.036, scale_brown)
	for i: int in 70:
		var away: float = absf(s.rng.randfn()) * 0.10
		var angle: float = s.rng.randf() * TAU
		var middle := Vector3(sin(angle) * away, 0.003 + 0.010 * exp(-away * 14.0), cos(angle) * away)
		var turn := Basis.from_euler(Vector3(s.rng.randfn() * 0.35, s.rng.randf() * TAU, s.rng.randfn() * 0.35))
		var color: Color = scale_brown * s.rng.randf_range(0.7, 1.9)
		s.sheet(2, 3, false, func(row: int, column: int) -> Array:
			return [middle + turn * Vector3((column - 1) * 0.0075 * (1.0 - row * 0.45), 0.0015 * absf(column - 1), (row - 0.5) * 0.017), color])
	return s.commit()


## Shed feather, bent a little, lying on its tip and quill. White: the colour
## comes with each one. The shader draws the barbs and, for a jay, the bars.
static func feather() -> ArrayMesh:
	var s := TraceSketch.new(29)
	s.sheet(15, 5, false, func(row: int, column: int) -> Array:
		var share: float = row / 14.0
		var aside: float = (column - 2) * 0.5
		var vane: float = 0.0 if share < 0.16 else 0.017 * pow(sin(clampf((share - 0.13) / 0.87, 0.0, 1.0) * PI * 0.93 + 0.12), 0.62)
		vane *= 0.72 if aside < 0.0 else 1.0
		var bow: float = 0.006 + 0.026 * sin(share * PI)
		return [Vector3(aside * vane + 0.018 * share * share, bow + 0.10 * absf(aside) * vane, (share - 0.5) * 0.15), Color.WHITE])
	s.tube([Vector3(0, 0.006, -0.082), Vector3(0.001, 0.018, -0.045), Vector3(0.006, 0.0335, 0.01), Vector3(0.016, 0.012, 0.066)], [0.0011, 0.0013, 0.0008, 0.0003], 4, [Color(1.6, 1.5, 1.3)])
	return s.commit()


## Shed antler of a red deer: beam with brow, bez and tray tine and a crown.
static func antler() -> ArrayMesh:
	var s := TraceSketch.new(31)
	var horn := Color(0.155, 0.105, 0.062)
	var tip := Color(0.46, 0.40, 0.29)
	var beam: Array[Vector3] = [Vector3(-0.36, 0.030, 0.0), Vector3(-0.345, 0.030, 0.0), Vector3(-0.32, 0.031, 0.005), Vector3(-0.24, 0.045, 0.085), Vector3(-0.10, 0.062, 0.165), Vector3(0.08, 0.060, 0.185), Vector3(0.235, 0.040, 0.125)]
	s.tube(beam, [0.0, 0.026, 0.0185, 0.0165, 0.0150, 0.0145, 0.013], 9, [tip, horn * 1.3, horn, horn, horn, horn * 1.1, horn * 1.3])
	for tine: Array in [[beam[2], Vector3(-0.29, 0.11, -0.09), Vector3(-0.21, 0.20, -0.15), 0.011], [beam[3], Vector3(-0.20, 0.10, 0.01), Vector3(-0.12, 0.16, -0.05), 0.009],
			[beam[4], Vector3(-0.06, 0.10, 0.09), Vector3(0.02, 0.17, 0.02), 0.010], [beam[6], Vector3(0.30, 0.060, 0.08), Vector3(0.36, 0.11, 0.01), 0.011],
			[beam[6], Vector3(0.32, 0.035, 0.105), Vector3(0.42, 0.03, 0.070), 0.010], [beam[6], Vector3(0.25, 0.055, 0.06), Vector3(0.25, 0.09, -0.03), 0.009]]:
		var root: Vector3 = tine[0]
		var middle: Vector3 = tine[1]
		var end: Vector3 = tine[2]
		s.tube([root, root.lerp(middle, 0.6), middle.lerp(end, 0.35), end], [float(tine[3]) * 1.15, tine[3], float(tine[3]) * 0.75, 0.0], 7, [horn, horn, horn * 1.6, tip])
	return s.commit()


## Old bones of a roe deer: skull, two long bones, some ribs.
static func bones() -> ArrayMesh:
	var s := TraceSketch.new(37)
	# Skull: half width, half height and height of its middle along the way to the nose.
	var rows: Array = [[-0.095, 0.0, 0.0, 0.050], [-0.090, 0.026, 0.024, 0.050], [-0.062, 0.036, 0.034, 0.048], [-0.030, 0.038, 0.034, 0.046], [-0.008, 0.041, 0.029, 0.042],
			[0.018, 0.032, 0.025, 0.036], [0.050, 0.020, 0.019, 0.028], [0.086, 0.014, 0.012, 0.020], [0.112, 0.011, 0.007, 0.014], [0.116, 0.0, 0.0, 0.013]]
	s.sheet(rows.size(), 14, true, func(row: int, column: int) -> Array:
		var part: Array = rows[row]
		var angle: float = TAU * column / 14.0
		var out := Vector2(sin(angle), cos(angle))
		# Dark sockets to both sides and the open nose.
		var socket: float = exp(-pow((part[0] - 0.002) / 0.017, 2.0)) * smoothstep(0.72, 0.95, absf(out.x)) * float(out.y > -0.35)
		var nose: float = smoothstep(0.075, 0.105, part[0]) * smoothstep(0.3, 0.9, out.y)
		return [Vector3(out.x * part[1] * (1.0 - 0.42 * socket), part[3] + out.y * part[2], part[0]), BONE.lerp(HOLE * 3.0, maxf(minf(socket * 1.7, 1.0), nose * 0.8)) * (1.0 - 0.35 * smoothstep(0.0, -1.0, out.y))])
	for bone: Array in [[Vector3(0.12, 0.012, -0.06), Vector3(0.21, 0.012, 0.10), 0.0075], [Vector3(-0.17, 0.011, 0.02), Vector3(-0.07, 0.011, 0.19), 0.0065]]:
		var a: Vector3 = bone[0]
		var b: Vector3 = bone[1]
		var r: float = bone[2]
		s.tube([a, a.lerp(b, 0.03), a.lerp(b, 0.10), a.lerp(b, 0.2), a.lerp(b, 0.8), a.lerp(b, 0.91), a.lerp(b, 0.97), b], [0.0, r * 1.7, r * 1.8, r, r, r * 1.6, r * 1.7, 0.0], 8, [BONE])
	for i: int in 4:
		var at := Vector3(-0.10 + i * 0.045, 0.0, -0.17 - i * 0.012)
		s.tube([at, at + Vector3(0.012, 0.030, -0.03), at + Vector3(0.018, 0.038, -0.075), at + Vector3(0.012, 0.012, -0.125)], [0.0035, 0.0042, 0.0038, 0.002], 5, [BONE * s.rng.randf_range(0.7, 1.0)])
	return s.commit()


## Empty house of a Roman snail, half sunk, its mouth to the side.
static func snail_shell() -> ArrayMesh:
	var s := TraceSketch.new(41)
	var light := Color(0.42, 0.33, 0.205)
	var band := Color(0.21, 0.125, 0.062)
	const TURNS: float = 4.2
	s.sheet(84, 14, true, func(row: int, column: int) -> Array:
		var share: float = row / 83.0
		var angle: float = share * TURNS * TAU
		var size: float = 0.0155 * pow(share, 1.55) + 0.0004
		var around: float = TAU * column / 14.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var middle: Vector3 = out * size * 0.95 + Vector3.UP * (0.030 - 0.0175 * pow(share, 1.25))
		var stripe: float = smoothstep(0.55, 0.9, absf(sin(around * 1.5 + 0.6))) * 0.6
		# Dark seam between the turns, fine lines of growth.
		var seam: float = smoothstep(-0.1, -0.75, cos(around)) * smoothstep(-0.2, 0.5, sin(around))
		var color: Color = light.lerp(band, stripe) * (1.0 - 0.18 * float(row % 4 == 0)) * (1.0 - 0.75 * seam)
		return [middle + out * cos(around) * size + Vector3.UP * sin(around) * size * 0.95, color if row < 83 else band * 0.12])
	return s.commit()


## One half of a blackbird's egg, thrown out of the nest after hatching.
static func egg_shell() -> ArrayMesh:
	var s := TraceSketch.new(43)
	var outside := Color(0.235, 0.41, 0.335)
	s.sheet(12, 14, true, func(row: int, column: int) -> Array:
		var inside: bool = row > 6
		var share: float = (row if not inside else 11 - row) / 6.0
		var angle: float = TAU * column / 14.0
		var rim: float = 0.0016 * sin(column * 2.7) * smoothstep(0.7, 1.0, share)
		var ring: float = 0.0105 * sin(share * PI * 0.5) * (0.90 if inside else 1.0)
		var speck: float = 0.55 if s.rng.randf() < 0.16 and not inside else 1.0
		var at := Vector3(sin(angle) * ring, 0.0155 * (1.0 - cos(share * PI * 0.5)) + rim, cos(angle) * ring)
		return [at.rotated(Vector3.RIGHT, 0.95) + Vector3.UP * 0.0065, Color(0.55, 0.58, 0.50) if inside else outside * speck])
	return s.commit()


## Round hole of a woodpecker with its worn rim. Lies on the bark: +y = out of
## the trunk, -z = up. Fresh chips are part of `wood_chips`.
static func woodpecker_hole() -> ArrayMesh:
	var s := TraceSketch.new(47)
	var bark := Color(0.150, 0.118, 0.080)
	s.heap([Vector2(0.043, -0.012), Vector2(0.040, 0.004), Vector2(0.033, 0.009), Vector2(0.0275, 0.006), Vector2(0.025, 0.0015), Vector2(0.0, 0.0012)], 18, 0.035, [bark, bark * 1.1, Color(0.30, 0.215, 0.125), bark * 0.5, HOLE, HOLE])
	return s.commit()


static func wood_chips() -> ArrayMesh:
	var s := TraceSketch.new(53)
	for i: int in 60:
		var away: float = absf(s.rng.randfn()) * 0.20
		var angle: float = s.rng.randf() * TAU
		var middle := Vector3(sin(angle) * away, 0.005, cos(angle) * away)
		var turn := Basis.from_euler(Vector3(s.rng.randfn() * 0.3, s.rng.randf() * TAU, s.rng.randfn() * 0.3))
		var half := Vector2(s.rng.randf_range(0.002, 0.006), s.rng.randf_range(0.008, 0.022))
		var color: Color = Color(0.43, 0.31, 0.17) * s.rng.randf_range(0.65, 1.2)
		s.sheet(2, 2, false, func(row: int, column: int) -> Array:
			return [middle + turn * Vector3((column - 0.5) * half.x * 2.0, 0.0, (row - 0.5) * half.y * 2.0), color])
	return s.commit()


## Two dry stalks of last summer that hold a spider's web between them.
const WEB_HEIGHT: float = 0.62
const WEB_SIDE: float = 0.27

static func web_stalks() -> ArrayMesh:
	var s := TraceSketch.new(59)
	var straw := Color(0.205, 0.145, 0.072)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (WEB_SIDE - 0.02), -0.05, 0.0)
		var top := Vector3(side * (WEB_SIDE + 0.035), 0.98 + side * 0.09, 0.015 * side)
		s.tube([foot, foot.lerp(top, 0.35) + Vector3(side * 0.008, 0, 0), foot.lerp(top, 0.7), top], [0.0050, 0.0043, 0.0034, 0.0024], 6, [straw, straw * 1.2, straw, straw * 1.3])
		for i: int in 13:
			# The bare umbel.
			var out := Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * sqrt(i / 13.0) * 0.095
			var end: Vector3 = top + out + Vector3.UP * (0.075 - out.length() * 0.18)
			s.stick(top, end, 0.0013, 0.0008, straw * 1.2, 3)
			_crumb(s, end, 0.0055, straw * 0.75)
		for i: int in 2:
			var root: Vector3 = foot.lerp(top, 0.30 + i * 0.32)
			var bent: Vector3 = root + Vector3(side * 0.05, 0.03, 0.05 * (i * 2 - 1))
			s.tube([root, bent, bent + Vector3(side * 0.03, -0.075, 0.02 * (i * 2 - 1))], [0.0022, 0.004, 0.0], 3, [straw * 0.9])
	return s.commit()
