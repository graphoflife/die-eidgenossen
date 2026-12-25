shader_type spatial;
// Floor and shapes of the lab: one plain tone with a fine grid in metres, on
// every side of a shape. Lines fade before they flicker.

uniform vec3 tone : source_color = vec3(0.86, 0.87, 0.88);
uniform vec3 line_tone : source_color = vec3(0.62, 0.66, 0.70);
// Strength of the lines every metre and every five metres.
uniform vec2 lines = vec2(0.35, 0.85);
uniform float glow = 0.0;
// Every side has a brightness of its own, so that white stands clear of white:
// front, left and right, and how dark it gets where a shape meets the floor.
uniform vec3 sides = vec3(0.80, 0.62, 0.62);

// Under the real sky, set by LabParts.air().
uniform float open_air = 0.0;
uniform float dark = 0.0;
uniform float is_sign = 0.0;
global uniform float wetness;
#include "include/snow.gdshaderinc"

varying vec3 at;
varying vec3 side;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
}

float grid(vec2 p, float every, float wide) {
	vec2 cell = p / every;
	vec2 blur = fwidth(cell);
	vec2 half_line = max(vec2(wide / every * 0.5), blur * 0.5);
	vec2 near = abs(fract(cell - 0.5) - 0.5);
	vec2 line = 1.0 - smoothstep(half_line - blur * 0.5, half_line + blur * 0.8, near);
	// A line thinner than a pixel is drawn one pixel wide, but paler.
	line *= clamp(vec2(wide / every) / max(blur, vec2(1e-5)), 0.0, 1.0);
	line *= 1.0 - smoothstep(0.2, 0.6, blur);
	return max(line.x, line.y);
}

void fragment() {
	vec2 p = side.y > 0.6 ? at.xz : (side.x > side.z ? at.zy : at.xy);
	float drawn = max(grid(p, 1.0, 0.018) * lines.x, grid(p, 5.0, 0.045) * lines.y);
	float shade = side.y > 0.6 ? 1.0 : (side.x > side.z ? sides.y : sides.x);
	if (side.y <= 0.6) {
		shade *= mix(sides.z, 1.0, smoothstep(0.0, 0.30, at.y));
	}
	// The real sun is stronger than the lamp of the lab, and it makes its own shade.
	vec3 color = mix(tone, line_tone, drawn) * mix(vec3(shade * 0.72), mix(vec3(0.56, 0.62, 0.72), vec3(0.8), is_sign), open_air);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	if (open_air > 0.5 && side.y > 0.6) {
		// Water stands in flat, wide puddles; thin snow leaves the lines to be seen.
		float patch_here = 0.5 + 0.25 * (sin(at.x * 0.83 + 1.7 * sin(at.z * 0.41)) + sin(at.z * 0.67 + 1.3 * sin(at.x * 0.29)));
		float snow = fresh_snow(max(at.y, 0.0));
		float wet = wetness * (1.0 - snow);
		color *= 1.0 - 0.38 * wet;
		ROUGHNESS = mix(ROUGHNESS, mix(0.30, 0.06, smoothstep(0.35, 0.65, patch_here)), wet);
		SPECULAR = mix(SPECULAR, 0.6, wet);
		float white = smoothstep(patch_here * 0.6, patch_here * 0.6 + 0.35, snow) * (1.0 - 0.75 * is_sign);
		color = mix(color, SNOW_COLOR * 1.22 * (1.0 - 0.30 * drawn), white);
		ROUGHNESS = mix(ROUGHNESS, 0.85, white);
	}
	ALBEDO = color;
	EMISSION = tone * (glow + dark * is_sign * mix(0.22, 0.75, step(0.01, glow))) + line_tone * drawn * dark * 0.10 * (1.0 - is_sign);
}
