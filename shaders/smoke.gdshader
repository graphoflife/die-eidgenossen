shader_type spatial;
// One puff per instance: rises, drifts with the wind, grows and thins out.
// Instance custom: x = place in the cycle, y, z = random.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float life_seconds = 11.0;
uniform float rise = 9.0;
uniform float strength = 0.30;
// Size of the puffs, and the colour of a large fire on their underside.
uniform float broad = 1.0;
uniform vec3 lit_from_below : source_color = vec3(0.0);
global uniform vec2 wind_vector;
global uniform vec3 sky_ambient;

varying float life;
varying float seed;

void vertex() {
	life = fract(TIME / life_seconds + INSTANCE_CUSTOM.x);
	seed = INSTANCE_CUSTOM.y;
	float wind = length(wind_vector);
	vec3 p = MODEL_MATRIX[3].xyz;
	p.y += rise * pow(life, 0.75) / (1.0 + wind * 0.10);
	// Slow at the roof, carried off further up.
	p.xz += wind_vector * life_seconds * pow(life, 1.5) * 0.42;
	p.xz += (vec2(INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z) - 0.5) * (0.6 + 2.4 * life) * broad;
	float size = mix(0.45, 3.4, pow(life, 0.8)) * mix(0.8, 1.2, INSTANCE_CUSTOM.z) * broad;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	VERTEX = p + (right * (UV.x - 0.5) + up * (0.5 - UV.y)) * size * 2.0;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.22 + vec2(seed * 7.0, life * 0.25 + seed)).r;
	float body = smoothstep(1.0, 0.15, length(q) + (n - 0.5) * 1.1);
	ALBEDO = sky_ambient * vec3(1.75, 1.75, 1.85) + lit_from_below * pow(1.0 - life, 2.6) * (0.35 + n);
	ALPHA = body * strength * smoothstep(0.0, 0.06, life) * pow(1.0 - life, 1.4);
}
