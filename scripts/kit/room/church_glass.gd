class_name ChurchGlass
extends Node3D
## Coloured panes in lead. By day they glow; where the sun shines in, their colours
## fall on floor and benches. One picture serves the pane and the light.

const SHADER: Shader = preload("res://shaders/church_glass.gdshader")
const PIXELS: int = 128
const BEHIND: float = 0.10            ## the pane lies so far outside the inner wall
const COLOURS: Array[Color] = [Color(0.86, 0.10, 0.07), Color(0.08, 0.20, 0.82), Color(0.95, 0.60, 0.08), Color(0.08, 0.50, 0.20), Color(0.90, 0.84, 0.62)]

var luck: int = 1
var sun_energy: float = 20.0
var glow: float = 2.6

var _panes: Array[Dictionary] = []    ## material, lamp, out, middle, free, now
var _next: int = 0


## holes as seen from outside, turn = direction of the wall, out = inner face of it.
func add_wall(holes: Array, turn: Basis, out: float) -> void:
	for hole: WallHole in holes:
		if hole.y < 0.5:
			continue
		var picture: ImageTexture = _picture(Vector2(hole.w, hole.h), luck + _panes.size())
		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * hole.h
		pane.mesh = quad
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"picture", picture)
		pane.material_override = material
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var middle: Vector3 = turn * Vector3(hole.x, hole.y + hole.h * 0.5, out)
		pane.transform = Transform3D(turn * Basis(Vector3.UP, PI), middle + turn.z * BEHIND)
		add_child(pane)
		var lamp := SpotLight3D.new()
		lamp.light_projector = picture
		lamp.position = middle - turn.z * 0.03
		lamp.spot_range = 8.0
		lamp.spot_angle = 13.0
		lamp.spot_attenuation = 0.3
		lamp.light_volumetric_fog_energy = 0.0
		lamp.light_specular = 0.2
		# Without a shadow Godot throws no picture; the benches gain by it too.
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.03
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 16.0
		lamp.distance_fade_shadow = 20.0
		lamp.distance_fade_length = 4.0
		lamp.visible = false
		add_child(lamp)
		_panes.append({"material": material, "lamp": lamp, "out": turn.z, "middle": middle, "free": false, "now": 0.0})


## Square, the pane upright in its middle, black around it.
static func _picture(size: Vector2, number: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var image := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	var wide: float = size.x / size.y
	const ROWS: float = 5.0
	var tones: Array[Color] = []
	for i: int in 97:
		tones.append(COLOURS[rng.randi() % COLOURS.size()] * rng.randf_range(0.75, 1.1))
	for y: int in PIXELS:
		for x: int in PIXELS:
			var p := Vector2((x + 0.5) / PIXELS - 0.5, 0.5 - (y + 0.5) / PIXELS)
			var half: float = wide * 0.5
			# The head of the window is round.
			var rim: float = half - absf(p.x)
			if p.y > 0.5 - half:
				rim = half - Vector2(p.x, p.y - (0.5 - half)).length()
			rim = minf(rim, p.y + 0.5)
			if rim < 0.012:
				continue
			if rim < 0.07:
				var part: int = floori((p.y + 0.5) * 9.0)
				var lead: float = minf(rim - 0.012, 0.07 - rim)
				if lead > 0.010 and fposmod((p.y + 0.5) * 9.0, 1.0) > 0.09:
					image.set_pixel(x, y, COLOURS[1] if part % 2 == 0 else COLOURS[0])
				continue
			var turned := Vector2(p.x + p.y * 0.62, p.x - p.y * 0.62) * ROWS * 1.35
			var cell := Vector2i(turned.floor())
			var inside: Vector2 = turned - turned.floor()
			if minf(minf(inside.x, inside.y), minf(1.0 - inside.x, 1.0 - inside.y)) > 0.07:
				image.set_pixel(x, y, tones[posmod(cell.x * 13 + cell.y * 31, 97)])
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _physics_process(delta: float) -> void:
	var environment: Environment = get_world_3d().environment
	if _panes.is_empty() or environment == null:
		return
	var sun: Vector3 = SunPath.sun(DayClock.hours)
	var inside: Vector3 = global_basis.inverse() * sun
	var clear: float = 1.0 - smoothstep(0.35, 0.8, Weather.current.cloud_cover)
	var sky: Color = environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy
	var bright: float = maxf(sky.r, maxf(sky.g, sky.b))
	# One window after the other asks whether anything stands before the sun.
	_next = (_next + 1) % _panes.size()
	var asked: Dictionary = _panes[_next]
	if inside.dot(asked.out) > 0.05:
		var from: Vector3 = to_global((asked.middle as Vector3) + (asked.out as Vector3) * 0.9)
		asked.free = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + sun * 300.0)).is_empty()
	for one: Dictionary in _panes:
		var meets: float = smoothstep(0.05, 0.35, inside.dot(one.out)) * smoothstep(0.04, 0.18, sun.y) * clear
		one.now = move_toward(one.now, meets if one.free else 0.0, delta * 1.5)
		(one.material as ShaderMaterial).set_shader_parameter(&"bright", glow * (bright + 0.9 * one.now) + 0.004)
		var lamp: SpotLight3D = one.lamp
		lamp.visible = one.now > 0.01
		if lamp.visible:
			lamp.light_energy = sun_energy * one.now
			lamp.basis = Basis.looking_at(-inside)
