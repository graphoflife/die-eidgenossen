// Valley fog: even below its top, thinning quickly above.
const float FOG_SOFTNESS = 9.0;

float fog_at_height(float y, float top) {
	return y < top ? 1.0 : exp(-(y - top) / FOG_SOFTNESS);
}

float fog_integral(float y, float top) {
	return y < top ? y - top : FOG_SOFTNESS * (1.0 - exp(-(y - top) / FOG_SOFTNESS));
}

// Mean fog between two heights.
float fog_mean(float y0, float y1, float top) {
	float dy = y1 - y0;
	if (abs(dy) < 0.05) {
		return fog_at_height(y0, top);
	}
	return (fog_integral(y1, top) - fog_integral(y0, top)) / dy;
}
