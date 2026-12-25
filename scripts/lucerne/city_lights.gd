extends Node
## Lights the window panes of the town in the evening and puts them out at night.

@export var lit_from: float = 18.0
@export var lit_until: float = 21.6
@export var brightness: float = 0.75


func _process(_delta: float) -> void:
	var hour: float = DayClock.april_hour()
	# Rain clouds make people light their lamps earlier.
	var early: float = 1.2 * Weather.current.cloud_cover * Weather.current.precipitation
	var evening: float = smoothstep(lit_from - early, lit_from - early + 0.8, hour) * (1.0 - smoothstep(lit_until, lit_until + 1.2, hour))
	var morning: float = smoothstep(4.6, 5.2, hour) * (1.0 - smoothstep(6.0, 6.8, hour)) * 0.6
	var late: float = 0.12 * (1.0 - smoothstep(5.0, 6.0, hour) + smoothstep(21.6, 22.8, hour))
	var light: float = brightness * maxf(maxf(evening, morning), late)
	BuildingParts.material().set_shader_parameter(&"window_light", light)
	if ModernParts.in_use():
		ModernParts.material().set_shader_parameter(&"window_light", light)
