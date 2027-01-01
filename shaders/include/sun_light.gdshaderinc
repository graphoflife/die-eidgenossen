// Sun and moon light that mountains can block at any distance, dimmed by
// drifting clouds. The map comes from mountain_shadow.gd.
#ifndef SUN_LIGHT_KNOWN
#define SUN_LIGHT_KNOWN
global uniform sampler2D mountain_shadow : repeat_disable, filter_linear;
global uniform float mountain_shadow_reach;
// The same for the whole view, coarser. Reach 0 = there is none.
global uniform sampler2D mountain_shadow_wide : repeat_disable, filter_linear;
global uniform float mountain_shadow_wide_reach;
const float SHADOW_EDGE = 9.0;  // soft border, metres of height

// 0 = in the shadow of a mountain, 1 = lit.
float light_reaches(vec3 p) {
	if (mountain_shadow_wide_reach > 0.0 && max(abs(p.x), abs(p.z)) > mountain_shadow_reach * 0.97) {
		vec2 far = textureLod(mountain_shadow_wide, p.xz / mountain_shadow_wide_reach * 0.5 + 0.5, 0.0).rg;
		return smoothstep(far.r * 1000.0 - SHADOW_EDGE * 6.0, far.r * 1000.0 + SHADOW_EDGE, p.y) * far.g;
	}
	vec2 found = textureLod(mountain_shadow, p.xz / mountain_shadow_reach * 0.5 + 0.5, 0.0).rg;
	float edge = found.r * 1000.0;
	return smoothstep(edge - SHADOW_EDGE, edge, p.y) * found.g;
}
#endif
