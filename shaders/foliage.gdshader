shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "include/wind.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/patterns.gdshaderinc"
#include "include/plant_seasons.gdshaderinc"
#include "include/ground_color.gdshaderinc"
#include "include/drawn_ground.gdshaderinc"

// UV2.x: 1 = spruce bough, 2 = leafy twig on a house, 3 = simple far spruce,
// 4 = spray of leaves coloured by the season, 5 = herb, 6 = fruit, 7 = round
// bunch of leaves that faces the viewer (all corners lie in its middle, CUSTOM0.w
// = its size), 8 = dark inside of a cloud of leaves, 10 = twig that shows only on
// a bare tree, else plain.
// UV2.y: random number of the piece; on wood how rough the bark is, -1 = birch.
// Vertex colour: rgb = colour, a = how far this part flutters (0 = wood).
// On sprays instead: r = light in the crown, g = tint, b = random number.
// On bunches and bare twigs UV2.y is their size near by against that of a simple tree.
// CUSTOM0: x = rhythm of the bough, y = how far it swings here, z = random.
// Instance custom: x = brightness, y = warmth, z = random, w = kind of plant,
// see plant_seasons.gdshaderinc; for herbs 0 = evergreen,
// 1 = fades, 2 = turns rusty, 3 = fallen leaves; on dead wood 13 = little moss,
// 14 = mossy, 15 = bleached driftwood.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain_tex : repeat_enable, filter_nearest_mipmap;
// The same stack as pattern_tex, read in the cheapest way: leaves are small, and
// many lie behind each other.
uniform sampler2DArray leaf_tex : repeat_disable, filter_linear_mipmap;
uniform float tree_height = 14.0;
// 1 = snow lies only on the upper side of the boughs, see plant_style.gd.
uniform float painted_look = 0.0;
#include "include/night_fill.gdshaderinc"
// Boughs, twigs and leaves this close to the camera, metres, or in its line of sight to the
// player, draw back softly to where they grow from; small plants duck into the ground. 0 = never.
// Every piece moves as a whole and is always drawn full: nothing is thinned out or dotted.
uniform float draws_back = 2.1;
// Beside the player the free lane is only this share as wide as around the camera.
uniform float lane_share = 0.38;
// Small plants shrink into the ground at this distance; 0 = never. They also
// follow the drawn ground.
uniform float shrink_distance = 0.0;
// Blossoms are drawn so much larger from afar, or a meadow would lose its colours.
uniform float grow_with_distance = 0.0;
// Bunches of leaves (kind 7) are no flat pictures: each one bulges towards the viewer
// and is uneven, so one grows slowly through the other instead of jumping in front of
// it. Shares of its size; both 0 = flat as they used to be. The picture of a single
// bunch stays the same: every point only slides along the line of sight.
uniform float bunch_bulge = 0.7;
uniform float bunch_uneven = 0.6;
// Nobody sees the far side of a full cloud. A bunch that comes round its edge opens
// slowly: closed at the first number, full at the second (1 = faces the viewer, -1 =
// turned away). Both nearly equal = it appears all at once.
uniform vec2 bunch_opens = vec2(-0.50, -0.12);
// Between these distances from the eye, metres, a tree changes from its near shape to the
// simple one, and from that to the tiny one. Every piece grows or shrinks for itself
// (CUSTOM1, see `born` in plant_sketch.gd). Meshes only take turns where both look the same.
// As they stand here nothing ever changes; tree_kinds.gd sets them for the trees of a wood.
uniform vec2 near_until = vec2(1000000.0, 2000000.0);
uniform vec2 far_until = vec2(1000000.0, 2000000.0);
// How far a bunch leans to one side, share of its size, on simple trees too.
uniform float bunch_lean = 0.35;
global uniform float wetness;
global uniform vec3 sun_dir;
global uniform vec3 player_position;

