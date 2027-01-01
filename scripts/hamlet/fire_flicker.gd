class_name FireFlicker
extends RefCounted
## How open light lives: softly in brightness and colour, never in its place. A
## light that moves makes all shadows of a room jump. The same for hearths, camp
## fires, candles and lanterns.

## Between about 1 - much and 1 + much, slow waves that never fall into step.
static func brightness(seconds: float, much: float) -> float:
	return 1.0 + much * (0.45 * sin(seconds * 2.3) + 0.33 * sin(seconds * 3.9 + 1.0) + 0.22 * sin(seconds * 6.1 + 2.4))


## A little redder when it burns low.
static func color(usual: Color, bright: float) -> Color:
	var low: float = clampf((1.0 - bright) * 0.9, -0.12, 0.12)
	return Color(usual.r, usual.g * (1.0 - low), usual.b * (1.0 - 2.0 * low))
