shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Surfaces of the 20th century: smooth plaster, sheet metal, slate, gravel,
// asphalt, clear glass. Vertex colour = colour, its alpha the kind:
// 1 = plaster and dressed stone, 0.9 = gravel, 0.865 = setts, 0.835 = slabs, 0.8 = asphalt, 0.7 = window (blue
// = luck of its lamp), 0.5 = slate or tiles in rows, 0.3 = painted metal.
#include "include/snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;
// Share of the evening light behind the panes, set by city_lights.gd.
uniform float window_light = 0.0;
varying vec3 lit_pos;
varying vec3 world_n;
#define FINE_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_n);
	float kind = COLOR.a;
	float close = 1.0 - smoothstep(15.0, 60.0, length(VERTEX));
	float up = smoothstep(0.45, 0.8, n.y);
	vec2 along_wall = vec2(dot(lit_pos.xz, normalize(vec2(n.z, -n.x) + 1e-4)), lit_pos.y);
	vec2 at = up > 0.5 ? lit_pos.xz : along_wall;
	float broad = texture(noise_tex, at * 0.021).r;
	float fine = texture(noise_tex, at * 0.37).r;
	float grain = texture(noise_tex, at * 2.3).r;
	vec3 color = COLOR.rgb;
	float rough = 0.9;
	float shine = 0.3;
	vec3 tilted = n;
	bool pane = kind > 0.65 && kind < 0.75;
	bool ground = kind > 0.75 && kind < 0.95;
	if (pane) {
		float luck = COLOR.b;
		// Curtains behind clear glass.
		color = mix(vec3(0.030, 0.042, 0.050), vec3(0.20, 0.19, 0.165), step(0.55, fract(luck * 7.3)) * 0.6);
		EMISSION = mix(vec3(1.0, 0.36, 0.08), vec3(1.0, 0.52, 0.18), fract(luck * 31.0)) * window_light * step(0.35, fract(luck * 97.0)) * 1.5;
		rough = 0.10;
		shine = 0.7;
	} else if (kind > 0.95) {
		color *= 0.90 + 0.20 * broad;
		// Rain has run down below cornices and sills.
		float streak = texture(noise_tex, vec2(along_wall.x * 0.5, along_wall.y * 0.03)).r;
		color *= 1.0 - 0.16 * smoothstep(0.5, 0.85, streak) * (1.0 - up);
		color *= 0.96 + 0.08 * fine;
	} else if (ground) {
		bool gravel = kind > 0.8825;
		if (!gravel && kind > 0.8175) {
			// Setts of granite in rows, or large slabs: joints and a tone for each stone.
			bool setts = kind > 0.85;
			vec2 grid = lit_pos.xz * (setts ? vec2(6.2, 8.4) : vec2(1.15, 1.75));
			grid.x += 0.5 * mod(floor(grid.y), 2.0);
			vec2 inside = abs(fract(grid) - 0.5);
			float reach = 1.0 - smoothstep(setts ? 9.0 : 25.0, setts ? 26.0 : 70.0, length(VERTEX));
			float own = texture(noise_tex, floor(grid) * vec2(0.137, 0.211)).r;
			color *= 1.0 + (own - 0.5) * (setts ? 1.1 : 0.45) * mix(0.35, 1.0, reach);
			color *= 1.0 - 0.55 * reach * smoothstep(setts ? 0.36 : 0.465, setts ? 0.47 : 0.492, max(inside.x, inside.y));
		} else if (!gravel) {
			// Mended patches and dark tracks of tyres.
			vec2 spot = lit_pos.xz * vec2(0.34, 0.22);
			float patch_mark = texture(noise_tex, floor(spot) * 0.173).r;
			vec2 rim = abs(fract(spot) - 0.5);
			color *= 1.0 - 0.10 * step(0.66, patch_mark) * step(max(rim.x, rim.y), 0.34);
		}
		color *= 0.78 + 0.34 * broad + (gravel ? 0.55 : 0.28) * (grain - 0.5) * close + 0.16 * (fine - 0.5);
		tilted = normalize(n + vec3(grain - 0.5, 0.0, fine - 0.5) * (gravel ? 0.5 : 0.18) * close);
	} else if (kind > 0.4) {
		// Rows of slate or tiles, by height.
		float row = lit_pos.y * 3.4;
		float edge = fract(row);
		float own = texture(noise_tex, vec2(floor(row) * 0.37, dot(lit_pos.xz, vec2(0.21, 0.23)))).r;
		color *= (0.72 + 0.55 * own) * mix(1.0, 0.70 + 0.30 * smoothstep(0.0, 0.18, edge), close);
		rough = 0.75;
	} else {
		color *= 0.94 + 0.12 * broad;
		rough = 0.42;
		shine = 0.5;
	}
	color *= mix(1.0, pane ? 1.0 : (ground ? 0.55 : 0.72), wetness);
	float puddle = ground ? smoothstep(0.52, 0.62, broad) * smoothstep(0.35, 0.9, wetness) : 0.0;
	rough = mix(rough, 0.05, puddle);
	rough = mix(rough, min(rough, 0.45), wetness * up);
	tilted = normalize(mix(tilted, n, puddle));
	float white = pane ? 0.0 : smoothstep(fine * 0.7, fine * 0.7 + 0.25, fresh_snow(lit_pos.y) * up * 1.1);
	color = mix(color, SNOW_COLOR, white);
	rough = mix(rough, 0.9, white);
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = shine;
	fine_rough = rough;
	fine_normal = (VIEW_MATRIX * vec4(tilted, 0.0)).xyz;
}