const float MOST_SWING = 4.0;  // see plant_sketch.gd
const float MOST_WIND = 260.0;
const float MOST_BOUGHS = 160.0;  // further away only whole trees bend, metres
const float MOST_TREMBLE = 65.0;  // further away it is less than half a pixel, metres
const float MOST_CLUMP = 4.0;  // see plant_sketch.gd
const float DUCKS_WITHIN = 0.43;  // small plants keep a smaller circle free, share of draws_back
const float MOST_CLEAR = 24.0;  // no crown reaches further from its foot, metres
const float MOST_CARE = 45.0;  // single leaves only stir this close, metres
// Painted crowns only (kinds 7 and 8): the greens that differ from tree to tree,
// and what a leaf becomes on the sunny and on the shady side of its cloud.
const vec3 GREENS[3] = { vec3(1.28, 1.12, 0.72), vec3(1.00, 1.04, 0.90), vec3(0.74, 1.00, 1.40) };
const vec3 SUNNY = vec3(2.20, 1.90, 1.10);
const vec3 SHADY = vec3(0.82, 1.06, 1.35);
// Far trees are lighter all round, or they are dark dots on a bright meadow.
const float FAR_LIGHT = 0.55;
// From afar a wood is one calm surface: less yellow in the sun, less blue in the shade, trees more alike.
const vec3 FAR_SUNNY = vec3(1.62, 1.56, 1.02);
const vec3 FAR_SHADY = vec3(0.80, 0.94, 1.08);
const float FAR_ALIKE = 0.45;
const float FAR_TURN = 0.45;
const vec3 AUTUMN_SUNNY = vec3(1.30, 1.22, 1.00);
const vec3 AUTUMN_SHADY = vec3(0.62, 0.50, 0.62);
const float BARE = 0.40;  // fewer leaves than this and the twigs show
const vec3 CLEAN_SNOW = vec3(0.82, 0.82, 0.80);

varying float laden;  // snow on this part
varying vec3 base_normal;
varying vec3 local_pos;
varying vec3 lit_pos;
varying vec3 second_color;
varying float leaves_left;
varying float stirring;
varying float mossy;  // 0-1 on dead wood, -1 on living trees
varying float through;  // how much light passes
#include "include/surface_light.gdshaderinc"

bool is_kind(float kind, float number) {
	return abs(kind - number) < 0.5;
}

