shader_type spatial;
// Hair: strips with a picture of strands. COLOR: red = tone
// of the lock, green = way to the tips, blue = light that comes down to it.
// UV2.y = layer of the picture. See tools/make_faces.py.
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Red = light and dark strands, alpha = where there is hair.
uniform sampler2DArray strands : repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec3 hair_color : instance_index(0) = vec3(0.08, 0.042, 0.022);
global uniform float wetness;
varying vec3 lit_pos;
varying flat float stuff;
varying flat float layer;
varying vec3 strand_way;
#include "include/person_light.gdshaderinc"
#include "include/room.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stuff = UV2.x + 0.5;
	layer = UV2.y;
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.012;
	}
}

void fragment() {
	vec3 n = dot(NORMAL, NORMAL) > 0.5 ? NORMAL : VIEW;
	n = FRONT_FACING || layer < 0.5 ? n : -n;  // single locks always show their outer side
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	vec4 lock = texture(strands, vec3(UV, layer));
	// Smaller pictures of far hair would lose the thin ends.
	vec2 texel = fwidth(UV) * 1024.0;
	ALPHA = clamp(lock.a * (1.0 + 0.25 * log2(max(max(texel.x, texel.y), 1.0))), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 across = cross(dFdy(VERTEX), n);
	vec3 down = cross(n, dFdx(VERTEX));
	vec3 along = across * dFdx(UV.y) + down * dFdy(UV.y);
	float size = dot(along, along);
	strand_way = size > 1e-22 && size < 1e12 ? along * inversesqrt(size) : vec3(0.0, 1.0, 0.0);
	// The rim of a strand is dark in the picture; that would draw outlines.
	float tone = mix(0.45, lock.r, smoothstep(0.45, 0.95, lock.a));
	vec3 color = hair_color * (0.10 + 0.98 * tone) * mix(0.68, 1.36, COLOR.r) * mix(0.72, 1.0, COLOR.b);
	// Bleached and thinner at the tips.
	color = mix(color, color * vec3(1.25, 1.20, 1.12), COLOR.g * COLOR.g * 0.5);
	// Bright light would turn brown hair orange.
	color = mix(color, vec3(dot(color, vec3(0.35, 0.50, 0.15))), 0.22);
	color *= mix(1.0, 0.6, soaked);
	ALBEDO = color;
	NORMAL = n;
	ROUGHNESS = 0.8;
	SPECULAR = 0.12;
	BACKLIGHT = hair_color * 0.35;
}
