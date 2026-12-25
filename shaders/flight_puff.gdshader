shader_type spatial;
// A small fair-weather cloud seen from above: white heaps with torn edges, lit
// by the sun, darker on the other side. INSTANCE_CUSTOM: x, y = place in the
// noise, z = how much of it shows, w = size in metres.
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform vec3 sun_dir;
uniform vec3 bright;
uniform vec3 shade;
uniform float strength = 1.0;
varying vec2 at;
varying vec4 own;
varying vec2 to_sun;

void vertex() {
	at = UV * 2.0 - 1.0;
	own = INSTANCE_CUSTOM;
	vec3 middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX = middle + vec3(at.x, -at.y * 0.55, 0.0) * own.w;
	NORMAL = vec3(0.0, 0.0, 1.0);
	vec3 sun = mat3(VIEW_MATRIX) * sun_dir;
	to_sun = vec2(sun.x, -sun.y);
	to_sun /= max(length(to_sun), 0.3);
}

float heap(vec2 p) {
	vec2 uv = p * 0.17 + own.xy;
	float lumps = textureLod(noise_tex, uv, 0.0).r * 0.55 + textureLod(noise_tex, uv * 2.7 + 0.3, 0.0).r * 0.30 + textureLod(noise_tex, uv * 7.1 + 0.6, 0.0).r * 0.15;
	float r = length(p * vec2(1.0, 1.25));
	return lumps * 1.5 - 0.42 - r * r * 0.95;
}

void fragment() {
	float here = heap(at);
	float body = smoothstep(-0.01, 0.44, here);
	if (body * own.z < 0.004) {
		discard;
	}
	float towards = heap(at + to_sun * 0.16);
	float lit = clamp(0.66 + (here - towards) * 1.7, 0.0, 1.0);
	ALBEDO = mix(shade, bright, lit);
	ALPHA = body * own.z * strength * 0.93;
}
