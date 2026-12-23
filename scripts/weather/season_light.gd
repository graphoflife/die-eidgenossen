class_name SeasonLight
extends RefCounted
## The colour of light and air in each season, multiplied onto the palette of
## the sky controller. Data only.

const TABLE: Dictionary = {
	# Washed clean by rain, cool and fresh.
	&"spring": {sun = Color(1.0, 1.0, 1.0), zenith = Color(1.0, 1.0, 1.0), horizon = Color(1.0, 1.0, 1.0),
		ambient = Color(1.0, 1.0, 1.0), haze = 1.0, veil = 0.55},
	# High white-gold sun, deep blue above, warm haze over the hay.
	&"summer": {sun = Color(1.06, 1.01, 0.92), zenith = Color(0.88, 0.96, 1.02), horizon = Color(1.04, 1.02, 0.97),
		ambient = Color(1.02, 1.0, 0.95), haze = 1.25, veil = 0.35},
	# Low amber sun through still, clear air.
	&"autumn": {sun = Color(1.10, 0.97, 0.80), zenith = Color(0.92, 0.94, 1.0), horizon = Color(1.06, 1.0, 0.92),
		ambient = Color(1.02, 0.98, 0.98), haze = 0.9, veil = 0.75},
	# Pale sun, glassy blue air, blue shadows on the snow.
	&"winter": {sun = Color(0.96, 1.0, 1.06), zenith = Color(0.95, 1.0, 1.0), horizon = Color(0.96, 1.0, 1.05),
		ambient = Color(0.66, 0.90, 1.24), haze = 0.75, veil = 0.45},
}


static func now() -> Dictionary:
	return TABLE[Season.current]
