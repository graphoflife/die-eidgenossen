shader_type spatial;
// Wood, stone, plaster, roof tiles, cloth and window panes. Vertex colour =
// colour, alpha 1 = mineral, 0 = wood, 0.35 = cloth, 0.5 = tiles, 0.7 = pane
// that may be lit in the evening.
// UV = metres along and across the piece from its middle, UV2 = half its size
// (negative: sawn end of a log; 9 = part of a larger wall, 10 = the same
// and surely plaster, 8 = one stone of a wall). Tangent = along the piece. Marked sketches only: CUSTOM0 = darkness at a lower and an upper height
// (for cloth: how loose it hangs) and these two heights over the street / 25.5 m,
// CUSTOM1 = height of the street and 1 + a random number of the house, or 3 +
// this number: then its walls bulge and lean a little.
#include "include/patterns.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/wind.gdshaderinc"
#include "include/bent_walls.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;
// Share of the evening light behind the panes, set by city_lights.gd.
uniform float window_light = 0.0;
// How much plaster has come off the walls.
uniform float worn_plaster : hint_range(0.0, 1.0) = 0.5;
uniform float board_width = 0.24;
// 0 = kept clean or too hot for moss.
uniform float moss : hint_range(0.0, 1.0) = 1.0;
uniform float snow_lies = 1.0;  // less on things that move
// How far fibres, deep joints and the depth of holes reach; 0 on low quality.
uniform float closeup : hint_range(0.0, 1.0) = 1.0;
varying vec3 local_normal;
varying vec3 local_along;
varying vec3 lit_pos;
// How deep the plaster lies over stones or laths, in metres.
uniform float coat_depth = 0.032;
varying vec4 mark;  // x = dark, y = metres above the foot, z = luck, w = marked
#define FINE_SURFACE
#define ROOFED_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	local_normal = NORMAL;
	local_along = TANGENT;
	float marked = step(0.5, CUSTOM1.y);
	float bent = step(2.5, CUSTOM1.y);
	float up = VERTEX.y - CUSTOM1.x * marked;
	float share = clamp((up / 25.5 - CUSTOM0.z) / max(CUSTOM0.w - CUSTOM0.z, 0.001), 0.0, 1.0);
	mark = vec4(mix(CUSTOM0.x, CUSTOM0.y, share) * marked, up, CUSTOM1.y - 1.0 - 2.0 * bent, marked);
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (bent > 0.5) {
		vec3 moved = bent_by(lit_pos, up);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * moved;
		lit_pos += moved;
	}
	if (COLOR.a > 0.31 && COLOR.a < 0.39) {
		float speed = length(wind_vector);
		float swing = sin(TIME * 1.9 + lit_pos.x * 1.1 + lit_pos.z * 0.8) + 0.5 * sin(TIME * 3.3 + lit_pos.x * 2.7);
		VERTEX.xz += NORMAL.xz * sign(NORMAL.x + NORMAL.z * 0.37) * mark.x * (0.02 + 0.016 * speed) * swing;
		mark.x = 0.0;
	}
}

