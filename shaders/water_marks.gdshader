shader_type spatial;
// Rings and wakes on water: thin light crests with a dark trough beside them.
// Instance custom: x = age 0-1, y = strength, z = 0 ring, 1 wake.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform vec3 sky_ambient;

varying vec4 mark;

void vertex() {
	mark = INSTANCE_CUSTOM;
}

float crest(float d, float wide) {
	return exp(-d * d / (wide * wide));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = mark.x;
	float light = 0.0;
	float dark = 0.0;
	if (mark.z < 0.5) {
		float r = length(p);
		for (int i = 0; i < 3; i++) {
			float radius = max(age * 1.15 - float(i) * 0.17, 0.0) * 0.86;
			float fade = smoothstep(0.0, 0.05, radius) * (1.0 - 0.28 * float(i));
			light += crest(r - radius, 0.022) * fade;
			dark += crest(r - radius + 0.05, 0.028) * fade;
		}
		light *= smoothstep(1.0, 0.85, r);
	} else {
		// Two short waves that run outwards from the middle line.
		float out_there = 0.12 + age * 0.62;
		float ends = smoothstep(1.0, 0.2, abs(p.y));
		light = crest(abs(p.x) - out_there - p.y * 0.30, 0.05) * ends;
		dark = crest(abs(p.x) - out_there - p.y * 0.30 + 0.10, 0.07) * ends;
	}
	float fade = pow(1.0 - age, 1.4) * mark.y;
	float total = light + dark * 0.55;
	ALBEDO = mix(sky_ambient * 0.25, sky_ambient * 2.6 + 0.03, light / max(total, 0.001));
	ALPHA = clamp(total * fade * 0.55, 0.0, 0.75);
}
