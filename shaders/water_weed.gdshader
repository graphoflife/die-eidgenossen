shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_disabled;
// Pondweed and stonewort on the bed of a lake: long leaves that lean and sway
// in a slow swell. UV.y = 0 at the root, 1 at the tip. Instance custom:
// x = tone, y = random.
varying float up;
varying vec3 own;

void vertex() {
	up = UV.y;
	own = INSTANCE_CUSTOM.rgb;
	float t = TIME * 0.7 + NODE_POSITION_WORLD.x + VERTEX.x * 0.35 + own.y * 5.0;
	float lean = up * up;
	VERTEX.x += lean * (0.34 * sin(t) + 0.10 * sin(t * 2.3 + UV.y * 5.0));
	VERTEX.z += lean * (0.26 * cos(t * 0.8 + 1.0) + 0.08 * sin(t * 1.9 + UV.y * 6.0));
}

void fragment() {
	vec3 root = vec3(0.030, 0.055, 0.018);
	vec3 tip = mix(vec3(0.115, 0.290, 0.050), vec3(0.270, 0.250, 0.055), own.x);
	ALBEDO = mix(root, tip, up) * (0.8 + 0.4 * own.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = tip * 0.5;
	ROUGHNESS = 0.8;
}