// How loose the plaster is at a place of the wall; above `edge` it is gone.
float looseness(vec2 uv, vec2 shift, float lod) {
	return textureLod(noise_tex, uv * 0.085 + shift.yx, lod).r;
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec3 along = normalize(local_along - n * dot(n, local_along));
	vec3 across = cross(n, along);
	vec2 half_size = abs(UV2);
	bool sawn = UV2.x < 0.0;
	bool wood = COLOR.a < 0.3;
	bool cloth = COLOR.a > 0.3 && COLOR.a < 0.4;
	bool tiles = COLOR.a > 0.4 && COLOR.a < 0.6;
	bool pane = COLOR.a > 0.6 && COLOR.a < 0.75;
	bool mineral = COLOR.a >= 0.75;
	bool single = half_size.x > 7.5 && half_size.x < 8.5;
	bool broad_piece = min(half_size.x, half_size.y) > 0.3 && !single;
	bool plaster = mineral && broad_piece && (COLOR.r > 0.42 || COLOR.b > 0.43 || half_size.x > 9.5);
	bool wall = mineral && !plaster && broad_piece;
	float away = length(VERTEX);
	// Fine lines would shimmer from afar.
	float close = 1.0 - smoothstep(22.0, 75.0, away);
	vec3 world_n = mat3(MODEL_MATRIX) * n;
	bool upright = abs(n.y) < 0.4;
	// Every piece shows another part of the pattern.
	vec2 shift = (broad_piece && mineral || tiles) && mark.w > 0.5 ? fract(mark.z * vec2(91.7, 61.3)) : fract(COLOR.rg * vec2(91.7, 61.3) + COLOR.b * 37.0);
	// The view along the surface, for things that lie deeper in the wall.
	vec3 to_eye = transpose(mat3(MODEL_MATRIX)) * (mat3(INV_VIEW_MATRIX) * VIEW);
	vec2 slide = vec2(dot(to_eye, along), dot(to_eye, across)) / max(dot(to_eye, n), 0.22);
	// Two clouds of noise, large and small, serve for everything that is uneven.
	// Wood and tiles have enough pattern of their own to do without the large one.
	float broad = mineral ? texture(noise_tex, lit_pos.xz * 0.043 + lit_pos.y * 0.071).r : 0.5;
	float cloud = texture(noise_tex, lit_pos.xz * 0.16 + lit_pos.y * 0.31).r;

	vec4 surface;
	float depth;
	vec3 color = COLOR.rgb;
	if (wood) {
		vec2 uv = UV;
		float seam = 1.0;
		if (min(half_size.x, half_size.y) > 0.34) {
			// A whole wall of boards: each has its own tone and grain.
			float number = floor(UV.y / board_width);
			float within = UV.y / board_width - number;
			float own = fract(sin(number * 127.1 + shift.x * 31.0) * 4375.5);
			uv = vec2(UV.x + own * 7.0, UV.y);
			color *= 0.78 + 0.44 * own;
			seam = smoothstep(0.0, 0.07, min(within, 1.0 - within));
			color *= mix(1.0, mix(0.34, 1.0, seam), 0.4 + 0.6 * close);
		}
		surface = pattern(uv * vec2(0.30, 0.86) + shift, WOOD);
		if (away < 7.0 * closeup) {
			// Fibres and fine cracks, only seen from close by.
			vec4 fibre = pattern(uv.xy * vec2(0.9, 3.1) + shift.yx, WOOD);
			surface = mix(surface, vec4(surface.x, surface.y * 0.6 + fibre.y * 0.4, surface.zw + fibre.zw * 0.6), 1.0 - smoothstep(3.0, 7.0, away));
		}
		depth = 0.8;
	} else if (cloth) {
		surface = vec4(0.5, 0.42 + 0.2 * cloud, 0.0, 0.0);
		surface.y += 0.05 * sin(UV.x * 420.0) * sin(UV.y * 420.0) * (1.0 - smoothstep(2.0, 6.0, length(VERTEX)));
		depth = 0.0;
	} else if (plaster) {
		surface = pattern(UV * 0.32 + shift, PLASTER);
		depth = 0.9;
	} else if (tiles) {
		surface = pattern(UV * 0.33 + shift, TILES);
		depth = 1.25;
	} else if (pane) {
		surface = vec4(0.5, 0.5, 0.0, 0.0);
		depth = 0.0;
	} else if (wall) {
		vec2 uv = UV * 0.27 + shift;
		if (away < 9.0 * closeup) {
			// Joints lie deeper than the stones.
			float deep = (1.0 - pattern(uv, MASONRY).x) * 0.045 * (1.0 - smoothstep(5.0, 9.0, away));
			uv -= slide * deep * 0.27;
		}
		surface = pattern(uv, MASONRY);
		depth = 1.2;
	} else {
		surface = pattern(UV * 0.9 + shift, ROCK);
		depth = 0.7;
	}
	if (plaster) {
		// Where the coat has come off, stones or laths lie a finger deep.
		// Splashed by the street; buildings without marks are well kept.
		float weak = mark.w > 0.5 ? 0.13 * (1.0 - smoothstep(0.0, 1.5, mark.y)) - 0.06 * mark.z : -0.09;
		// Luck 1 = a house of the kit that is well kept: its coat is whole.
		weak -= 0.5 * step(0.985, mark.z);
		weak += 0.10 * (surface.x - 0.5) * close + 0.22 * (cloud - 0.5);
		float edge_of_hole = 0.825 - 0.16 * worn_plaster - weak;
		float lod = max(log2(away / 22.0), 0.0);
		float loose = upright ? looseness(UV, shift, lod) : 0.0;
		// Old and new coats of limewash, patched here and there.
		float mended = smoothstep(0.60, 0.61, broad);
		color *= 0.66 + 0.68 * surface.y;
		color *= 0.84 + 0.32 * broad;
		color = mix(color, color * vec3(1.10, 1.12, 1.13), mended * 0.8);
		if (loose > edge_of_hole) {
			float reached = 1.0;
			vec2 behind = UV;
			if (away < 16.0 * closeup) {
				reached = 0.0;
				for (int i = 0; i < 5; i++) {
					behind -= slide * coat_depth * 0.2;
					if (looseness(behind, shift, lod) < edge_of_hole) {
						break;
					}
					reached += 0.2;
				}
			}
			if (reached < 0.99) {
				// The broken edge of the coat: raw lime and sand.
				color = vec3(0.46, 0.40, 0.30) * (0.45 + 0.7 * surface.y) * (0.60 + 0.4 * (1.0 - reached));
				surface.zw *= 0.5;
			} else {
				float lit = looseness(behind + vec2(0.012, 0.03), shift, lod) - edge_of_hole;
				if (mark.w > 0.5 && fract(mark.z * 7.3) > 0.42 && COLOR.r > 0.5) {
					// Split laths nailed across, clay between them.
					float row = behind.y * 21.0 + 0.25 * sin(behind.x * 3.1);
					float number = floor(row);
					float lath = smoothstep(0.10, 0.24, fract(row)) * (1.0 - smoothstep(0.76, 0.92, fract(row)));
					vec4 grain = pattern(vec2(behind.x * 0.5 + number * 0.37, behind.y * 1.4), WOOD);
					color = mix(vec3(0.17, 0.132, 0.088), vec3(0.36, 0.255, 0.150) * (0.7 + 0.5 * fract(number * 0.618)) * (0.4 + grain.y), lath);
					surface = vec4(0.5, 0.5, 0.0, (fract(row) - 0.5) * 0.9);
				} else {
					vec4 stones = pattern(behind * 0.27 + shift, MASONRY);
					color = mix(vec3(0.31, 0.27, 0.205), vec3(0.34, 0.235, 0.155), shift.x) * (0.18 + 1.6 * stones.y);
					surface = stones;
				}
				color *= mix(0.55, 1.0, smoothstep(0.0, 0.03, lit));
			}
		} else {
			// The coat bulges a little before it breaks.
			color *= 1.0 - 0.14 * smoothstep(edge_of_hole - 0.05, edge_of_hole, loose);
		}
	} else if (tiles) {
		// Rows of sun-bleached, burnt and mossy tiles.
		float patchy = cloud;
		color = mix(color, color * vec3(0.74, 0.76, 0.84), smoothstep(0.50, 0.75, patchy));
		color = mix(color, color * vec3(1.22, 1.30, 1.20), smoothstep(0.46, 0.26, patchy) * 0.7);
		// Single tiles were replaced over the years.
		vec2 place = (UV * 0.33 + shift) * vec2(14.0, 10.0);
		place.y = floor(place.y);
		place.x = floor(place.x + 0.5 * mod(place.y, 2.0));
		float luck = fract(sin(dot(place, vec2(12.9, 78.2))) * 4375.5);
		color *= mix(1.0, 0.86 + 0.24 * luck + 0.45 * step(0.975, luck), close);
		color *= 0.16 + 1.72 * surface.y;
		color *= 0.45 + 0.55 * smoothstep(0.05, 0.40, surface.x);
	} else {
		color *= wood ? 0.44 + 1.16 * surface.y : (single ? 0.52 + 1.55 * surface.y : 0.26 + 1.52 * surface.y);
		if (wood && mark.w > 0.5) {
			// Sun and rain turn wood silver, shade keeps it brown.
			float bare = smoothstep(0.36, 0.72, cloud + 0.14 * world_n.y) * (1.0 - smoothstep(0.0, 0.45, mark.x));
			float light = dot(color, vec3(0.4, 0.45, 0.15));
			color = mix(color, vec3(1.10, 1.02, 0.88) * light * 1.12, bare * 0.42);
		}
		if (wall) {
			// Stones from more than one quarry.
			color *= mix(vec3(1.16, 1.00, 0.80), vec3(0.86, 0.98, 1.06), smoothstep(0.38, 0.62, cloud));
			color *= 0.55 + 0.45 * smoothstep(0.05, 0.35, surface.x);
		}
	}
	vec2 tilt = surface.zw * depth;

	// Rounded, worn edges with dark gaps between the pieces.
	// 9 and 10 are marks, not measures: a part of a larger wall has no edges of its own,
	// however far the wall goes on.
	bool part = half_size.x > 8.5 && half_size.x == half_size.y;
	vec2 to_edge = part ? vec2(9.0) : half_size - abs(UV);
	vec2 bevel = min(vec2(0.055), half_size * 0.45);
	vec2 rounding = sign(UV) * (1.0 - smoothstep(vec2(0.0), bevel, to_edge));
	if (wood && !sawn && half_size.x > 0.5 && half_size.y > 0.09 && half_size.y < 0.15) {
		rounding.y = UV.y / half_size.y * 0.85;  // logs are round
	}
	if (cloth) {
		rounding = vec2(0.0);
	}
	tilt += rounding * 0.85;
	float edge = min(to_edge.x, to_edge.y);
	if (!cloth) {
		// Worn unevenly, as every hand and foot has met them elsewhere.
		float uneven = edge + 0.014 * (surface.y - 0.5) * close;
		color *= mix(1.0, mix(0.46, 1.0, smoothstep(0.0, 0.020, uneven)), 0.35 + 0.65 * close);
		color *= 1.0 + 0.20 * smoothstep(0.010, 0.026, uneven) * (1.0 - smoothstep(0.03, 0.08, uneven)) * close;
	}
	if (sawn && wood) {
		float ring = length(UV + (shift - 0.5) * 0.04);
		color = mix(color * 1.5, color * 0.8, 0.5 + 0.5 * sin(ring * 260.0 + surface.y * 3.0));
		tilt *= 0.4;
	}

	float glass = 0.0;
	vec2 pane_tilt = vec2(0.0);  // panes mirror the sky, each a little differently
	if (pane) {
		// Round panes of blown glass in lead, or small diamonds.
		vec2 cell;
		float bar;
		if (fract(COLOR.b * 13.0) > 0.45) {
			vec2 grid = UV.yx * 8.0;
			grid.x += 0.5 * mod(floor(grid.y), 2.0);
			cell = fract(grid) - 0.5;
			float ring = length(cell);
			bar = smoothstep(0.42, 0.47, ring);
			tilt = -cell.yx * 0.9 * (1.0 - bar) * (1.0 - 1.6 * smoothstep(0.12, 0.0, ring));
			shift = floor(grid);
		} else {
			vec2 grid = (UV + vec2(UV.y, -UV.x)) * 5.0;
			cell = abs(fract(grid) - 0.5);
			bar = smoothstep(0.40, 0.46, max(cell.x, cell.y));
			shift = floor(grid);
			tilt = vec2(0.0);
		}
		// No pane sits quite like its neighbour.
		float own = fract(sin(dot(shift, vec2(12.7, 78.2)) + COLOR.b * 50.0) * 437.5);
		tilt += (vec2(own, fract(own * 17.0)) - 0.5) * 0.30 * (1.0 - bar);
		pane_tilt = tilt;
		color = mix(mix(vec3(0.022, 0.040, 0.034), vec3(0.060, 0.075, 0.045), own), vec3(0.045), bar);
		float someone = step(0.32, fract(COLOR.b * 97.0));
		// A lamp stands low in the room; the corners stay dim.
		vec2 spot = UV / half_size * 0.9;
		float lamp = 0.45 + 1.1 * exp(-dot(spot, spot) * 0.8) * (0.8 + 0.4 * own);
		EMISSION = mix(vec3(1.0, 0.24, 0.030), vec3(1.0, 0.42, 0.090), lamp * 0.7) * window_light * someone * lamp * mix(2.0, 0.06, bar);
		glass = 1.0 - bar;
	}

	// Under a roof or a floor that leans out hardly any rain arrives.
	float wet = wetness * (1.0 - 0.8 * smoothstep(0.05, 0.5, mark.x));
	if (!in_room(lit_pos)) {
		if (upright && !pane && !cloth) {
			if (mineral) {
				// Rain has run down here for a hundred years.
				// Rounded stones: far from the middle of the world their turning normal
				// would wind the streaks up into rings.
				vec3 level = single ? vec3(0.8, 0.0, 0.6) : vec3(n.z, 0.0, -n.x);
				vec2 down = vec2(dot(lit_pos, level) * 0.55, lit_pos.y * 0.035);
				float streak = smoothstep(0.48, 0.90, texture(noise_tex, down).r + 0.16 * (cloud - 0.5));
				color *= mix(vec3(1.0), vec3(0.72, 0.66, 0.60), streak * (0.4 + 0.6 * broad));
			}
			// Splashed mud at the foot.
			float splash = (1.0 - smoothstep(0.10, 0.75, mark.y + cloud * 0.5)) * mark.w;
			color = mix(color, vec3(0.115, 0.080, 0.045) * (0.6 + surface.y), splash * 0.55);
		}
		// Moss in damp places.
		float flat_top = smoothstep(0.35, 0.8, n.y);
		// The north side never dries.
		float north = max(-world_n.z, 0.0) * 0.10;
		float damp = smoothstep(0.54, 0.74, cloud + north + 0.22 * flat_top - 0.34 * smoothstep(0.2, 1.3, mark.y) * (1.0 - flat_top));
		// No moss where neither rain nor sky arrives.
		damp *= (1.0 - 0.9 * smoothstep(0.05, 0.3, mark.x)) * moss;
		if (!cloth && !pane) {
			color = mix(color, vec3(0.095, 0.150, 0.022) * (0.4 + 1.2 * surface.y), damp * (tiles ? 0.38 : (wood ? 0.30 : 0.70)));
		}
		color *= mix(1.0, 0.6, wet);
		float white = smoothstep(surface.y * 0.7, surface.y * 0.7 + 0.25, fresh_snow(lit_pos.y) * smoothstep(0.45, 0.8, n.y) * 1.1 * snow_lies);
		color = mix(color, SNOW_COLOR, white);
		tilt *= 1.0 - white * 0.7;
		ROUGHNESS = mix(0.9, 0.45, wet);
	} else {
		ROUGHNESS = 0.8;
	}
	// Corners the sky does not reach, warm rather than black.
	float dark = mark.x * mark.x * 0.45 + mark.x * 0.55;
	color *= mix(vec3(1.0), vec3(0.42, 0.33, 0.28), dark);
	AO = 1.0 - 0.6 * dark;
	AO_LIGHT_AFFECT = 0.25;
	if (pane) {
		ROUGHNESS = mix(0.5, 0.12, glass);
	}
	if (cloth) {
		BACKLIGHT = color * 0.35;
	}
	ALBEDO = color;
	tilt *= 0.35 + 0.65 * close;
	SPECULAR = pane ? 0.6 : 0.3;
	fine_rough = ROUGHNESS;
	open_air = in_room(lit_pos) ? 0.0 : 1.0;
	fine_normal = (VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n + along * tilt.x + across * tilt.y), 0.0)).xyz;
	pane_tilt *= 0.35 + 0.65 * close;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n + along * pane_tilt.x + across * pane_tilt.y), 0.0)).xyz);
}
