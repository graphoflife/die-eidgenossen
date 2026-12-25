shader_type spatial;
// The bright head of the line on a journey: a spark with a soft halo.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, blend_add, skip_vertex_transform;
uniform float strength = 1.0;
uniform float pixels = 58.0;
uniform vec3 light : source_color = vec3(1.0, 0.80, 0.45);
varying vec2 at;

void vertex() {
	at = UV * 2.0 - 1.0;
	vec4 here = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0));
	here.xy += vec2(at.x * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, -at.y) * pixels / 540.0 * here.w;
	POSITION = here;
}

void fragment() {
	float r = length(at);
	float breath = 0.92 + 0.08 * sin(TIME * 3.1);
	float halo = pow(max(1.0 - r, 0.0), 3.0) * 0.55 * breath;
	float spark = smoothstep(0.17, 0.09, r);
	ALBEDO = light * halo + vec3(1.0, 0.95, 0.84) * spark * 2.0;
	ALPHA = strength;
}
