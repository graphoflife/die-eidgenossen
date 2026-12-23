// One wind for everything that moves. The weather system sets both globals.
// Never multiply TIME by the wind speed: the longer the game runs, the further
// everything would jump when the wind changes. Rhythms stay the same, only how
// far things move follows the wind.
global uniform vec2 wind_vector;
global uniform vec2 wind_travel;

// 0-1 gust strength. Gusts are patches of noise that travel with the air.
float gust_at(vec2 xz, sampler2D noise) {
	float g = textureLod(noise, (xz - wind_travel * 1.5) * 0.0065, 0.0).r;
	return smoothstep(0.28, 0.72, g);
}

// Slow swinging that never repeats exactly, -1 to 1. pace = radians per second.
float swing(float pace, float phase) {
	return 0.62 * sin(TIME * pace + phase) + 0.38 * sin(TIME * pace * 1.618 + phase * 2.3 + 1.0);
}
