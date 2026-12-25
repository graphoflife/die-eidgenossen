shader_type spatial;
// A round drill hole in rock, drawn on a flat sheet: one looks into a deep bore, whose wall shows the
// turns of the drill. Around it crushed pale stone and the soot of powder.
render_mode cull_back, depth_draw_never;

uniform float stain = 4.5;     // the sheet reaches so many radii
uniform float deep = 14.0;     // radii until nothing is seen any more
uniform float seed = 0.0;

float hash(float p) {
	return fract(sin(p * 91.7 + seed * 13.1) * 43758.5);
}

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * stain;
	float r = length(at);
	float angle = atan(at.y, at.x);
	float ragged = 1.0 + 0.05 * sin(angle * 5.0 + seed) + 0.04 * sin(angle * 11.0 + seed * 3.0);
	vec3 pale = vec3(0.62, 0.59, 0.53);
	if (r < ragged) {
		// Where does the look meet the wall of the bore? In radii.
		vec3 look = normalize(vec3(dot(-VIEW, TANGENT), dot(-VIEW, BINORMAL), dot(-VIEW, NORMAL)));
		vec2 way = vec2(look.x, -look.y) / max(-look.z, 0.05);
		float a = max(dot(way, way), 0.00001);
		float b = dot(at, way);
		float down = (-b + sqrt(max(b * b - a * (dot(at, at) - ragged * ragged), 0.0))) / a;
		vec2 meets = at + way * down;
		float turns = 0.8 + 0.2 * sin(down * 9.0 + atan(meets.y, meets.x));
		ALBEDO = pale * 0.55 * turns * exp(-down * 3.2 / deep * 2.0);
		AO = exp(-down * 0.35);
		AO_LIGHT_AFFECT = 1.0;
		ALPHA = 1.0;
	} else {
		float out_there = (r - 1.0) / (stain - 1.0);
		float rays = 0.55 + 0.45 * sin(angle * 9.0 + seed * 5.0) * sin(angle * 4.0 + seed * 2.0);
		float soot = smoothstep(0.75, 0.0, out_there + 0.25 * (1.0 - rays));
		float crushed = smoothstep(0.55, 0.0, r - ragged) ;
		ALBEDO = mix(vec3(0.035, 0.032, 0.03), pale, crushed);
		ALPHA = max(soot * 0.55, crushed * 0.85) * smoothstep(1.0, 0.8, r / stain);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