// How much of a piece is left: 1 = all, 0 = drawn back to its foot. Asks for the nearest gap between
// the line of sight and the line from the foot of the piece to this point.
float left_of(vec3 foot, vec3 point, float thick, vec3 viewer) {
	vec3 sight = player_position + vec3(0.0, 1.1, 0.0) - viewer;
	float far = length(sight);
	// A camera that looks at something else has no player to keep in view; the lane gets shorter little by little.
	sight *= max(far - 0.9, 0.0) / max(far, 0.01) * (1.0 - smoothstep(4.0, 10.0, far));
	vec3 along = point - foot;
	vec3 gap = foot - viewer;
	float a = dot(sight, sight);
	float b = dot(sight, along);
	float c = dot(along, along);
	float d = dot(sight, gap);
	float e = dot(along, gap);
	float on_piece = clamp((b * d - a * e) / max(a * c - b * b, 0.0001), 0.0, 1.0);
	float on_sight = a > 0.0001 ? clamp((d + b * on_piece) / a, 0.0, 1.0) : 0.0;
	on_piece = c > 0.0001 ? clamp((b * on_sight - e) / c, 0.0, 1.0) : 0.0;
	float near = length(gap + along * on_piece - sight * on_sight) - thick;
	float free = draws_back * mix(1.0, lane_share, on_sight);
	return smoothstep(0.30, 1.0, near / free);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float kind = UV2.x;
	vec3 viewer = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	if (shrink_distance > 0.0) {
		float away = distance(root.xz, viewer.xz) + INSTANCE_CUSTOM.z * 8.0;
		VERTEX = root + (VERTEX - root) * (1.0 + grow_with_distance * smoothstep(4.0, 22.0, away));
		VERTEX = mix(root, VERTEX, 1.0 - smoothstep(shrink_distance * 0.72, shrink_distance, away));
		// Snow buries small plants from below.
		// Herbs and ferns lie down flat under it, or the tips of their fronds would stick out as white shards.
		float buried = (is_kind(kind, 5.0) ? 1.30 : 0.32) * fresh_snow(root.y);
		if (season.x > 0.0 && root.y * climate_share > 215.0) {
			// Old snow lies deeper: ferns vanish as well.
			buried = max(buried, 0.70 * old_snow(root.xz, root.y, noise_tex));
		}
		VERTEX.y += drawn_height(root.xz, viewer) - smooth_height(root.xz) - buried;
		if (draws_back > 0.0 && CUSTOM1.w < 0.5 && !IN_SHADOW_PASS) {
			VERTEX.y = mix(root.y - 0.05, VERTEX.y, smoothstep(0.35, 1.0, distance(viewer, root + vec3(0.0, clamp(viewer.y - root.y, 0.0, 0.5), 0.0)) / (draws_back * DUCKS_WITHIN)));
		}
	}
	float up = max(VERTEX.y - root.y, 0.0);
	float speed = length(wind_vector);
	vec2 dir = wind_vector / max(speed, 0.001);
	vec2 across = vec2(-dir.y, dir.x);
	float luck = INSTANCE_CUSTOM.z;
	float own = luck * TAU;

	float viewer_away = distance(root, viewer);
	int species = int(INSTANCE_CUSTOM.w + 0.5);
	bool clump = is_kind(kind, 7.0);
	float simple = clamp((viewer_away - near_until.x) / (near_until.y - near_until.x), 0.0, 1.0);
	float part = 1.0;
	if (CUSTOM1.w > 0.5) {
		float tiny = clamp((viewer_away - far_until.x) / (far_until.y - far_until.x), 0.0, 1.0);
		int stage = int(CUSTOM1.w + 0.5);
		int pair = stage / 9;
		stage -= pair * 9;
		int born = stage / 3;
		int dies = stage % 3;
		// The new pieces grow first, then the old ones go, so the crown never gets thin.
		part = born == 0 ? 1.0 : smoothstep(0.0, 0.6, born == 1 ? simple : tiny);
		part *= dies == 0 ? 1.0 : 1.0 - smoothstep(0.4, 1.0, dies == 1 ? simple : tiny);
		// Exactly here the near mesh and the simple one of this tree look the same.
		part *= pair == 0 || (pair == 1) == (viewer_away < near_until.y) ? 1.0 : 0.0;
		VERTEX += mat3(MODEL_MATRIX) * CUSTOM1.xyz * (part - 1.0);
	}
	// Only what has gone as a whole may be left out: the points of one piece draw back unequally.
	bool gone = part < 0.004;
	if (draws_back > 0.0 && CUSTOM1.w > 0.5 && viewer_away < MOST_CLEAR + draws_back && !IN_SHADOW_PASS) {
		vec3 way = mat3(MODEL_MATRIX) * CUSTOM1.xyz * part;
		float wide = length(way);
		// Wood keeps its length and gets thinner. A trunk is solid, or it would shrink to a wire: the camera goes round it.
		bool wood = is_kind(kind, 9.0) || is_kind(kind, 10.0);
		float left = left_of(VERTEX - way, wood ? VERTEX - way : VERTEX, clump ? CUSTOM0.w * MOST_CLUMP * 0.5 : 0.0, viewer);
		float from_stem = distance(VERTEX.xz - way.xz, root.xz);
		left = wood ? mix(left, 1.0, max(smoothstep(0.17, 0.24, wide), 1.0 - smoothstep(0.45, 0.90, from_stem))) : left;
		VERTEX += way * (left - 1.0);
		part *= left;
	}
	if (clump || is_kind(kind, 10.0)) {
		float grown = mix(UV2.y, 1.0, simple);
		VERTEX += mat3(MODEL_MATRIX) * CUSTOM1.xyz * part * (grown - 1.0);
		part *= grown;
		UV2.y = clump ? CUSTOM0.z : 0.3;
	}
	// A closed bunch needs no wind and no colour, nor do the bare twigs of a tree in leaf.
	bool closed = gone || is_kind(kind, 10.0) && painted_leaf_share(species, luck) > BARE || clump && dot(normalize(NORMAL), normalize(viewer - VERTEX)) < bunch_opens.x - 0.05 && painted_leaf_share(species, luck) >= BARE;
	stirring = 0.0;
	// Nobody sees leaves move on distant slopes.
	if (viewer_away < MOST_WIND && !closed) {
		// The trunk leans with the gust and hardly swings.
		float gust = gust_at(root.xz, noise_tex);
		float push = speed * (0.30 + 0.95 * gust);
		float bend = up * up / (tree_height * tree_height);
		vec2 offset = dir * bend * push * (0.022 + 0.010 * swing(0.75 + luck * 0.35, own));
		offset += across * bend * push * 0.007 * swing(0.62 + luck * 0.3, own * 2.0);
		float sink = bend * push * 0.003;

		// Boughs follow later, the more so towards their ends. Spruce boughs are
		// heavy: slow, and rather up and down than sideways.
		float reach = CUSTOM0.y * MOST_SWING * (1.0 - smoothstep(MOST_BOUGHS * 0.6, MOST_BOUGHS, viewer_away));
		if (reach > 0.02) {
			float late = gust_at(root.xz - dir * reach * 5.0, noise_tex);
			float pull = speed * (0.12 + 0.95 * late);
			bool heavy = INSTANCE_CUSTOM.w < 0.5;
			float beat = swing((heavy ? 1.05 : 1.55) + luck * 0.3 + CUSTOM0.x * 0.35, own + CUSTOM0.x * TAU);
			float turn = swing(1.25 + CUSTOM0.x * 0.4, own * 1.7 + CUSTOM0.x * 11.0);
			reach /= 1.0 + pull * 0.05;
			offset += (dir * (0.0065 + 0.0050 * beat) + across * 0.0045 * turn) * reach * pull * (heavy ? 0.55 : 1.0);
			sink += reach * pull * (0.0060 * beat - (heavy ? -0.002 : 0.003));
		}
		// Twigs tremble softly, each for itself, and rest between the gusts.
		float lively = speed / (speed + 5.0) * (0.10 + 0.90 * gust * gust);
		if (viewer_away < MOST_TREMBLE) {
			float piece = CUSTOM0.z * TAU * 3.0 + dot(VERTEX, vec3(1.7, 1.1, 1.4));
			float tremble = swing(2.7 + CUSTOM0.z * 0.8, own + piece);
			float seen = COLOR.a * lively * (1.0 - smoothstep(MOST_TREMBLE * 0.7, MOST_TREMBLE, viewer_away));
			offset += (dir * tremble + across * swing(2.3, piece * 1.3 + 2.0) * 0.6) * seen * 0.034;
			sink += tremble * seen * 0.030;
		}
		VERTEX.xz += offset;
		VERTEX.y -= sink;
		stirring = lively * COLOR.a * (1.0 - smoothstep(MOST_CARE * 0.5, MOST_CARE, distance(VERTEX, viewer)));
	}

	// Twigs hold snow on every side that is not turned down.
	float holds = (UV2.x > 0.5 && UV2.x < 4.5) || UV2.x > 6.5 && UV2.x < 8.5 ? -0.45 : 0.05;
	laden = fresh_snow(VERTEX.y) * smoothstep(holds, 0.55, normalize(NORMAL).y);
	base_normal = NORMAL;
	local_pos = VERTEX - root;
	lit_pos = VERTEX;
	leaves_left = 1.0;
	mossy = INSTANCE_CUSTOM.w > 12.5 && INSTANCE_CUSTOM.w < 15.5 ? (INSTANCE_CUSTOM.w > 14.5 ? 0.0 : (INSTANCE_CUSTOM.w > 13.5 ? 1.0 : 0.25)) : -1.0;
	through = COLOR.a > 0.02 ? 1.0 : 0.0;
	second_color = vec3(0.52, 0.27, 0.006);
	vec2 corner = (fract(UV * 2.0) - 0.5) / 0.49;  // -1 to 1 across the bunch, see clump() in plant_sketch.gd
	if (closed) {
		VERTEX = root;
	} else if (is_kind(kind, 4.0) || clump || is_kind(kind, 8.0)) {
		// Which autumn colour: by tree, by piece, and the outside turns first.
		float turned = clamp(luck * 0.80 + COLOR.b * 0.35 + (COLOR.r - 0.5) * 0.35 - 0.05, 0.0, 1.0);
		vec3 leaf = leaf_color(species, turned);
		second_color = leaf_color(species, clamp(turned + 0.35 - luck * 0.5, 0.0, 1.0));
		float light = COLOR.r;
		vec3 shade = mix(vec3(0.26, 0.34, 0.34), vec3(1.12), light) * COLOR.g;
		leaves_left = leaf_share(species, luck);
		// Fruit trees flower before their leaves are out.
		if (species >= 5 && species <= 7 && season.x > 0.5 && COLOR.b < 0.86) {
			UV = UV - floor(UV * 2.0) * 0.5 + 0.5;
			leaf = species == 7 ? vec3(0.50, 0.36, 0.37) : vec3(0.49, 0.465, 0.445);
			second_color = leaf * vec3(1.0, 0.93, 0.94);
			shade = mix(vec3(0.52, 0.52, 0.60), vec3(1.05), light);
		}
		if (!is_kind(kind, 4.0)) {
			bool blossoms = species >= 5 && species <= 7 && season.x > 0.5 && COLOR.b < 0.86;
			float green = blossoms ? 0.0 : season.x + season.y;
			float from_afar = smoothstep(30.0, 170.0, viewer_away);
			vec3 own_green = mix(vec3(1.0), GREENS[int(fract(luck * 7.3) * 2.99)], green * (1.0 - FAR_ALIKE * from_afar));
			float by_day = smoothstep(-0.05, 0.10, sun_dir.y);
			float sunny = smoothstep(-0.25, 0.85, dot(normalize(NORMAL), sun_dir)) * by_day;
			sunny = max(sunny, FAR_LIGHT * by_day * smoothstep(90.0, 240.0, viewer_away));
			// In autumn every cloud of a crown has gone a little further or less far.
			turned = clamp(luck * 0.50 + fract(CUSTOM0.x * 3.7 + luck) * 0.50 + (COLOR.b - 0.5) * 0.18, 0.0, 1.0);
			leaf = mix(leaf, painted_autumn(species, turned), season.z);
			second_color = mix(second_color, painted_autumn(species, clamp(turned + 0.22, 0.0, 1.0)), season.z);
			leaves_left = painted_leaf_share(species, luck);
			vec3 lit = mix(mix(mix(SHADY, FAR_SHADY, from_afar), mix(SUNNY, FAR_SUNNY, from_afar), sunny), mix(AUTUMN_SHADY, AUTUMN_SUNNY, sunny), season.z + season.w);
			shade = mix(vec3(0.50), vec3(1.0), light) * COLOR.g * lit * own_green * (blossoms ? 0.6 : 1.0);
		}
		COLOR.rgb = leaf * shade;
		second_color *= shade;
		vec3 towards = normalize(viewer - VERTEX);
		if (clump) {
			float opened = leaves_left < BARE ? 1.0 : smoothstep(bunch_opens.x, bunch_opens.y, dot(normalize(NORMAL), towards));
			if (leaves_left < 0.02) {
				VERTEX = root;
			} else if (opened > 0.0) {
				float size = part * opened * CUSTOM0.w * MOST_CLUMP * length(MODEL_MATRIX[1].xyz);
				float roll = CUSTOM0.z * TAU * 5.0;
				vec3 aside = normalize(cross(abs(towards.y) > 0.9999 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), towards));
				vec3 above = cross(towards, aside);
				vec2 spread = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * corner;
				vec3 offset = aside * spread.x + above * spread.y;
				size *= leaves_left < BARE ? 0.55 : 1.0;  // dry leaves hang in small tufts
				VERTEX += offset * size;
				// Forward in the middle, back at the rim, a little by chance everywhere.
				float chance = fract(sin(dot(vec3(corner, UV2.y), vec3(12.99, 78.23, 37.72))) * 4375.85) - 0.5;
				// A simple bunch has only four corners: it just leans to one side.
				float lift = size * bunch_lean * dot(corner, vec2(cos(CUSTOM0.z * 44.0), sin(CUSTOM0.z * 44.0)));
				lift += size * (1.0 - simple) * (dot(corner, corner) > 1.5 ? 0.0 : bunch_bulge * (0.5 - 0.5 * dot(corner, corner)) + bunch_uneven * 2.0 * chance);
				VERTEX += (viewer - VERTEX) * min(lift / max(distance(viewer, VERTEX), 0.1), 0.5);
				// Each bunch is a little round itself.
				base_normal = normalize(normalize(NORMAL) + offset * 0.22);
			}
		} else if (is_kind(kind, 8.0) && leaves_left < BARE) {
			VERTEX = root;
		}
		// Against the sun a whole crown far away would be a black dot: it turns a
		// little towards the light instead.
		if (painted_look > 0.5 && !clump) {
			NORMAL = normalize(mix(normalize(NORMAL), sun_dir, FAR_TURN * smoothstep(-0.05, 0.10, sun_dir.y) * smoothstep(90.0, 240.0, viewer_away)));
			base_normal = NORMAL;
		}
	} else if (is_kind(kind, 10.0)) {
		if (painted_leaf_share(species, luck) > BARE) {
			VERTEX = root;
		}
	} else if (is_kind(kind, 2.0)) {
		float turned = fract(luck + dot(NORMAL, vec3(3.1, 5.3, 2.7)));
		float light = max(COLOR.g, 0.03);
		COLOR.rgb = mix(COLOR.rgb, leaf_color(0, turned) * light * 7.0, 1.0 - season.x);
		leaves_left = leaf_share(0, luck);
	} else if (is_kind(kind, 6.0)) {
		// Cherries in summer; pears and apples ripen into autumn.
		float ripe = species == 5 ? season.y : season.z + 0.55 * season.y;
		vec3 berry = mix(vec3(0.030, 0.008, 0.028), vec3(0.26, 0.020, 0.020), step(0.45 + 0.4 * season.z, UV2.y));
		if (ripe < 0.5 || (species != 5 && season.y > 0.5 && UV2.y > 0.6)) {
			VERTEX = root;
		}
		COLOR.rgb = species == 5 ? vec3(0.30, 0.012, 0.014) : (species == 6 ? vec3(0.34, 0.26, 0.030) : mix(vec3(0.44, 0.030, 0.020), vec3(0.42, 0.28, 0.030), smoothstep(0.35, 0.65, UV2.y)));
		COLOR.rgb = species == 10 ? berry : mix(COLOR.rgb, vec3(0.14, 0.22, 0.03), species == 5 ? 0.0 : season.y);
	} else if (species == 19 && (is_kind(kind, 1.0) || is_kind(kind, 3.0))) {
		// The larch is the only conifer that turns gold and drops its needles.
		float light = clamp(COLOR.g * 5.0, 0.12, 1.3);
		leaves_left = 1.0 - season.w * painted_look;
		COLOR.rgb = light * (leaf_color(19, luck) * (1.0 - season.w) + vec3(0.112, 0.082, 0.060) * season.w);
	} else if (INSTANCE_CUSTOM.w > 2.5 && is_kind(kind, 5.0)) {
		// Golden when they have just fallen, brown and wet after the winter.
		COLOR.rgb = mix(dot(COLOR.rgb, vec3(0.4)) * vec3(1.05, 0.62, 0.34), COLOR.rgb, season.z);
	} else if (COLOR.a > 0.02 && INSTANCE_CUSTOM.w > 0.5) {
		COLOR.rgb = herb_color(COLOR.rgb, INSTANCE_CUSTOM.w - 1.0);
	} else if (is_kind(kind, 1.0) || is_kind(kind, 3.0)) {
		// Young shoots are pale in spring, dark and full later on.
		COLOR.rgb *= season.x * vec3(1.0) + season.y * vec3(0.90, 0.90, 0.94) + season.z * vec3(1.02, 0.92, 0.88) + season.w * vec3(0.84, 0.88, 1.02);
	}
	COLOR.rgb *= INSTANCE_CUSTOM.x;
	COLOR.r *= INSTANCE_CUSTOM.y;
	second_color *= INSTANCE_CUSTOM.x;
	second_color.r *= INSTANCE_CUSTOM.y;
}

