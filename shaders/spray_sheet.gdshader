shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Water thrown up beside a fast hull: a sheet that tears into drops towards its
// edge. UV.x runs from the bow back, UV.y from the hull to the edge.

uniform float strength = 0.0;
uniform float seconds = 0.0;
uniform float side = 1.0;
uniform float high = 0.55;
uniform float broad = 1.5;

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
	float back = UV.x;
	float out_ = UV.y;
	float grown = smoothstep(0.0, 0.35, back);
	float arc = 4.0 * out_ * (1.0 - out_ * 0.72);
	float ragged = 0.75 + 0.5 * soft(vec2(back * 7.0 - seconds * 9.0, out_ * 2.0));
	VERTEX.x += side * out_ * broad * grown * (0.35 + 0.65 * strength);
	VERTEX.y += arc * high * grown * strength * ragged * (1.0 - 0.55 * smoothstep(0.6, 1.0, back));
	VERTEX.z += out_ * 0.9;
	NORMAL = normalize(vec3(-side * 0.4, 1.0, 0.0));
}

void fragment() {
	vec2 at = vec2(UV.x * 9.0 - seconds * 12.0, UV.y * 4.5 - seconds * 2.5);
	float lumps = soft(at) * 0.6 + soft(at * 2.7 + 5.0) * 0.4;
	float torn = smoothstep(UV.y * 0.75 + 0.05, UV.y * 0.75 + 0.30, lumps + 0.18);
	float ends = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.72, UV.x);
	ALBEDO = mix(vec3(0.62, 0.84, 0.86), vec3(0.97, 0.99, 1.0), smoothstep(0.25, 0.6, lumps + UV.y * 0.3));
	ALPHA = torn * ends * smoothstep(0.02, 0.35, strength) * 0.92;
	ROUGHNESS = 0.5;
}
