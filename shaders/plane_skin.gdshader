shader_type spatial;
render_mode cull_disabled;
// Skin of the small aeroplane, painted by the place on it: panes are cut out,
// a coloured flash runs from the nose to the tail.

// The same as in aeroplane_body.gd.
uniform vec3 above : source_color = vec3(0.97, 0.72, 0.10);
uniform vec3 below : source_color = vec3(0.93, 0.89, 0.78);
uniform vec3 flash : source_color = vec3(0.06, 0.36, 0.27);
/** Height of the flash at z = 0, its rise per metre, half its width at the nose and what it loses per metre. */
uniform vec4 line = vec4(1.08, 0.085, 0.085, 0.012);

varying vec3 at;

#include "include/plane_panes.gdshaderinc"

void vertex() {
	at = VERTEX;
}

void fragment() {
	float pane = panes(at);
	if (pane < 0.0) {
		discard;
	}
	float off = at.y - line.x - line.y * at.z;
	float wide = line.z - line.w * at.z;
	float soft = max(fwidth(off), 0.002);
	vec3 tone = mix(below, above, smoothstep(-soft, soft, off));
	tone = mix(tone, flash, smoothstep(soft, -soft, abs(off) - wide));
	// A thin light line above it, and dark rubber around the panes.
	tone = mix(tone, below, smoothstep(soft, -soft, abs(off - wide - 0.035) - 0.010));
	float rubber = smoothstep(0.022, 0.016, pane);
	ALBEDO = FRONT_FACING ? mix(tone, vec3(0.03), rubber) : vec3(0.34, 0.30, 0.24);
	ROUGHNESS = mix(0.52, 0.8, rubber);
	SPECULAR = 0.3;
	CLEARCOAT = 0.12 * (1.0 - rubber);
	CLEARCOAT_ROUGHNESS = 0.35;
	if (!FRONT_FACING) {
		ROUGHNESS = 0.85;
		CLEARCOAT = 0.0;
	}
}
