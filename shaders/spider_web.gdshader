shader_type spatial;
render_mode depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Webs full of dew. UV2.x of nothing: the kind comes with the instance.
// Instance custom: x = 0: wheel between stalks, 1: sheet in the grass, y = random, w = seen up to, metres.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
/** 0 = dry and nearly invisible, 1 = every thread hung with drops. */
uniform float dew = 1.0;

const float SPOKES = 26.0;
const float TURNS = 21.0;

varying flat float sheet;
varying flat float luck;
varying float near;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	sheet = INSTANCE_CUSTOM.x;
	luck = INSTANCE_CUSTOM.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	near = 1.0 - smoothstep(INSTANCE_CUSTOM.w * 0.55, INSTANCE_CUSTOM.w, distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	// The mats sag in the middle; the wheel trembles.
	if (sheet > 0.5) {
		VERTEX.y -= 0.0;
	} else {
		VERTEX += NORMAL * sin(TIME * 2.1 + luck * TAU) * 0.004 * (1.0 - length(UV * 2.0 - 1.0));
	}
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// A thread stays a thread: thinner than a pixel it gets fainter, not broken.
float thread(float away, float wide) {
	float pixel = fwidth(away);
	return clamp((wide + pixel - abs(away)) / max(pixel, 1e-5), 0.0, 1.0) * clamp(wide / max(pixel, 1e-5) * 2.0, 0.12, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float lines;
	float drops;
	if (sheet > 0.5) {
		float mesh = texture(noise_tex, q * 1.9 + luck * 5.0).r;
		float fine = texture(noise_tex, q * 6.0 + luck * 9.0).r;
		float edge = 1.0 - smoothstep(0.55, 0.95, length(q) + (texture(noise_tex, q * 0.35 + luck).r - 0.5) * 0.9);
		lines = edge * (0.16 + 0.55 * smoothstep(0.42, 0.62, mesh * 0.5 + fine * 0.5));
		drops = edge * smoothstep(0.62, 0.72, fine);
	} else {
		// Hub a little above the middle, as in life.
		vec2 p = q - vec2(0.0, -0.10);
		float r = length(p);
		float angle = atan(p.x, p.y) / TAU;
		float spoke = (abs(fract(angle * SPOKES + 0.5) - 0.5)) / SPOKES * TAU * r;
		float in_gap = fract(angle * SPOKES) - 0.5;
		// Threads hang straight between the spokes.
		float straight = r * (1.0 - 0.055 * (0.25 - in_gap * in_gap) * 4.0);
		float border = 0.80 + 0.09 * sin(angle * TAU * 3.0 + luck * 9.0) + 0.05 * sin(angle * TAU * 7.0);
		float turn = (straight * TURNS + angle);
		float ring = (abs(fract(turn + 0.5) - 0.5)) / TURNS;
		float spiral = thread(ring, 0.0045) * step(0.17, r) * step(r, border);
		float hub = thread(ring, 0.0035) * step(r, 0.085);
		float frame = thread(abs(r - border - 0.015), 0.006);
		// Long threads to the stalks.
		float mooring = thread((abs(fract(angle * 7.0 + 0.5 + luck) - 0.5)) / 7.0 * TAU * r, 0.006) * step(border, r) * step(max(abs(q.x), abs(q.y)), 0.99);
		lines = max(max(max(spiral, hub), max(thread(spoke, 0.0035) * step(r, border + 0.02), frame)), mooring);
		float bead = abs(fract(angle * SPOKES * 5.0 + floor(turn) * 0.37) - 0.5) * 2.0;
		drops = spiral * (1.0 - smoothstep(0.15, 0.45, bead));
	}
	float sparkle = pow(fract(sin(dot(floor(UV * 90.0), vec2(12.9, 78.2))) * 43758.5), 18.0);
	ALBEDO = vec3(0.62, 0.66, 0.70) * (1.0 + drops * 0.5);
	BACKLIGHT = vec3(0.55, 0.58, 0.60);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5 + 0.5 * sparkle;
	ALPHA = clamp(lines * mix(0.07, 0.72, dew) + drops * dew * 0.5, 0.0, 0.92) * near;
}
