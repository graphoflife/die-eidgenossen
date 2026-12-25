shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;
// A ball of fire that boils, turns from white to orange to soot, and is eaten
// away in holes instead of fading like glass.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float age = 0.0;    // 0 = begins, 1 = gone
uniform float swell = 0.30;

varying vec3 ball;

float boil(vec3 p) {
	vec3 w = abs(normalize(p));
	w /= w.x + w.y + w.z;
	vec2 up = vec2(0.0, age * 0.35);
	return texture(noise_tex, p.zy * 0.45 + up).r * w.x + texture(noise_tex, p.xz * 0.45 + 0.3).r * w.y + texture(noise_tex, p.xy * 0.45 + up + 0.6).r * w.z;
}

void vertex() {
	ball = VERTEX;
	VERTEX *= 1.0 + swell * (boil(ball) * 2.0 - 1.0);
}

void fragment() {
	float n = boil(ball * 1.7);
	float hot = clamp(1.25 - age * 1.7 + (n - 0.5) * 1.6, 0.0, 1.0);
	vec3 soot = vec3(0.10, 0.075, 0.06);
	vec3 fire = vec3(1.0, 0.30, 0.03);
	vec3 heart = vec3(1.0, 0.88, 0.45);
	vec3 c = mix(soot, fire, smoothstep(0.05, 0.40, hot));
	c = mix(c, heart, smoothstep(0.45, 0.85, hot));
	ALBEDO = c * mix(1.0, 2.2, hot);
	if (n < smoothstep(0.35, 1.0, age) * 1.05 - 0.05) {
		discard;
	}
}
