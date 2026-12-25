shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The panes: the same skin as murmeli_skin.gdshader, only what that leaves open.

varying vec3 at;

#include "include/murmeli_panes.gdshaderinc"

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (car_panes(at) > 0.0) {
		discard;
	}
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = vec3(0.40, 0.52, 0.56);
	ALPHA = 0.16 + 0.45 * edge;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
}
