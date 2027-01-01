shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The skin of the Alpine Swift: sheets of metal riveted to what carries them, painted by hand and flown a lot.
// Seams and rivets lie only where a part is underneath, and follow its curves:
//   wing and tail: spars run from root to tip with the sweep, ribs cross them from front to back;
//   hull: frames are rings, longerons run lengthwise and come together with the taper.
// The hull gets its colours by place; wings and tail bring theirs along.
// UV: hull = direction from its axis (sideways, up); wing = metres from the middle, share of the depth.
// UV2.x: metres round the hull here; depth of the wing here.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool is_hull = true;
// Between two frames of the hull or two ribs of a wing, metres; every third carries a seam.
uniform float gap = 0.36;
uniform vec4 spars = vec4(0.09, 0.30, 0.58, 0.78);
uniform vec3 cream : source_color = vec3(0.740, 0.690, 0.585);
uniform vec3 lake : source_color = vec3(0.180, 0.430, 0.480);
uniform vec3 red : source_color = vec3(0.700, 0.185, 0.115);
uniform vec3 bare : source_color = vec3(0.560, 0.560, 0.545);
uniform float seam_width = 0.009;
uniform float rivet_gap = 0.075;
uniform float wear = 0.5;
uniform float dirt = 0.5;
global uniform float wetness;
varying vec3 lit_pos;
varying vec3 at;
#define FINE_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = VERTEX;
}

// A border of paint as sharp as the picture allows.
float past(float x) {
	return smoothstep(-0.5, 0.5, x / max(fwidth(x), 0.0005));
}

// How far to the next multiple of `every`.
float row(float x, float every) {
	return abs(fract(x / every + 0.5) - 0.5) * every;
}

