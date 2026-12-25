shader_type spatial;
// Bodies: cloth, leather, linen, fur, hands and metal in one material.
// COLOR = colour (alpha on skin: how red), UV = metres on the surface,
// UV2.x = what it is made of (BodySketch.Stuff), UV2.y = light in hollows.
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Snow that lies on hat and shoulders, 0-1.
// Skin of a hand seen from all sides, its average colour is HAND_AVERAGE.
uniform sampler2D hand_paint : source_color, repeat_disable, filter_linear_mipmap;
const vec3 HAND_AVERAGE = vec3(0.673, 0.344, 0.223);
instance uniform float snowed : instance_index(0) = 0.0;
// Dirt, 0-1, see Figure.soil().
instance uniform float dirt : instance_index(4) = 0.0;
global uniform float wetness;
varying vec3 lit_pos;
varying vec3 up_normal;
varying flat float stuff;
varying vec3 strand_way;
#include "include/person_light.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/figure_surface.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_normal = mat3(MODEL_MATRIX) * NORMAL;
	stuff = UV2.x + 0.5;
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.005;  // no dotted shadows of the cloth on itself
	}
}

void fragment() {
	int kind = int(stuff);
	vec3 n = dot(NORMAL, NORMAL) > 0.5 ? NORMAL : VIEW;
	n = FRONT_FACING ? n : -n;
	vec3 color = COLOR.rgb;
	float rough = 0.95;
	float shine_amount = 0.07;  // more would mirror the pale sky
	float near = 1.0 - smoothstep(2.0, 6.0, length(VERTEX));
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	strand_way = vec3(0.0, 1.0, 0.0);
	if (kind == 10) {
		vec3 photo = texture(hand_paint, UV).rgb / HAND_AVERAGE;
		color *= mix(vec3(1.0), photo, 0.9);
		BACKLIGHT = vec3(0.060, 0.014, 0.008);
		rough = 0.55;
		shine_amount = 0.22;
	} else if (kind == 2) {
		float mottled = texture(noise_tex, UV * 9.0).r;
		color = blood(color, COLOR.a + (mottled - 0.5) * 0.35);
		n = bumped(n, VERTEX, UV, noise_slope(noise_tex, UV, vec2(26.0), 0.0016 * near));
		BACKLIGHT = vec3(0.060, 0.014, 0.008);
		AO = UV2.y;
		AO_LIGHT_AFFECT = 0.5;
		rough = 0.55;
		shine_amount = 0.22;
	} else if (kind == 3) {  // feathers
		float barbs = 0.5 + 0.5 * sin(UV.y * 900.0 + abs(UV.x) * 500.0);
		color *= 0.86 + 0.20 * barbs * near;
		BACKLIGHT = color * 0.5;
		rough = 0.6;
		shine_amount = 0.15;
	} else if (kind == 1) {
		float scuff = texture(noise_tex, UV * vec2(2.3, 1.7)).r;
		float fine = texture(noise_tex, UV * 11.0 + 0.3).r;
		color *= 0.72 + 0.55 * scuff;
		color = mix(color, color * 1.5 + 0.006, smoothstep(0.58, 0.80, fine * 0.55 + scuff * 0.45));
		n = bumped(n, VERTEX, UV, noise_slope(noise_tex, UV, vec2(7.0), 0.008 * near) + noise_slope(noise_tex, UV, vec2(31.0), 0.0022 * near));
		rough = mix(0.58, 0.36, soaked);
		shine_amount = 0.20;
	} else if (kind == 5) {
		float dull = texture(noise_tex, UV * 9.0).r;
		color *= 0.75 + 0.5 * dull;
		rough = mix(0.26, 0.50, dull);
		shine_amount = 0.6;
	} else {
		if (kind == 6) {
			color = slashes(UV, color);
		}
		color = cloth(color, UV, near, noise_tex, kind == 7 ? 1.0 : (kind == 11 ? -1.0 : 0.0));
		vec2 gathers = wrinkles(color, UV, clamp(UV2.y - 1.0, 0.0, 1.0), noise_tex);
		color = kind == 0 ? seam(color, UV, near) : color;
		float limp = kind == 8 ? 0.6 : 1.0;
		n = bumped(n, VERTEX, UV, gathers + noise_slope(noise_tex, UV, vec2(2.6, 1.5), 0.010 * limp) + noise_slope(noise_tex, UV, vec2(9.0, 6.0), 0.0045 * near));
		if (kind == 12) {
			// Knitted: ribs that run down, small loops across from close.
			float rib = fract(UV.x / 0.0072) - 0.5;
			float seen = smoothstep(0.55, 0.20, fwidth(UV.x / 0.0072));
			float loops = sin(UV.y * 1150.0 + sign(rib) * 1.2) * near * smoothstep(2.2, 0.8, fwidth(UV.y * 1150.0));
			color *= 1.0 + seen * (0.16 - 0.62 * abs(rib) * abs(rib) * 2.0) + 0.10 * loops;
			n = bumped(n, VERTEX, UV, vec2(-rib * 1.1 * seen, 0.0));
		}
		if (kind == 9) {
			float tuft = texture(noise_tex, UV * vec2(24.0, 11.0)).r;
			color *= 0.45 + 1.15 * tuft;
			n = bumped(n, VERTEX, UV, noise_slope(noise_tex, UV, vec2(24.0, 11.0), 0.010 * near));
		}
		// Wool fibres catch the light at the edge.
		float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
		color *= 1.0 + (kind == 8 ? 0.15 : 0.45) * edge;
		color *= mix(1.0, 0.68, soaked);
		if (kind == 8) {
			BACKLIGHT = color * 0.22;
		}
		rough = mix(0.95, 0.62, soaked);
	}
	if (dirt > 0.0) {
		soiled(color, UV, dirt, noise_tex);
	}
	float lying = snowed * smoothstep(0.35, 0.75, up_normal.y + (texture(noise_tex, UV * 3.0).r - 0.5) * 0.8);
	lying *= in_room(lit_pos) || kind == 2 || kind == 10 || !FRONT_FACING ? 0.0 : 1.0;
	ALBEDO = mix(color, vec3(0.70, 0.735, 0.79), lying);
	ROUGHNESS = rough;
	SPECULAR = shine_amount;
	NORMAL = n;
}
