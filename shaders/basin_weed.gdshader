shader_type spatial;
// Long leaves on the bed of a lake; they sway in slow waves. UV.y = 0 at the root.
render_mode cull_disabled;

uniform vec3 low : source_color = vec3(0.05, 0.17, 0.07);
uniform vec3 high : source_color = vec3(0.38, 0.58, 0.16);

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = UV.y;
	float beat = TIME * 0.9 + root.x * 0.7 + root.z * 0.5;
	VERTEX.x += (0.30 * sin(beat - t * 2.6) + 0.10) * t * t;
	VERTEX.z += 0.22 * cos(beat * 0.8 - t * 2.2) * t * t;
}

void fragment() {
	ALBEDO = mix(low, high, UV.y) * (0.85 + 0.15 * COLOR.r) * (1.0 - 0.25 * smoothstep(0.12, 0.0, abs(UV.x - 0.5)));
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.20, 0.30, 0.08) * UV.y;
}
