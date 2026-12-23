shader_type spatial;
// A cloud of tiny insects that dance in one place. Everything is calculated
// here, see scripts/life/insect_swarm.gd.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float insect_size = 0.011;
uniform vec3 box = vec3(1.5, 1.1, 1.5);
uniform vec3 color : source_color = vec3(0.6, 0.55, 0.4);
uniform float amount = 1.0;         // share of the cloud that is there
uniform bool around_light = false;
global uniform vec3 sky_ambient;
global uniform vec2 wind_vector;

varying float glint;

vec3 random3(float n) {
	return fract(sin(vec3(n * 12.99, n * 78.23, n * 37.72)) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	vec3 r = random3(id);
	vec3 q = random3(id + 71.0);
	float t = TIME;
	vec3 at;
	if (around_light) {
		// Uneven circles in front of the pane.
		float angle = t * mix(1.6, 3.4, r.x) * (q.x > 0.5 ? 1.0 : -1.0) + r.y * TAU;
		float wide = box.x * (0.25 + 0.75 * abs(sin(t * 0.7 * r.z + q.y * 9.0)));
		at = vec3(cos(angle) * wide, sin(angle * 1.3 + q.z * 6.0) * box.y * 0.6, sin(angle) * wide * 0.45 + 0.05);
	} else {
		// Quick up, slow sinking down, as mayflies do.
		float climb = fract(t * mix(0.35, 0.75, r.x) + q.x);
		float height = climb < 0.35 ? smoothstep(0.0, 0.35, climb) : 1.0 - (climb - 0.35) / 0.65;
		at = (vec3(r.y, 0.0, r.z) - 0.5) * box * (0.6 + 0.4 * sin(t * 0.3 + q.y * 9.0));
		at.y = (height * 0.55 + q.z * 0.45 - 0.5) * box.y;
		at.xz += 0.10 * vec2(sin(t * 1.9 + r.x * 30.0), cos(t * 1.6 + r.y * 30.0)) + wind_vector * 0.05 * sin(t * 0.4);
	}
	float there = smoothstep(q.x, q.x + 0.08, amount * 1.08);
	float beat = 0.3 + 0.9 * sin(t * 60.0 + r.x * 30.0);
	vec3 v = VERTEX * insect_size * mix(0.75, 1.25, r.z) * there;
	v = vec3(v.x * cos(beat), abs(v.x) * sin(beat), v.z);
	float turn = r.y * TAU + sin(t * 1.3 + r.z * 9.0) * 2.0;
	v.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * v.xz;
	glint = 0.55 + 0.45 * abs(sin(t * 11.0 + r.x * 50.0));
	VERTEX = at + v;
}

void fragment() {
	vec3 light = around_light ? vec3(1.0, 0.62, 0.30) * 0.9 : sky_ambient * (1.6 + 1.9 * glint);
	ALBEDO = color * light;
}