// Heads of rivets in a row: `off` metres beside it, `along` it.
float heads(float off, float along) {
	vec2 to = vec2(off, (fract(along / rivet_gap) - 0.5) * rivet_gap);
	return length(to) / 0.0115;
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float far = length(VERTEX);
	// Metres on the skin, x from frame to frame or rib to rib, y across.
	vec2 skin;
	vec2 cell;
	float seam;     // metres to the next seam
	float rivets;   // to the next rivet, 1 = its edge
	float wind;
	if (is_hull) {
		float round_ = atan(UV.x, UV.y) / TAU;
		skin = vec2(at.z + 4.17, round_ * UV2.x);
		// Longerons: three on each side, seams; two more between them only hold the sheet.
		float sixth = 1.0 / 6.0;
		float from_seam = row(round_ + sixth * 0.5, sixth) * UV2.x;
		float between = row(round_, sixth) * UV2.x;
		float frame = row(skin.x, gap);
		float joint = row(skin.x, gap * 3.0);
		// Beak and tail end are pressed from one piece.
		float whole_piece = max(step(at.z, -4.17), step(5.0, at.z));
		from_seam += whole_piece * 9.0;
		between += whole_piece * 9.0;
		frame += whole_piece * 9.0;
		joint = mix(joint, min(abs(at.z + 4.17), 9.0), whole_piece);
		seam = min(from_seam, joint);
		rivets = min(heads(from_seam - 0.032, skin.x), heads(joint - 0.032, skin.y));
		rivets = min(rivets, min(heads(between, skin.x), heads(frame, skin.y)));
		cell = vec2(floor(skin.x / (gap * 3.0)), floor((round_ + sixth * 0.5) / sixth));
		wind = skin.y;
	} else {
		float deep = UV2.x;
		skin = vec2(UV.x, UV.y * deep);
		vec4 off = abs(UV.y - spars) * deep;
		float spar = min(min(off.x, off.y), min(off.z, off.w));
		float rib = row(skin.x, gap);
		float joint = row(skin.x, gap * 3.0);
		// In front of the first spar the nose of the wing is one bent sheet.
		joint += step(UV.y, spars.x) * 9.0;
		seam = min(min(off.x, min(off.z, off.w)), joint);
		rivets = min(heads(spar - 0.028, skin.x), heads(joint - 0.030, skin.y));
		rivets = min(rivets, heads(rib + step(UV.y, spars.x) * 9.0, skin.y));
		cell = vec2(floor(skin.x / (gap * 3.0)) * step(spars.x, UV.y), step(spars.x, UV.y) + step(spars.z, UV.y));
		wind = skin.x;
	}
	float own = chance(cell + 3.0);
	float pixel = max(length(vec2(fwidth(at.x), length(vec2(fwidth(at.y), fwidth(at.z))))) * 0.7, 0.0005);

	vec3 color = pow(COLOR.rgb, vec3(2.2));
	if (is_hull) {
		// The blue belly rises towards the tail like a wave.
		float border = 1.27 + 0.030 * at.z + 0.07 * sin(at.z * 1.05 + 0.6);
		color = mix(lake, cream, past(at.y - border));
		color = mix(color, cream, past(0.035 - abs(at.y - border + 0.085)) * step(-3.9, at.z));
		float beak = at.z + 4.35 - 0.35 * (at.y - 1.36);
		color = mix(color, cream, past(0.07 - abs(beak - 0.09)));
		color = mix(color, red, past(-beak));
		color = mix(color, red, past(0.16 - abs(at.z - 3.95)));
		color = mix(color, red, past(0.05 - abs(at.z - 4.28)));
	}

	// Each sheet was painted on another day; broad strokes and faded places.
	vec4 broad = texture(noise_tex, skin * 0.19 + 0.3);
	float brush = texture(noise_tex, skin * vec2(0.55, 0.47) + own).r;
	color *= 0.80 + 0.36 * own;
	color = mix(color, color * vec3(0.93, 1.0, 1.08), step(0.6, chance(cell + 7.0)));
	color = mix(color, vec3(dot(color, vec3(0.35, 0.5, 0.15))), 0.22 * smoothstep(0.45, 0.75, broad.r));
	color *= 0.90 + 0.20 * brush;

	// Dirt that the wind draws backwards, and darker edges of the sheets.
	float streak = texture(noise_tex, vec2(wind * 0.9, at.z * 0.13)).r;
	color *= 1.0 - dirt * 0.40 * smoothstep(0.55, 0.85, streak);
	color *= 1.0 - 0.24 * exp(-seam / 0.045);
	if (is_hull) {
		float soot = smoothstep(2.6, 5.3, at.z) * smoothstep(0.30, 0.62, streak * 0.6 + broad.r * 0.5);
		color = mix(color, vec3(0.055, 0.048, 0.042), 0.60 * soot);
		color *= mix(0.72, 1.0, smoothstep(0.80, 1.15, at.y + 0.25 * broad.r));
	}

	// Paint that has come off along the seams.
	float flakes = texture(noise_tex, skin * 1.9).r * 0.6 + texture(noise_tex, skin * 6.1).r * 0.4;
	float chipped = past(flakes - mix(0.86, 0.60, wear) - 0.9 * seam - 0.10 * own);
	color = mix(color, bare, 0.85 * chipped);

	// Seam and rivets; far away they melt into the tone of the sheet.
	float line = (1.0 - smoothstep(seam_width * 0.5, seam_width * 0.5 + pixel, seam)) * min(seam_width / pixel, 1.0);
	color *= 1.0 - 0.62 * line;
	float head = 1.0 - smoothstep(0.35, 1.0, rivets);
	float seen = 1.0 - smoothstep(0.004, 0.013, pixel);
	color *= 1.0 - 0.36 * seen * (1.0 - smoothstep(0.8, 1.5, rivets));
	color = mix(color, color * 1.5 + 0.03, 0.6 * seen * head);

	// The sheets bulge a little between the ribs.
	float swell = 0.010 * smoothstep(0.0, 0.16, seam) + 0.004 * seen * head - 0.005 * line + 0.010 * broad.g;
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 side_a = cross(down, NORMAL);
	vec3 side_b = cross(NORMAL, across);
	float area = dot(across, side_a);
	vec3 slope = sign(area) * (dFdx(swell) * side_a + dFdy(swell) * side_b);
	vec3 bent = normalize(abs(area) * NORMAL - slope + NORMAL * 1e-9);
	fine_normal = normalize(mix(bent, NORMAL, smoothstep(12.0, 45.0, far)));
	fine_rough = mix(0.62, 0.40, chipped) + 0.22 * (brush - 0.5);

	ALBEDO = color * mix(1.0, 0.86, wetness);
	ROUGHNESS = 0.6;
	METALLIC = 0.35 * chipped;
	SPECULAR = 0.35;
}