// x = something is there, y = brightness, z = twig or heart, w = number of the leaf.
vec4 cut_out(vec2 uv, float layer) {
	return texture(leaf_tex, vec3(uv, layer));
}

// A leafy piece seen from its edge would be a line: its leaves get smaller until nothing is left.
float edge_on(vec3 view_pos) {
	return 1.0 - smoothstep(0.13, 0.30, abs(dot(normalize(cross(dFdx(view_pos), dFdy(view_pos))), normalize(view_pos))));
}

void fragment() {
	float away = length(VERTEX);
	vec3 paint = COLOR.rgb;
	float kind = UV2.x;
	float leaf = through;
	float white_from = 0.0;
	float shade = 1.0;
	// Gaps finer than a pixel close instead of thinning the tree out. This asks for
	// the size on screen, so big pieces keep their ragged outline from afar.
	float far = smoothstep(0.004, 0.036, max(length(dFdx(UV)), length(dFdy(UV))));
	vec3 glow = vec3(0.70, 0.75, 0.40);
	if (is_kind(kind, 8.0)) {
		// Leaves lie on it too, or it would be a bare ball wherever no bunch hides it.
		vec4 leaves = cut_out(0.25 + 0.40 * (abs(fract(UV * vec2(4.0, 2.0)) - 0.5) - 0.25), CLUMPS);
		shade = 0.25 + 0.80 * leaves.y;
		glow = vec3(0.35, 0.40, 0.14);
	} else if (is_kind(kind, 7.0)) {
		vec4 bunch = cut_out(UV + stirring * 0.004 * vec2(sin(TIME * 4.3 + UV.y * 40.0 + UV2.y * 40.0), sin(TIME * 3.7 + UV.x * 44.0 + UV2.y * 60.0)), CLUMPS);
		float here = bunch.x * mix(step(bunch.w, leaves_left), leaves_left, far * step(leaves_left, 0.99));
		if (here < mix(0.45, 0.40, far)) {
			discard;
		} else {
			paint = mix(paint, second_color, smoothstep(0.35, 0.75, bunch.w));
			// Leaves are drawn softly, so the cloud reads as one round shape.
			shade = 0.30 + 1.05 * mix(bunch.y / max(bunch.x, 0.3), 0.66, 0.25 + 0.5 * far);
			// Thin at its rim, there the light comes through.
			glow = vec3(1.10, 1.05, 0.42) * (1.0 + 0.9 * smoothstep(0.55, 1.0, length(fract(UV * 2.0) - 0.5) * 2.0));
		}
	} else if (is_kind(kind, 4.0) || is_kind(kind, 2.0)) {
		float slim = kind < 3.0 && !IN_SHADOW_PASS ? max(edge_on(VERTEX), 1.0 - smoothstep(0.30, 0.95, away)) : 0.0;
		// Every leaf stirs a little for itself.
		vec2 uv = UV + stirring * 0.0075 * vec2(sin(TIME * 5.3 + UV.y * 71.0 + UV.x * 23.0 + UV2.y * 40.0), sin(TIME * 4.1 + UV.x * 83.0 + UV2.y * 60.0));
		bool on_tree = kind > 3.0;
		vec4 twig = on_tree ? cut_out(uv, SPRAYS) : pattern(uv, LEAVES);
		float number = on_tree ? twig.w : fract(floor(UV.x * 9.0) * 0.37 + floor(UV.y * 9.0) * 0.23 + UV2.y);
		float here = twig.x * mix(step(number, leaves_left), leaves_left, far * step(leaves_left, 0.99));
		if (here < mix(0.42, 0.20, far) + slim * 0.75) {
			// Without leaves the bare twig is left.
			if (!on_tree || twig.z < mix(0.34, 0.105, far)) {
				discard;
			}
			paint = mix(vec3(0.112, 0.084, 0.064), vec3(0.135, 0.122, 0.108), far);
			shade = 0.5 + twig.y;
			leaf = 0.0;
			white_from = 0.25;
		} else {
			paint = on_tree ? mix(paint, second_color, smoothstep(0.35, 0.75, number)) : paint;
			// The painted light, a little calmer from afar.
			float tone = twig.y / max(twig.x, 0.3);
			shade = on_tree ? 0.12 + 1.45 * mix(tone, 0.62, 0.35 * far) : 0.12 + 1.75 * mix(tone * 0.8, 0.5, 0.22 * far);
			glow = vec3(1.10, 1.05, 0.42);
		}
	} else if (is_kind(kind, 1.0) || is_kind(kind, 3.0)) {
		vec4 twig = cut_out(UV, NEEDLES);
		// In winter only the thin twigs of the larch are left.
		float bare = 1.0 - leaves_left;
		if (twig.x < mix(0.34, 0.10, far) + 0.38 * bare && !(kind > 2.5 && UV.y < 0.52 && bare < 0.5)) {
			discard;
		}
		float calm = kind > 2.5 ? 0.35 : 0.22 * smoothstep(25.0, 80.0, away);
		shade = 0.18 + 1.75 * mix(twig.y / max(twig.x * 1.25, 0.3), 0.5, calm);
	} else if (is_kind(kind, 5.0)) {
		vec4 herb = cut_out(UV, HERBS);
		if (herb.x < mix(0.45, 0.27, smoothstep(2.0, 14.0, away))) {
			discard;
		}
		float heart = smoothstep(0.35, 0.65, herb.z / herb.x);
		paint = mix(paint, second_color, heart);
		shade = 0.10 + 1.12 * herb.y / herb.x;
		glow = vec3(0.60, 0.62, 0.36);
	} else if (is_kind(kind, 6.0)) {
		leaf = 0.0;
	} else if (leaf < 0.5) {
		float height = local_pos.y;
		if (UV2.y < -0.5) {
			// Birch: white skin with dark dashes across, black and cracked at the foot.
			float dash = texture(noise_tex, vec2(UV.x * 1.9, UV.y * 0.22)).r;
			float worn = texture(noise_tex, UV * 0.33 + 0.4).r;
			float black = smoothstep(0.60, 0.68, dash) + smoothstep(0.60, 0.70, worn + 0.45 * smoothstep(1.6, 0.0, height));
			// Thin twigs are dark red-brown.
			paint = mix(paint * (0.75 + 0.5 * worn), vec3(0.040, 0.034, 0.032), clamp(black, 0.0, 1.0) * 0.88);
			shade = 1.0;
		} else {
			float rough = UV2.y > 0.0 && UV2.y <= 1.0 ? UV2.y : 1.0;  // meshes of MeshSketch store 9
			vec4 bark = pattern(UV * vec2(0.80, 1.05), BARK);
			float blotch = texture(noise_tex, UV * vec2(0.35, 0.50)).r;
			shade = mix(0.62 + 0.75 * blotch, 0.15 + 1.9 * bark.y, rough);
			// Lichen on old trunks, moss at their feet, first in the furrows.
			paint = mix(paint, vec3(0.200, 0.215, 0.165) * min(dot(paint, vec3(3.0)), 1.0), smoothstep(0.56, 0.66, blotch) * 0.55 * step(3.5, tree_height) * step(0.5, kind));
			float moss = smoothstep(2.6, 0.1, height) * smoothstep(0.30, 0.75, texture(noise_tex, local_pos.xz * 0.35 + height * 0.10).r + 0.30 - bark.x * 0.3);
			if (mossy > -0.5) {
				// Lying wood is green on its back, in patches; torn and cut faces are not.
				moss = step(0.5, kind) * mossy * smoothstep(0.05, 0.40, base_normal.y * 0.75 + (texture(noise_tex, UV * 0.41).r - 0.5) * 1.5 - bark.x * 0.12);
			}
			// Fresh cuts of the axe (kind 0) are bare.
			paint = mix(paint, vec3(0.060, 0.115, 0.016), moss * step(3.5, tree_height) * step(0.5, kind));
			// Soil and shadow where the trunk leaves the ground.
			shade *= mossy > -0.5 ? mix(0.62, 1.0, smoothstep(-0.7, 0.3, base_normal.y)) : max(mix(0.55, 1.0, smoothstep(-0.1, 0.5, height)), step(tree_height, 3.5));
		}
	}
	if (kind < 0.5) {
		shade = 0.68 + 0.64 * texture(grain_tex, vec2(local_pos.x + local_pos.z, local_pos.y) * 0.13).r;
	}
	ALBEDO = paint * shade * mix(1.0, 0.72, wetness);
	float white = 0.0;
	if (laden > 0.01) {
		float grain = texture(grain_tex, vec2(local_pos.x + local_pos.z, local_pos.y) * 0.13).r;
		float lies = laden;
		if (painted_look > 0.5 && (is_kind(kind, 1.0) || is_kind(kind, 3.0))) {
			// Deep along the spine, green where the tips hang down, bare from below.
			vec3 flat_side = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
			vec3 above = VIEW_MATRIX[1].xyz;
			flat_side *= dot(flat_side, above) < 0.0 ? -1.0 : 1.0;
			float edge = kind > 2.5 ? UV.y * 1.05 : max(abs(UV.x - 0.5) * 2.4, UV.y * 0.80);
			lies *= (1.0 - smoothstep(0.52, 0.66, edge + (grain - 0.5) * 0.30)) * smoothstep(-0.02, 0.10, dot(flat_side, VIEW)) * 1.5;
		} else if (is_kind(kind, 10.0)) {
			lies = smoothstep(0.25, 0.55, UV.y) * fresh_snow(lit_pos.y) * 1.8;
		}
		white = smoothstep(grain * 0.8, grain * 0.8 + 0.25, lies * 1.05 - white_from);
	}
	ALBEDO = mix(ALBEDO, painted_look > 0.5 ? CLEAN_SNOW : SNOW_COLOR, white * 0.92);
	EMISSION = glow_of_night(ALBEDO, sun_dir);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.25;
	// Light that comes through leaves turns warm and green.
	BACKLIGHT = ALBEDO * leaf * glow * (1.0 - white);
	// Same normal on both sides, so thin branches stay evenly lit.
	NORMAL = normalize((VIEW_MATRIX * vec4(base_normal, 0.0)).xyz);
}
