shader_type spatial;
// A lake seen from the side through a pane of glass. UV = metres along, metres
// below the water; above it stands a hand's breadth of bare glass.
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 near_water : source_color = vec3(0.16, 0.42, 0.42);
uniform vec3 deep_water : source_color = vec3(0.02, 0.17, 0.24);
uniform float thickness = 0.16;  // light lost per metre

void fragment() {
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float through = max(VERTEX.z - behind.z / behind.w, 0.0);
	float wet = smoothstep(-0.01, 0.01, UV.y + 0.012 * sin(TIME * 1.3 + UV.x * 1.9) * sin(UV.x * 0.7 + TIME * 0.6));
	float hidden = 1.0 - exp(-through * thickness);
	float line = smoothstep(0.035, 0.0, abs(UV.y - 0.02));
	// The upper edge of the pane catches the light.
	float edge = smoothstep(0.03, 0.0, abs(UV.y + 0.205));
	ALBEDO = mix(mix(near_water, deep_water, clamp(hidden * 0.8 + UV.y * 0.08, 0.0, 1.0)), vec3(0.75, 0.88, 0.88), max(line * 0.6, edge));
	ALPHA = mix(0.05 + edge * 0.35, mix(0.24, 0.94, hidden) + line * 0.2, wet);
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
}
