shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Waves and foam behind a boat, see boat_wake.gd. COLOR.r: foam, COLOR.a: how
// much there is. The foam lies still on the water and dissolves into flakes.

varying vec2 at;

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
	at = mod((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, 512.0);
}

void fragment() {
	float lumps = soft(at * 2.6) * 0.55 + soft(at * 6.7 + 3.0) * 0.45;
	float foam = COLOR.r * COLOR.a;
	float flakes = smoothstep(1.0 - foam, 1.22 - foam, lumps + 0.12);
	ALBEDO = mix(vec3(0.02, 0.19, 0.20), vec3(0.96, 0.98, 1.0), flakes);
	ALPHA = max(flakes * 0.95, COLOR.a * (1.0 - COLOR.r) * 0.45);
	ROUGHNESS = mix(0.12, 0.9, flakes);
	SPECULAR = mix(0.5, 0.1, flakes);
}
