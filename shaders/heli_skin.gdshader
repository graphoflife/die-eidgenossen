shader_type spatial;
render_mode cull_disabled;
// Skin of the helicopter "Bergdohle", painted by the place on it: dark blue like
// the bird, a yellow beak in front, one light line to the tail.

uniform vec3 blue : source_color = vec3(0.09, 0.17, 0.33);
uniform vec3 beak : source_color = vec3(0.98, 0.74, 0.12);
uniform vec3 light : source_color = vec3(0.93, 0.92, 0.88);

varying vec3 at;

#include "include/heli_panes.gdshaderinc"

void vertex() {
	at = VERTEX;
}

void fragment() {
	float pane = heli_panes(at);
	if (pane < 0.0) {
		discard;
	}
	// The beak runs back into a point along the side.
	float off = (at.z + 0.55) * 0.42 + abs(at.y - 1.02) * 0.9;
	float soft = max(fwidth(off), 0.002);
	vec3 tone = mix(beak, blue, smoothstep(-soft, soft, off));
	tone = mix(tone, light, smoothstep(soft, -soft, abs(off - 0.045) - 0.018) * step(at.z, 0.2));
	// The line that sweeps up to the tail.
	float up = at.y - (1.16 + 0.17 * at.z);
	float edge = max(fwidth(up), 0.002);
	tone = mix(tone, light, smoothstep(edge, -edge, abs(up) - 0.035) * smoothstep(0.1, 0.12, at.z));
	float rubber = smoothstep(0.024, 0.017, pane);
	ALBEDO = FRONT_FACING ? mix(tone, vec3(0.025), rubber) : vec3(0.20, 0.21, 0.23);
	ROUGHNESS = FRONT_FACING ? mix(0.28, 0.8, rubber) : 0.85;
	CLEARCOAT = FRONT_FACING ? 0.7 * (1.0 - rubber) : 0.0;
	CLEARCOAT_ROUGHNESS = 0.1;
}
