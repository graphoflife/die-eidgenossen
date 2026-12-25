shader_type spatial;
// People beside a course, many copies of a few drawings. INSTANCE_CUSTOM: rgb =
// the colour of the coat, a = who it is (0 to 1), so that nobody moves alike.
// White parts of the drawing take the colour of the coat; alpha 1 = an arm and
// what it holds, which turns about the shoulder.
render_mode cull_disabled;
#include "include/sun_light.gdshaderinc"

const float SHOULDER = 0.215;
const float SHOULDER_HIGH = 1.38;

// 0 = they wait, 1 = they cheer.
instance uniform float cheer = 0.0;

varying vec3 world_pos;
varying flat vec3 coat;

void vertex() {
	float who = INSTANCE_CUSTOM.a;
	coat = INSTANCE_CUSTOM.rgb;
	float mine = clamp(cheer * 1.5 - who * 0.5, 0.0, 1.0);
	float beat = TIME * (8.0 + 4.0 * fract(who * 7.3)) + who * 40.0;
	// The arm with the bell shakes, the other waves only when it gets loud.
	float arm = COLOR.a;
	bool bell = VERTEX.x > 0.0;
	float raised = bell ? mix(0.30, 2.55, mine) + sin(beat * 1.6) * 0.32 * (0.12 + mine)
			: mine * step(0.35, fract(who * 13.7)) * (2.60 + sin(beat) * 0.30);
	float turn = raised * arm * sign(VERTEX.x);
	vec3 from = vec3(sign(VERTEX.x) * SHOULDER, SHOULDER_HIGH, 0.0);
	mat2 around = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = mix(VERTEX.xy, around * (VERTEX.xy - from.xy) + from.xy, arm);
	NORMAL.xy = mix(NORMAL.xy, around * NORMAL.xy, arm);
	// Weight from foot to foot, and hopping when the skier comes.
	VERTEX.x += sin(TIME * 0.9 + who * 30.0) * 0.03 * VERTEX.y;
	VERTEX.z += sin(TIME * 0.7 + who * 50.0) * 0.02 * VERTEX.y;
	VERTEX.y += abs(sin(beat * 0.5)) * 0.13 * mine * step(0.5, fract(who * 5.1));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float is_coat = step(0.97, min(COLOR.r, min(COLOR.g, COLOR.b)));
	ALBEDO = mix(COLOR.rgb, coat, is_coat);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float lit = light_reaches(world_pos);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? lit : 1.0) * max(dot(NORMAL, LIGHT), 0.0) / PI;
}
