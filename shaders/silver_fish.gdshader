shader_type spatial;
// Small silver fish in a shoal: dark back, bright flank that flashes when it turns to the light.
// UV.x = head to tail, UV.y = back to belly. Instance custom: x = beat, y = tint.
render_mode cull_disabled;

uniform float beat = 13.0;
uniform float flash = 1.5;
varying float glint;

void vertex() {
	float t = UV.x;
	VERTEX.x += 0.035 * sin(TIME * beat + INSTANCE_CUSTOM.x * 6.283 - t * 3.0) * t * t;
	vec3 side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// The light falls from above: a flank that leans up to it lights up for a moment.
	glint = smoothstep(0.55, 0.95, sin(TIME * 1.7 + INSTANCE_CUSTOM.x * 40.0 + side.x * 2.0 + side.z * 3.0)) * smoothstep(-0.5, 0.3, side.y);
}

void fragment() {
	vec3 back = vec3(0.10, 0.20, 0.24);
	vec3 flank = vec3(0.70, 0.86, 0.95);
	vec3 body = mix(back, flank, smoothstep(0.12, 0.42, UV.y));
	// The eye.
	body *= 1.0 - 0.9 * smoothstep(0.022, 0.014, distance(vec2(UV.x, UV.y * 0.35), vec2(0.07, 0.13)));
	ALBEDO = body;
	METALLIC = 0.2;
	ROUGHNESS = 0.35;
	EMISSION = flank * (0.05 + 0.22 * smoothstep(0.12, 0.42, UV.y) + glint * flash);
}
