shader_type spatial;
// Bodies: cloth, leather, linen, fur, hands and metal in one material.
// COLOR = colour (alpha on skin: how red), UV = metres on the surface,
// UV2.x = what it is made of (BodySketch.Stuff), UV2.y = light in hollows.
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Every piece of clothing has one calm colour, without weave, stains or seams.
// From one rib of knitted wool to the next, metres.
const float RIB = 0.034;
// How often the pattern of fur repeats, per metre: across and along.
const vec2 FUR = vec2(9.0, 6.0);
// What throws the shadow stands so much further from the light: no dotted lines beside trims and seams, metres.
const float SHADOW_BACK = 0.045;
// Snow that lies on hat and shoulders, 0-1.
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
#include "include/painted_skin.gdshaderinc"
// What is left of the light of the sky on cloth that looks down.
const float MODELLED = 0.58;
// Old skin is paler, see head.gdshader.
instance uniform float age : instance_index(1) = 0.0;

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_normal = mat3(MODEL_MATRIX) * NORMAL;
	stuff = UV2.x + 0.5;
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.005 + normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz) * SHADOW_BACK;
	}
}

void fragment() {
	int kind = int(stuff);
	vec3 n = dot(NORMAL, NORMAL) > 0.5 ? NORMAL : VIEW;
	n = FRONT_FACING ? n : -n;
	vec3 color = COLOR.rgb;
	float rough = 1.0;
	float shine_amount = 0.07;  // more would mirror the pale sky
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	strand_way = vec3(0.0, 1.0, 0.0);
	if (kind == 2) {
		// The same calm skin as on the face: no seam at the neck.
		strand_way.x = 1.0;
		color = old_skin(painted_skin(color, max(COLOR.a - 0.42, 0.0)), age);
		BACKLIGHT = PAINTED_GLOW;
		rough = mix(PAINTED_ROUGH, 0.40, soaked);
		shine_amount = PAINTED_SHINE;
	} else if (kind == 3) {  // feathers
		BACKLIGHT = color * 0.5;
		rough = 0.6;
		shine_amount = 0.15;
	} else if (kind == 1) {
		rough = mix(0.58, 0.36, soaked);
		shine_amount = 0.20;
	} else if (kind == 5) {
		rough = 0.38;
		shine_amount = 0.6;
	} else {
		if (kind == 7) {
			color = straw(color, UV, noise_tex);
		} else if (kind == 12) {
			// Knitted: broad ribs that run down.
			float rib = fract(UV.x / RIB) - 0.5;
			float seen = smoothstep(0.55, 0.20, fwidth(UV.x / RIB));
			color *= 1.0 + seen * (0.05 - 0.44 * rib * rib);
			n = bumped(n, VERTEX, UV, vec2(-rib * 0.7 * seen, 0.0));
		}
		if (kind == 9) {
			// Fur: a few large soft tufts.
			float tuft = texture(noise_tex, UV * FUR).r;
			color *= 0.78 + 0.42 * tuft;
			n = bumped(n, VERTEX, UV, noise_slope(noise_tex, UV, FUR, 0.006));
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
	lying *= in_room(lit_pos) || kind == 2 || !FRONT_FACING ? 0.0 : 1.0;
	// Smoothed edges guess colours beyond the rim of small triangles: below zero they were black dots.
	ALBEDO = clamp(mix(color, vec3(0.70, 0.735, 0.79), lying), vec3(0.0), vec3(1.0));
	// The sky lights from above: soft shade under arms, chest and hem, also on a grey day.
	AO = mix(kind == 2 ? 0.48 : MODELLED, 1.0, smoothstep(-0.75, 0.30, dot(n, VIEW_MATRIX[1].xyz)));
	AO_LIGHT_AFFECT = 0.30;
	ROUGHNESS = rough;
	SPECULAR = shine_amount;
	NORMAL = n;
}
