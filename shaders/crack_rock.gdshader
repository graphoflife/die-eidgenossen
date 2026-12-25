shader_type spatial;
// A crack through the roof of a cave, drawn on a sheet just below the rock: one looks up between its two
// broken walls, lit from above, to a strip of sky. UV = share of the way along the crack, metres aside.
// Drawn after the darkness of the cave, like crack_light.gdshader. See valley_hall.gd.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "include/sky_gradient.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform vec3 sun_dir;
uniform float strength = 1.0;      // sunlight, 0 to 1
uniform vec3 tone : source_color = vec3(1.0, 0.90, 0.68);
uniform float lengthwise = 4.6;    // metres
uniform float wide = 0.3;          // half, metres
uniform float deep = 1.7;          // metres of rock up to the sky
uniform vec2 along = vec2(1.0, 0.0);
uniform float water_level = 0.0;
const int STEPS = 18;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The same line as in valley_hall.gd.
float middle_of(float part) {
	return 0.32 * sin(part * 9.0) + 0.16 * sin(part * 23.0);
}

// Metres from the broken edge into the rock, below 0 = open.
float rock_at(float part, float aside, float up) {
	float open = pow(max(sin(PI * clamp(part, 0.0, 1.0)), 0.0), 0.45) * (0.62 + 0.38 * sin(part * 17.0 + 1.0));
	float metres = part * lengthwise;
	float side = sign(aside - middle_of(part));
	// Both edges break off on their own: big teeth and small ones.
	float broken = (textureLod(noise_tex, vec2(metres * 0.21 + side * 0.37, up * 0.13 + 0.1), 0.0).r - 0.5) * 0.52;
	broken += (textureLod(noise_tex, vec2(metres * 0.83 + side * 0.21, up * 0.47), 0.0).r - 0.5) * 0.16;
	return abs(aside - middle_of(part)) - wide * open - broken * smoothstep(0.0, 0.25, open) - (part < 0.0 || part > 1.0 ? 1.0 : 0.0);
}

void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	float starts = rock_at(UV.x, UV.y, 0.0);
	vec3 day = tone * strength;
	vec3 night = sky_zenith * 0.6;
	if (starts > 0.0) {
		// Light spills over the broken rim.
		ALBEDO = day * 0.55 + night * 0.3;
		ALPHA = 0.55 * exp(-starts * 16.0) * smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	} else {
		vec2 way = look.xz / max(look.y, 0.12);
		way = vec2(dot(way, along) / lengthwise, dot(way, vec2(-along.y, along.x)));
		float up = 0.0;
		float hit = 0.0;
		vec2 spot = UV;
		for (int i = 1; i <= STEPS; i++) {
			up = deep * float(i) / float(STEPS);
			spot = UV + way * up;
			hit = rock_at(spot.x, spot.y, up);
			if (hit > 0.0) {
				break;
			}
		}
		if (hit > 0.0) {
			float share = up / deep;
			float grain = textureLod(noise_tex, vec2(spot.x * lengthwise * 0.9, up * 1.3), 0.0).r;
			float beds = smoothstep(0.30, 0.62, textureLod(noise_tex, vec2(spot.x * 0.4, up * 1.9 + spot.x), 0.0).r);
			// The sun comes in aslant: one wall is lit far down, the other one lies in shade.
			float lit = spot.y > middle_of(spot.x) ? smoothstep(-0.25, 0.75, share) : 0.30 * smoothstep(0.2, 1.0, share);
			vec3 rock = mix(vec3(0.20, 0.19, 0.18), vec3(0.56, 0.51, 0.43), beds) * (0.55 + 0.9 * grain);
			ALBEDO = rock * (day * (0.10 + 1.9 * lit) + sky_horizon * 0.5 * share + night);
		} else {
			// Sky, and a little of the sun that looks over the edge.
			ALBEDO = sky_gradient(vec3(look.x, max(look.y, 0.2), look.z), sun_dir) * 0.95 + day * 0.55 * smoothstep(-0.20, 0.0, hit);
		}
		ALPHA = smoothstep(0.0, -0.012, starts);
	}
	// From under the water one sees it only as a shimmer.
	ALPHA *= CAMERA_POSITION_WORLD.y < water_level ? 0.25 : 1.0;
}
