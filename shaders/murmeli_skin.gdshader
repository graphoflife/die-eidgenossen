shader_type spatial;
render_mode cull_disabled;
// Skin of the small electric car "Murmeli", painted by the place on it: warm red
// below, a dark roof, round openings for the wheels, a thin line of light at both ends.

uniform vec3 paint : source_color = vec3(0.86, 0.23, 0.17);
uniform vec3 dark : source_color = vec3(0.075, 0.08, 0.09);
/** z of the front and of the rear wheels, height of the hubs, radius of the openings. */
uniform vec4 houses = vec4(-1.24, 1.22, 0.33, 0.405);
/** 1 while somebody drives: the lamps shine. */
uniform float awake = 0.0;
/** 1 while it brakes. */
uniform float brakes = 0.0;

varying vec3 at;

#include "include/murmeli_panes.gdshaderinc"

void vertex() {
	at = VERTEX;
}

float line(float off, float half_wide) {
	float soft = max(fwidth(off), 0.0015);
	return smoothstep(half_wide + soft, half_wide - soft, abs(off));
}

void fragment() {
	float x = abs(at.x);
	float house = min(distance(at.zy, houses.xz), distance(at.zy, houses.yz)) - houses.w;
	float pane = car_panes(at);
	if (pane < 0.0 || house < 0.0 && x > 0.50) {
		discard;
	}
	float soft = max(fwidth(at.y), 0.002);
	vec3 tone = paint;
	// Dark above the panes, and rubber around the wheels and along the sill.
	tone = mix(tone, dark, smoothstep(1.462 - soft, 1.462 + soft, at.y));
	float sill = min(at.y - 0.335, house - 0.045);
	float plain = smoothstep(soft, -soft, sill);
	tone = mix(tone, dark * 1.6, plain);
	// Joints of the doors and of the lids.
	float door = max(line(at.z + 0.80, 0.004), line(at.z - 0.37, 0.004)) * step(0.36, at.y) * step(at.y, 1.03) * step(0.6, x);
	float bonnet = line(x - 0.60, 0.004) * step(at.z, -1.02) * step(0.86, at.y);
	tone = mix(tone, dark, max(door, bonnet) * 0.85);
	// A handle that lies flush.
	tone = mix(tone, dark, line(at.y - 0.93, 0.012) * line(at.z - 0.22, 0.08) * step(0.6, x));
	float rubber = smoothstep(0.022, 0.015, pane);
	tone = mix(tone, dark, rubber);
	// Lamps: a thin line across, thicker outside.
	float front = step(at.z, -1.55) * line(at.y - 0.735, 0.010 + 0.030 * smoothstep(0.42, 0.50, x));
	float rear = step(1.50, at.z) * line(at.y - 0.88, 0.012 + 0.030 * smoothstep(0.44, 0.52, x));
	tone = mix(tone, vec3(0.92, 0.93, 0.95), front);
	tone = mix(tone, vec3(0.55, 0.02, 0.02), rear);
	// A narrow mouth low in front.
	float mouth = max(abs(at.y - 0.425) - 0.030, x - 0.44);
	tone = mix(tone, dark, smoothstep(soft, -soft, mouth) * step(at.z, -1.7));
	bool outside = FRONT_FACING;
	ALBEDO = outside ? tone : vec3(0.05);
	EMISSION = outside ? front * vec3(1.0, 0.97, 0.90) * (0.12 + 1.6 * awake) + rear * vec3(1.0, 0.04, 0.03) * (0.10 + 0.6 * awake + 2.2 * brakes) : vec3(0.0);
	ROUGHNESS = outside ? mix(0.30, 0.75, max(plain, rubber)) : 0.9;
	SPECULAR = 0.45;
	CLEARCOAT = outside ? 0.5 * (1.0 - max(plain, rubber)) : 0.0;
	CLEARCOAT_ROUGHNESS = 0.12;
}
