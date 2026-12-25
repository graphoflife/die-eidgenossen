shader_type spatial;
// Darkness inside a passage under the rock. A box around the passage multiplies the finished
// picture: rock, people, water, whatever stands inside gets as much light as finds its way there
// from the openings and from lamps. Everything outside stays as it is. See cave_gloom.gd.
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
const int MOST = 20;
uniform vec4 spots[MOST];        // x, z, metres along the passage, half width
uniform vec2 heights[MOST];      // floor, ceiling
uniform int count = 0;
uniform vec2 opens;              // the rock begins and ends at so many metres along
uniform vec2 reaches;            // how far daylight finds its way in from both ends, metres; 0 = closed
uniform vec3 shimmer;            // metres along, strength, reach: a pale light in between
uniform vec4 lamps[4];           // place, reach
uniform float darkest = 0.03;     // seen from outside
uniform vec2 accustomed = vec2(0.75, 0.42);   // for eyes inside: in the air, under water
uniform float inside = 0.0;       // 1 = the eyes have got used to the dark
uniform float water_level = -1000.0;
uniform vec3 rock_tint = vec3(0.50, 0.90, 1.55);   // on brown rock: blue-grey
uniform vec3 water_tint = vec3(1.0, 0.85, 0.72);  // on blue water: grey

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	float best = 1e6;
	float along = 0.0;
	float wide = 0.0;
	vec2 between = vec2(0.0);
	for (int i = 0; i < count - 1; i++) {
		vec2 way = spots[i + 1].xy - spots[i].xy;
		float part = clamp(dot(p.xz - spots[i].xy, way) / dot(way, way), 0.0, 1.0);
		float off = distance(p.xz, spots[i].xy + way * part);
		if (off < best) {
			best = off;
			along = mix(spots[i].z, spots[i + 1].z, part);
			wide = mix(spots[i].w, spots[i + 1].w, part);
			between = mix(heights[i], heights[i + 1], part);
		}
	}
	if (best > wide + 2.2 || p.y > between.y + mix(1.6, 4.5, smoothstep(5.0, 9.0, min(along - opens.x, opens.y - along))) || p.y < between.x - 2.0 || along <= opens.x || along >= opens.y) {
		discard;
	}
	float day = exp(-(along - opens.x) / max(reaches.x, 0.01));
	if (reaches.y > 0.0) {
		day = max(day, exp(-(opens.y - along) / reaches.y));
	}
	// Light from the far end is not seen through all that water.
	day *= mix(1.0, smoothstep(24.0, 12.0, distance(p, CAMERA_POSITION_WORLD)), smoothstep(-0.2, 1.0, water_level - p.y) * smoothstep(2.0, 11.0, min(along - opens.x, opens.y - along)));
	float apart = (along - shimmer.x) / max(shimmer.z, 0.01);
	// Only whoever is in the dark already sees the pale light.
	day = max(day, shimmer.y * smoothstep(17.0, 9.0, distance(p, CAMERA_POSITION_WORLD)) * exp(-apart * apart));
	float warm = 0.0;
	for (int i = 0; i < 4; i++) {
		if (lamps[i].w > 0.0) {
			float near = clamp(1.0 - distance(p, lamps[i].xyz) / lamps[i].w, 0.0, 1.0);
			warm = max(warm, near * near);
		}
	}
	// Beside the opening the darkness ends softly, not with the edge of the trench.
	float beside = smoothstep(wide + 0.6, wide + 2.2, best) * smoothstep(4.0, 1.0, min(along - opens.x, opens.y - along));
	day = mix(day, 1.0, beside);
	float used_to = mix(accustomed.x, accustomed.y, smoothstep(-0.2, 1.0, water_level - p.y));
	float light = max(day, mix(darkest, used_to, inside));
	// The rock is warm by itself: little light from outside is the blue of the sky.
	vec3 tint = mix(mix(rock_tint, water_tint, smoothstep(0.0, 1.5, water_level - p.y)), vec3(1.0), smoothstep(0.35, 1.0, day));
	ALBEDO = max(light * tint, vec3(warm));
}
