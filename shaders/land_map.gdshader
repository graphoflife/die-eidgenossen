shader_type canvas_item;
// The big map from above: height colours, hill shading from the north-west, lakes.
uniform sampler2D heights : repeat_disable, filter_linear;
uniform sampler2D lakes : repeat_disable, filter_linear_mipmap;
uniform vec4 window = vec4(0.0, 0.0, 1.0, 1.0);   // corner and size of the visible part, 0-1

const float METRES = 65535.0 * 0.25;

void fragment() {
	vec2 at = window.xy + UV * window.zw;
	vec2 step = max(window.zw / 620.0, vec2(1.0 / 4096.0));
	float here = texture(heights, at).r * METRES;
	float east = texture(heights, at + vec2(step.x, 0.0)).r * METRES;
	float south = texture(heights, at + vec2(0.0, step.y)).r * METRES;
	float metres = step.x * 4096.0 * 25.0;
	vec3 n = normalize(vec3(here - east, metres * 0.45, here - south));
	float light = 0.35 + 0.75 * max(dot(n, normalize(vec3(-0.6, 0.9, -0.6))), 0.0);
	vec3 land = mix(vec3(0.42, 0.52, 0.26), vec3(0.62, 0.60, 0.38), smoothstep(450.0, 1300.0, here));
	land = mix(land, vec3(0.60, 0.56, 0.50), smoothstep(1500.0, 2200.0, here));
	land = mix(land, vec3(0.93, 0.94, 0.96), smoothstep(2500.0, 3100.0, here));
	COLOR = vec4(mix(land * light, vec3(0.24, 0.44, 0.58), smoothstep(0.35, 0.6, texture(lakes, at).r)), 1.0);
}
