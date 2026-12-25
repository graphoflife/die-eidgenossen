shader_type spatial;
render_mode cull_disabled;
// Varnished mahogany of a small boat: planks along z with pale seams, grain, a
// white line at the water and dark red below it.

uniform vec3 wood : source_color = vec3(0.42, 0.135, 0.045);
uniform vec3 wood_light : source_color = vec3(0.66, 0.27, 0.09);
uniform vec3 seam_color : source_color = vec3(0.86, 0.76, 0.56);
uniform vec3 below : source_color = vec3(0.34, 0.05, 0.035);
// Deck: planks side by side. Hull: planks above each other, seams hardly to be seen.
uniform bool deck = false;
uniform float plank = 0.105;

varying vec3 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float across = (deck ? abs(at.x) : at.y) / plank;
	float one = floor(across);
	float in_plank = fract(across);
	float grain = soft(vec2(across * 9.0 + soft(vec2(at.z * 1.3, one)) * 3.0, at.z * 1.6 + one * 7.0));
	grain = mix(grain, soft(vec2(across * 31.0, at.z * 5.0)), 0.35);
	vec3 tone = mix(wood, wood_light, 0.20 + 0.55 * grain) * (0.86 + 0.28 * hash(vec2(one, 3.0)));
	float px = fwidth(across);
	float half_seam = deck ? 0.045 : 0.018;
	float seam = 1.0 - smoothstep(half_seam, half_seam + px * 1.5, min(in_plank, 1.0 - in_plank));
	seam *= smoothstep(0.7, 0.2, px);
	tone = mix(tone, deck ? seam_color : wood * 0.35, seam * (deck ? 0.9 : 0.55));
	float shine = 1.0;
	if (!deck) {
		float line = fwidth(at.y);
		tone = mix(vec3(0.90, 0.87, 0.78), tone, smoothstep(0.085 - line, 0.085 + line, at.y));
		tone = mix(below, tone, smoothstep(0.03 - line, 0.03 + line, at.y));
		shine = smoothstep(0.0, 0.1, at.y);
	}
	ALBEDO = tone;
	ROUGHNESS = mix(0.45, 0.24, shine);
	SPECULAR = 0.55;
	CLEARCOAT = 0.8 * shine;
	CLEARCOAT_ROUGHNESS = 0.05;
}
