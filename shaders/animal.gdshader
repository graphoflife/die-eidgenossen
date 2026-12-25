shader_type spatial;
// Every animal. The mesh says what each corner belongs to, see
// scripts/life/models/animal_sketch.gd: UV2 = part and share along it,
// CUSTOM0 = where it lies when wing or tail is folded, CUSTOM1 = size, kind,
// gloss, sheen of its pattern, CUSTOM2 = colour and thinness, CUSTOM3 = second
// colour and how strong it is.
// Pose of one animal, see Animal.pose():
// INSTANCE_CUSTOM: x = part of the stride 0-1 on the ground, size of the wing beat in the
//   air; y = 1 on the ground with folded wings, 0 in the air; z = head down; w = head sideways.
// COLOR: x = 0 standing, 1 walking, 2 running, negative = right paw lifted; y = head pushed
//   forwards, metres; z = breast up, radians; w = body lowered, metres.
render_mode cull_disabled, specular_schlick_ggx;

const int SPINE = 0;
const int WING = 1;
const int FRONT_LEG = 2;
const int HIND_LEG = 3;
const int TAIL = 4;
const int EAR = 5;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D wing_picture : source_color, repeat_disable, filter_linear_mipmap_anisotropic;

group_uniforms joints;
uniform bool winged = false;
uniform vec2 hip_pivot = vec2(0.0);     // up, along
uniform vec2 neck_joint = vec2(0.0);
uniform vec2 skull_joint = vec2(0.0);
uniform float neck_bends = 0.5;
uniform float neck_stretch = 0.0;       // longer with the head down, metres
uniform float upright = 0.0;            // 1 = the legs stay plumb on a slope, the hooves flat on it
uniform float graze_step = 0.0;         // metres one front foot stands before the other when the head is down
uniform float graze_nod = 1.0;          // nod of a head that is at the grass
uniform vec2 front_leg[4];
uniform vec2 hind_leg[4];
uniform vec2 tail_joint = vec2(0.0);
uniform vec3 shoulder = vec3(0.0);
// Sculpted animals: the skin runs from the trunk into the legs without a seam.
// CUSTOM0 = how much a corner follows its leg, how much the lower jaw, share along the spine.
uniform bool soft_skin = false;
uniform vec4 front_lying = vec4(0.0);   // turn of the bones when it lies: three bones and the foot
uniform vec4 hind_lying = vec4(0.0);
uniform vec2 lying_high = vec2(0.0);    // height of shoulder and hip then; 0 = its legs only bend
uniform float ear_flick = 0.0;
uniform float mane_swings = 0.0;       // loose hair: CUSTOM0.z < 0, CUSTOM0.x = how loose
uniform float tail_swish = 0.0;         // against flies
uniform float chew_wide = 0.012;        // sideways way of the jaw, metres
uniform float posture = 0.0;            // slope of the standing body, level in flight

group_uniforms gait;
uniform float stride_walk = 0.1;        // metres per full stride
uniform float stride_run = 0.3;
uniform float stance_walk = 0.65;       // share of the stride a foot is on the ground
uniform float stance_run = 0.3;
uniform vec4 order_walk = vec4(0.0, 0.5, 0.0, 0.5);     // front left, front right, hind left, hind right
uniform vec4 order_run = vec4(0.0, 0.1, 0.5, 0.6);
uniform float step_high = 0.25;         // of the leg
uniform bool hops = false;              // both feet leave the ground at once
uniform vec2 air_front = vec2(-0.01, 0.01);
uniform vec2 air_hind = vec2(-0.01, 0.01);
uniform float air_toes = 1.2;
uniform float front_bend = 0.5;         // how far the lower leg folds back when lifted
uniform float hind_bend = 0.5;
uniform float leg_melts = 0.0;          // > 0: the top of a leg stays with the body and follows only from this share on
uniform float hind_crouch = 1.2;        // the lower hind leg lies down when the hips sink
uniform vec2 lying_feet = vec2(0.0);    // front, hind: forwards when the body sinks
uniform bool front_lifts = false;       // an upright body takes the front paws along
uniform vec2 paw_up = vec2(0.0);        // where a lifted paw goes

group_uniforms wing_and_tail;
uniform float beats = 9.0;
uniform float wing_length = 0.12;
uniform float wing_rise = 0.12;
uniform bool folds_up = false;          // like a butterfly
uniform float tail_fan = 0.2;
uniform float tail_bob = 0.0;
uniform float tail_sway = 0.0;
uniform float tail_speed = 2.0;
uniform float tail_raised = 0.0;        // while walking
uniform float tail_curl = 0.0;          // hangs or lies in a bow
uniform float swims = 0.0;              // body wave of a fish, metres
uniform float swim_length = 0.3;
uniform float breath = 0.012;
uniform float breaths = 0.6;
uniform float fluff = 0.0;              // feathers raised against the cold, metres

group_uniforms look;
uniform vec3 sheen_a : source_color = vec3(0.1, 0.5, 0.3);
uniform vec3 sheen_b : source_color = vec3(0.4, 0.15, 0.5);
uniform vec4 below : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // underside of the wings, a = strength
uniform float waterline = -1000.0;       // level of the water it swims in, metres
uniform vec3 water_tint : source_color = vec3(0.10, 0.36, 0.38);
uniform float shadow_slimmer = 0.004;
uniform float fur_long = 0.02;
uniform float pattern_size = 0.03;      // stripes, patches
uniform float relief = 1.0;
// How strong the colours of fur and feathers are, 1 = as painted.
uniform float coat_color = 0.80;
uniform float shaggy = 0.0;              // 1 = rough coat of a wild animal: locks, dark lines, ragged outline
uniform float curl = 0.0;                // a sleeper rolled up on its side of the fire, radians per metre
uniform float sleek = 0.0;               // 1 = short smooth coat

varying vec3 lit_pos;
varying vec4 base_thin;
varying vec4 second_amount;
varying flat int kind;
varying vec3 size_gloss_sheen;
varying vec3 rest_pos;
varying float luck;
varying float closed;               // 1 = part of a folded wing
#define ROOFED_SURFACE
#include "include/room.gdshaderinc"
#include "include/surface_light.gdshaderinc"

vec3 pitched(vec3 v, float a) {
	return vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec2 turned(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

vec3 yawed(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a));
}

float angle_of(vec2 v) {
	return atan(v.y, v.x);
}

float between(float a, float b) {
	return mod(b - a + PI, TAU) - PI;
}

// Way of a foot from where it stands: x = up, y = back. phase 0-1.
vec2 foot_way(float phase, float stance, float stride, float high) {
	if (phase < stance) {
		return vec2(0.0, (phase / stance - 0.5) * stance * stride);
	}
	float s = (phase - stance) / (1.0 - stance);
	float forward = s * s * (3.0 - 2.0 * s);
	return vec2(sin(PI * s) * high * (1.2 - 0.4 * s), (0.5 - forward) * stance * stride);
}

// A leg of three bones and a foot: finds its joints for a hip and a foot that
// are given, then moves the corner with the bone it belongs to.
// down, lies: turn of the bones of a lying animal, and how far it is down.
void bend_leg(inout vec3 v, inout vec3 n, vec2 rest[4], vec2 hip, vec2 foot, float lift, float lower_turn, float crouch, float toes, float share, vec4 down, float lies) {
	vec2 whole = rest[3] - rest[0];
	float reach = length(rest[1] - rest[0]) + length(rest[2] - rest[1]) + length(rest[3] - rest[2]);
	float far = length(foot - hip);
	foot = hip + (foot - hip) * min(1.0, reach * 0.995 / max(far, 0.0001));
	far = min(far, reach * 0.995);
	float short_by = clamp(1.0 - far / length(whole), 0.0, 1.0);
	float swing = between(angle_of(whole), angle_of(foot - hip));
	float lower = swing * 0.8 + lift * lower_turn + short_by * crouch;
	vec2 heel = foot - turned(rest[3] - rest[2], lower);
	// Two bones from the hip to the heel.
	float a = length(rest[1] - rest[0]);
	float b = length(rest[2] - rest[1]);
	vec2 way = heel - hip;
	float d = clamp(length(way), abs(a - b) + 0.0001, (a + b) * 0.999);
	if (length(way) > d) {
		heel = hip + normalize(way) * d;
	}
	float open = acos(clamp((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0));
	vec2 r0 = rest[1] - rest[0];
	vec2 r1 = rest[2] - rest[0];
	float sense = r1.x * r0.y - r1.y * r0.x < 0.0 ? -1.0 : 1.0;
	float upper = angle_of(way) + open * sense;
	vec2 knee = hip + vec2(cos(upper), sin(upper)) * a;
	vec2 from[4] = {hip, knee, heel, foot};
	float turn[4];
	turn[0] = between(angle_of(r0), angle_of(knee - hip));
	turn[1] = between(angle_of(rest[2] - rest[1]), angle_of(heel - knee));
	turn[2] = between(angle_of(rest[3] - rest[2]), angle_of(foot - heel));
	turn[3] = toes;
	if (lies > 0.0) {
		for (int i = 0; i < 4; i++) {
			turn[i] = mix(turn[i], down[i], lies);
		}
		from[1] = hip + turned(rest[1] - rest[0], turn[0]);
		from[2] = from[1] + turned(rest[2] - rest[1], turn[1]);
		from[3] = from[2] + turned(rest[3] - rest[2], turn[2]);
	}
	int bone = clamp(int(share), 0, 3);
	int other = share - float(bone) > 0.5 ? min(bone + 1, 3) : max(bone - 1, 0);
	float near = fract(share) > 0.5 ? 1.0 - fract(share) : fract(share);
	float blend = other == bone || share >= 4.0 ? 0.0 : 0.5 * (1.0 - smoothstep(0.0, 0.3, near));
	vec2 p = from[bone] + turned(v.yz - rest[bone], turn[bone]);
	vec2 q = from[other] + turned(v.yz - rest[other], turn[other]);
	v.yz = mix(p, q, blend);
	n.yz = turned(n.yz, mix(turn[bone], turn[bone] + between(turn[bone], turn[other]), blend));
}

float dice(float x) {
	return fract(sin(x * 91.7) * 4375.85);
}

// Now and then a short burst, like an ear that shakes off a fly. -1 to 1.
float burst(float time, float seed, float often) {
	float t = time + seed * 7.0;
	float cell = floor(t);
	float at = (t - cell) * 2.6;
	return dice(cell + seed) < often && at < 1.0 ? sin(at * TAU * 2.0) * (1.0 - at) * sin(at * PI) * 1.6 : 0.0;
}

// Head and neck: nod, look around, chew. The skull stays level when the body tilts.
void move_spine(inout vec3 v, inout vec3 n, float share, float lean, float nod, float look, float thrust, float seed) {
	float neck = clamp(share, 0.0, 1.0);
	float skull = clamp(share - 1.0, 0.0, 1.0);
	float level = -lean - nod * (1.0 - neck_bends);
	vec3 joint = vec3(0.0, skull_joint);
	float skull_yaw = look * 0.72 * skull;
	v = yawed(pitched(v - joint, level * skull), skull_yaw) + joint;
	n = yawed(pitched(n, level * skull), skull_yaw);
	v.z -= neck_stretch * clamp(nod, 0.0, 1.0) * neck;
	joint = vec3(0.0, neck_joint);
	float neck_yaw = look * 0.28 * neck;
	v = yawed(pitched(v - joint, -nod * neck_bends * neck), neck_yaw) + joint;
	n = yawed(pitched(n, -nod * neck_bends * neck), neck_yaw);
	v.z -= thrust * neck;
	if (share < 1.0) {
		v.xy += n.xy * breath * abs(hip_pivot.x) * sin(TIME * breaths * TAU + seed) * (1.0 - neck);
	}
}

void vertex() {
	int part = int(UV2.x + 0.5);
	float share = UV2.y;
	float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	vec3 folded_at = CUSTOM0.xyz;
	// Every animal has its own size; that tells them apart.
	luck = fract(length(MODEL_MATRIX[0].xyz) * 23.0);
	float seed = luck * 40.0;
	float grounded = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float air = 1.0 - grounded;
	float phase = INSTANCE_CUSTOM.x;
	float going = COLOR.x;
	float lean = COLOR.z - air * posture * float(winged);
	float sink = COLOR.w;
	float beat_angle = TIME * beats * TAU + seed;
	rest_pos = VERTEX;
	closed = part == WING && !folds_up ? grounded : 0.0;

	if (part == WING) {
		vec3 joint = vec3(side * shoulder.x, shoulder.yz);
		float size = INSTANCE_CUSTOM.x * (1.0 - smoothstep(0.35, 0.75, grounded));
		vec3 spread = v - joint;
		float out_there = abs(spread.x) / wing_length;
		if (folds_up) {
			float lift = wing_rise + size * sin(beat_angle - out_there * 0.5);
			lift = mix(lift, 1.50, grounded);
			v = joint + vec3(side * cos(lift), sin(lift), 0.0) * abs(spread.x) + vec3(0.0, spread.y, spread.z);
			n = vec3(-side * sin(lift), cos(lift), 0.0);
		} else {
			// In the frame of the level body. The tip follows the shoulder a little later,
			// and the hand is drawn in on the way up.
			spread = pitched(spread, posture);
			n = pitched(n, posture);
			float wave = sin(beat_angle - out_there * 0.95);
			float rising = max(cos(beat_angle - 0.3), 0.0) * clamp(size * 1.4, 0.0, 1.0);
			float lift = wing_rise * out_there + size * (wave * (0.55 + 0.45 * out_there) + 0.12);
			float twist = -0.28 * size * cos(beat_angle - out_there * 0.9) * out_there;
			spread.y += spread.z * twist;
			float narrow = 1.0 - 0.30 * rising * smoothstep(0.25, 1.0, out_there);
			spread.z += rising * 0.16 * wing_length * smoothstep(0.35, 1.0, out_there);
			spread = vec3(side * cos(lift) * abs(spread.x) * narrow - side * sin(lift) * spread.y, sin(lift) * abs(spread.x) * narrow + cos(lift) * spread.y, spread.z);
			n = vec3(n.x * cos(lift) - side * n.y * sin(lift), n.y * cos(lift) + side * n.x * sin(lift), n.z);
			spread = pitched(spread, -posture) + joint;
			n = pitched(n, -posture);
			// Folding: first the wing comes down to the body, then the feathers close.
			float close = smoothstep(0.0, 1.0, grounded);
			v = mix(spread, folded_at, close);
			n = normalize(mix(n, TANGENT, close));
			v += TANGENT * fluff * 0.8 * close;
		}
	} else if (part == TAIL) {
		if (winged) {
			float fan = air * clamp(tail_fan + max(COLOR.z, 0.0) * 1.3, 0.0, 1.0);
			v = mix(folded_at, v, fan);
			n = normalize(mix(TANGENT, n, fan));
		}
		float wag = sin(TIME * tail_speed * TAU + seed);
		float slow = sin(TIME * tail_speed * 0.37 * TAU + seed * 1.7);
		vec3 joint = vec3(0.0, tail_joint);
		vec3 t = v - joint;
		float up = wag * tail_bob + (tail_raised * clamp(going, 0.0, 1.0) + tail_curl * slow) * share - air * COLOR.z * 0.5;
		float across = (wag * 0.6 + slow * 0.4) * tail_sway * share * share;
		if (tail_swish > 0.0) {
			// The tuft follows the root of the tail.
			across += tail_swish * burst(TIME * 0.32 - share * 0.10, luck * 17.0, 0.6) * (0.35 + 0.65 * share);
			up += tail_swish * 0.25 * abs(burst(TIME * 0.32 - share * 0.10, luck * 17.0, 0.6)) * share;
		}
		v = yawed(pitched(t, -up), across) + joint;
		n = yawed(pitched(n, -up), across);
	} else if (part == EAR) {
		float shake = ear_flick * burst(TIME * 0.45, luck * 31.0 + side, 0.45);
		vec3 t = v - CUSTOM0.xyz;
		float far_out = clamp(abs(t.x) * 9.0, 0.0, 1.0);
		v = yawed(pitched(t, shake * 0.5), side * shake * (0.5 + 0.5 * far_out)) + CUSTOM0.xyz;
		n = yawed(pitched(n, shake * 0.5), side * shake);
		move_spine(v, n, share, lean, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, COLOR.y, seed);
	} else if (part == SPINE) {
		if (soft_skin && CUSTOM0.y > 0.0 && CUSTOM0.z >= 0.0) {
			// The lower jaw goes round, not up and down.
			float chews = clamp(INSTANCE_CUSTOM.y - 1.0, 0.0, 1.0) * CUSTOM0.y;
			float round_goes = TIME * 1.15 * TAU + seed;
			v += vec3(sin(round_goes) * chew_wide, -0.45 * chew_wide * (0.7 + cos(round_goes)), 0.0) * chews;
		}
		if (mane_swings > 0.0 && CUSTOM0.z < 0.0) {
			// Wind plays in it; at every stride it flies up and falls back.
			float loose = CUSTOM0.x * mane_swings;
			float wave = sin(TIME * 1.7 + v.z * 5.0 + seed);
			float beat = sin(phase * TAU + v.z * 1.6);
			v += vec3(side * (0.010 * wave + 0.030 * going * (0.6 + beat)), 0.020 * going * beat, 0.008 * wave + 0.045 * going) * loose;
		}
		move_spine(v, n, share, lean, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, COLOR.y, seed);
		if (share < 1.0) {
			v += n * fluff * (1.0 - clamp(share, 0.0, 1.0)) * grounded;
		}
		if (swims > 0.0) {
			float along = v.z / swim_length + 0.5;
			v.x += swims * along * along * sin(TIME * tail_speed * TAU + seed - along * 4.2) * (0.35 + INSTANCE_CUSTOM.x);
		}
	}

	if (part == FRONT_LEG || part == HIND_LEG) {
		bool front = part == FRONT_LEG;
		int which = (front ? 0 : 2) + (side < 0.0 ? 0 : 1);
		vec2 rest[4] = hind_leg;
		if (front) {
			rest = front_leg;
		}
		vec2 hip = turned(rest[0] - hip_pivot, lean) + hip_pivot - vec2(sink, 0.0);
		vec2 foot = rest[3];
		float long = rest[0].x - rest[3].x;
		float strength = clamp(going, 0.0, 1.0);
		vec2 way;
		if (hops) {
			// Push off backwards, swing forwards, land.
			way = vec2(sin(PI * phase) * 0.35, sin(TAU * phase) * 0.55) * long;
		} else {
			float run = clamp(going - 1.0, 0.0, 1.0);
			float stance = mix(stance_walk, stance_run, run);
			way = foot_way(fract(phase + mix(order_walk[which], order_run[which], run)), stance, mix(stride_walk, stride_run, run), long * step_high * (1.0 + 0.5 * run));
		}
		foot += way * strength;
		if (front) {
			foot.y += side * graze_step * smoothstep(0.55, 1.0, INSTANCE_CUSTOM.z / graze_nod) * (1.0 - strength);
		}
		foot.y -= (front ? lying_feet.x : lying_feet.y) * clamp(sink / max(long, 0.001), 0.0, 1.0);
		float lift = clamp(way.x / long * 2.5, 0.0, 1.2) * strength;
		float toes = lift * 0.9;
		if (front && going < 0.0 && side > 0.0) {
			vec2 paw = turned(paw_up - hip_pivot, lean) + hip_pivot - vec2(sink, 0.0);
			foot = mix(foot, paw, -going);
			toes = -going * 1.2;
			lift = -going;
		}
		if (front && front_lifts) {
			float up = smoothstep(0.35, 0.9, lean);
			foot = mix(foot, hip + turned(rest[3] - rest[0], lean * 0.55) * vec2(0.62, 0.62), up);
			toes += up * 0.8;
		}
		if (air > 0.0) {
			vec2 tucked = hip + turned(front ? air_front : air_hind, lean);
			foot = mix(foot, tucked, air);
			toes = mix(toes, air_toes, air);
		}
		vec3 still = pitched(v - vec3(0.0, hip_pivot), lean) + vec3(0.0, hip_pivot) - vec3(0.0, sink, 0.0);
		vec3 still_n = pitched(n, lean);
		float lies = 0.0;
		float down_at = front ? lying_high.x : lying_high.y;
		if (down_at > 0.0) {
			lies = smoothstep(0.30, 1.0, (rest[0].x - hip.x) / (rest[0].x - down_at));
		}
		bend_leg(v, n, rest, hip, foot, lift, front ? front_bend : hind_bend, front ? 0.0 : hind_crouch, toes, share, front ? front_lying : hind_lying, lies);
		if (part == HIND_LEG) {
			v.x += side * 0.10 * lies * long * smoothstep(0.5, 1.5, share);
		}
		if (soft_skin && CUSTOM0.x < 1.0) {
			vec3 w = VERTEX;
			vec3 m = NORMAL;
			move_spine(w, m, CUSTOM0.z, lean, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, COLOR.y, seed);
			vec3 pivot = vec3(0.0, hip_pivot);
			w = pitched(w - pivot, lean) + pivot;
			w.y -= sink;
			v = mix(w, v, CUSTOM0.x);
			n = normalize(mix(pitched(m, lean), n, CUSTOM0.x));
		}
		if (leg_melts > 0.0) {
			float follows = smoothstep(0.0, leg_melts, share);
			v = mix(still, v, follows);
			n = mix(still_n, n, follows);
		}
	} else {
		vec3 pivot = vec3(0.0, hip_pivot);
		v = pitched(v - pivot, lean) + pivot;
		v.y -= sink;
		n = pitched(n, lean);
	}

	if (soft_skin) {
		// Whoever lies presses its belly flat.
		v.y = mix(v.y, max(v.y, 0.03 + 0.10 * (v.y - 0.03)), step(v.y, 0.03) * step(0.05, sink));
	}
	if (upright > 0.0) {
		vec3 plumb = normalize(vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y));
		vec2 slip = plumb.xz / max(plumb.y, 0.5) * upright;
		v.xz += slip * max(v.y, 0.0);
		n.y -= dot(slip, n.xz);
	}
	if (curl > 0.0) {
		float round_by = v.z * curl;
		float out_by = 1.0 / curl - v.x;
		v = vec3(1.0 / curl - out_by * cos(round_by), v.y, out_by * sin(round_by));
		n = vec3(n.x * cos(round_by) + n.z * sin(round_by), n.y, n.z * cos(round_by) - n.x * sin(round_by));
	}
	base_thin = vec4(CUSTOM2.rgb * CUSTOM2.rgb, CUSTOM2.a);
	second_amount = vec4(CUSTOM3.rgb * CUSTOM3.rgb, CUSTOM3.a);
	kind = int(CUSTOM1.y + 0.5);
	size_gloss_sheen = CUSTOM1.xzw;
	NORMAL = normalize(n);
	if (IN_SHADOW_PASS) {
		// A slimmer body casts the shadow, so small animals do not darken themselves.
		v -= NORMAL * shadow_slimmer * (1.0 - CUSTOM2.a) * (part == FRONT_LEG || part == HIND_LEG ? 0.15 : 1.0);
	}
	VERTEX = v;
	lit_pos = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
}

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	open_air = in_room(lit_pos) ? 0.0 : 1.0;
	vec3 base = base_thin.rgb;
	vec3 second = second_amount.rgb;
	float amount = second_amount.a;
	float thin = base_thin.a;
	vec3 color = base;
	float gloss = size_gloss_sheen.y;
	vec2 slope = vec2(0.0);         // relief along UV.x and UV.y
	vec2 foot = fwidth(UV);
	vec3 seen = VIEW;
	float under = FRONT_FACING ? 0.0 : 1.0;
	if (closed > 0.5 && !FRONT_FACING) {
		// Folded feathers always show their upper side.
		under = 0.0;
		NORMAL = -NORMAL;
	}
	vec3 glow = vec3(0.0);

	if (kind < 10 && kind > 0) {
		// Rows of feathers like tiles: the one nearer to the head lies on top.
		float detail = 1.0 - smoothstep(0.25, 0.8, max(foot.x, foot.y));
		float row = floor(UV.y) - 1.0;
		float along = 0.0;
		float x = 0.0;
		float edge = 1.0;
		vec2 id = vec2(0.0);
		for (int i = 0; i < 2; i++) {
			float shift = UV.x + 0.5 * mod(row, 2.0) + 0.10 * sin(row * 7.3);
			x = fract(shift) - 0.5;
			id = vec2(floor(shift), row);
			along = (UV.y - row) / 1.62;
			edge = 1.0 - 1.52 * x * x + 0.10 * (random(id + 3.0) - 0.5) - along;
			if (edge > 0.0) {
				break;
			}
			row += 1.0;
		}
		float own = random(id);
		float mark = 0.35;
		if (kind == 1) {
			mark = mix(0.30, smoothstep(0.34, 0.0, edge), detail);
		} else if (kind == 2) {
			mark = mix(0.38, 1.0 - smoothstep(0.10, 0.22, abs(x) + 0.10 * along), detail);
		} else if (kind == 3) {
			mark = mix(0.5, smoothstep(-0.35, 0.35, sin((edge + 0.35 * x * x) * 21.0)), detail);
		} else if (kind == 4) {
			mark = mix(0.12, 1.0 - smoothstep(0.10, 0.20, length(vec2(x, (edge - 0.13) * 1.1))), detail);
		} else {
			float fine = 1.0 - smoothstep(0.04, 0.14, foot.y);
			float wobble = texture(noise_tex, UV * 0.13).r * 9.0;
			mark = mix(0.45, smoothstep(-0.3, 0.3, sin(UV.y * 26.0 + wobble + x * 2.0)), fine);
		}
		color = mix(base, second, amount * mark);
		// Each feather a little different, darker where the next one shades it.
		color *= mix(1.0, (0.90 + 0.20 * own) * (1.06 - 0.26 * smoothstep(0.50, 0.95, 1.0 - edge) * (1.0 - along)) * (0.86 + 0.14 * smoothstep(0.0, 0.10, edge)), detail);
		float barbs = 1.0 - smoothstep(0.03, 0.12, foot.x);
		color *= 1.0 + 0.10 * barbs * sin((abs(x) * 34.0 - along * 30.0));
		slope = vec2(x * 0.9, -0.45 + 0.9 * along) * detail * relief * 0.28;
	} else if (kind == 10 || kind == 11) {
		// A big feather: shaft, barbs, paler or darker rim.
		float rim = smoothstep(0.78, 0.96, abs(UV.x)) + smoothstep(0.95, 0.99, UV.y);
		float mark = clamp(rim, 0.0, 1.0);
		if (kind == 11) {
			mark = smoothstep(-0.25, 0.25, sin(UV.y * 40.0 + abs(UV.x) * 2.5));
		}
		color = mix(base, second, amount * mark);
		float shaft = 1.0 - smoothstep(0.03 + foot.x * 0.5, 0.09 + foot.x, abs(UV.x));
		color = mix(color, color * 0.45 + 0.012, shaft * 0.7);
		float barbs = 1.0 - smoothstep(0.02, 0.09, foot.y);
		color *= 1.0 + 0.13 * barbs * sin(UV.y * 130.0 + abs(UV.x) * 14.0);
		color *= 0.86 + 0.18 * smoothstep(1.0, 0.35, abs(UV.x));
		slope = vec2(UV.x * 0.35, 0.0) * relief;
		if (under > 0.5) {
			color = mix(color, below.rgb, below.a);
		}
	} else if (kind >= 20 && kind < 30) {
		// Fur: long thin strands, tufts, and the pattern of the coat.
		vec2 strand = UV / fur_long;
		float bend = texture(noise_tex, UV * 7.0).r - 0.5;
		strand.x += bend * 0.35;
		float hair = texture(noise_tex, strand * vec2(1.10, 0.13)).r;
		float tuft = texture(noise_tex, strand * vec2(0.33, 0.07) + 0.3).r;
		float detail = (1.0 - smoothstep(0.10, 0.45, foot.x / fur_long)) * (1.0 - 0.72 * sleek);
		float mark = 0.0;
		if (kind == 21) {
			// Rings around the body, broken and uneven.
			float wobble = (texture(noise_tex, UV * 2.2).r - 0.5) * 3.4 + (hair - 0.5) * 0.9;
			mark = smoothstep(0.0, 0.75, sin(UV.y / pattern_size * TAU + wobble)) * smoothstep(0.34, 0.62, texture(noise_tex, UV * vec2(4.0, 2.5) + 0.2).r + 0.04) * (0.55 + 0.45 * hair);
		} else if (kind == 22) {
			// Every hair has a dark and a light band.
			mark = mix(0.45, smoothstep(0.25, 0.75, 0.45 * texture(noise_tex, strand * vec2(1.3, 0.55) + 0.7).r + 0.55 * hair), detail);
		} else if (kind == 23) {
			vec2 q = rest_pos.zy / pattern_size + vec2(luck * 7.0, sign(rest_pos.x) * 0.27);
			mark = smoothstep(0.50, 0.545, texture(noise_tex, q * 0.10).r + (hair - 0.5) * 0.05);
		} else {
			mark = hair;
		}
		color = mix(base, second, amount * mark);
		color *= mix(1.0, 0.62 + 0.78 * hair, detail * 0.75) * mix(0.80 + 0.40 * tuft, 0.95 + 0.10 * tuft, max(sleek, shaggy * 0.9));
		slope = vec2((hair - 0.5) * 1.0 * detail + (tuft - 0.5) * 0.5 * (1.0 - 0.85 * sleek), 0.0) * relief;
		if (shaggy > 0.0) {
			// Locks lie over each other along the body: still seen where single hairs are not.
			vec2 bent = vec2(texture(noise_tex, rest_pos.zy * 0.83 + luck).r, texture(noise_tex, rest_pos.yz * 0.61 + 0.4).r) - 0.5;
			vec2 lock_at = vec2(strand.x + strand.y * 0.10, strand.y) * vec2(0.42, 0.071) + bent * vec2(0.22, 1.6) + 0.6;
			float lock = texture(noise_tex, lock_at).r;
			float gap = texture(noise_tex, lock_at * vec2(2.1, 1.5) + 0.37).r;
			float seen_locks = shaggy * (1.0 - smoothstep(0.35, 1.3, foot.x / fur_long));
			color *= mix(1.0, 0.70 + 0.60 * smoothstep(0.25, 0.75, lock), seen_locks);
			color *= 1.0 - 0.32 * seen_locks * smoothstep(0.46, 0.30, gap);
			// From afar: worn and thick places, darker lines that run down the flanks.
			float worn = texture(noise_tex, vec2(rest_pos.z * 1.5 + rest_pos.y * 0.35, rest_pos.y * 0.55) + luck).r;
			color *= 1.0 + shaggy * 0.60 * (worn - 0.5);
			// Bleached tips.
			color += color * 0.18 * seen_locks * smoothstep(0.60, 0.78, gap);
			slope += vec2((lock - 0.5) * 1.0, (gap - 0.5) * 0.4) * seen_locks * relief;
		}
		// Light catches in the hairs along the outline.
		float grazing = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		color *= 1.0 + 0.55 * grazing * grazing;
		thin = max(thin, 0.25 * grazing);
		// Hairs stand out from the outline, the gaps between them are open.
		float near_by = shaggy * (1.0 - smoothstep(0.12, 0.5, foot.x / fur_long));
		if (near_by > 0.05 && grazing > 1.0 - 0.20 * near_by * smoothstep(0.62, 0.38, hair)) {
			discard;
		}
	} else if (kind == 30) {
		float grain = texture(noise_tex, UV * vec2(60.0, 12.0)).r;
		color = mix(base, second, amount * smoothstep(-0.2, 0.4, sin(UV.y * TAU / max(size_gloss_sheen.x, 0.0005))));
		color *= 0.85 + 0.3 * grain;
	} else if (kind == 31) {
		float ring = abs(fract(UV.y / size_gloss_sheen.x) - 0.5) * 2.0;
		float detail = 1.0 - smoothstep(0.2, 0.7, foot.y / size_gloss_sheen.x);
		color = mix(base, second, amount * smoothstep(0.65, 0.95, ring) * detail);
		slope.y = (fract(UV.y / size_gloss_sheen.x) - 0.5) * 0.3 * detail * relief;
	} else if (kind == 40) {
		// Eye: pupil, streaked iris, dark rim, and the lid around it.
		vec2 p = UV;
		// Upright slit of a cat, level bar of a goat.
		p.x *= 1.0 + 1.6 * max(size_gloss_sheen.x, 0.0);
		p.y *= 1.0 + 1.6 * max(-size_gloss_sheen.x, 0.0);
		float r = length(UV) * 2.0;
		float soft = max(fwidth(r), 0.02);
		float pupil = smoothstep(amount * 0.62 - soft, amount * 0.62 + soft, length(p) * 2.0);
		float ray = texture(noise_tex, vec2(atan(UV.x, UV.y) * 0.9, r * 0.1)).r;
		color = mix(vec3(0.004), base * (0.65 + 0.75 * ray) * mix(1.25, 0.6, smoothstep(0.2, 0.62, r)), pupil);
		color = mix(color, vec3(0.006, 0.005, 0.005), smoothstep(0.56, 0.68, r));
		// The bright sky in the wet eye.
		vec3 up = VIEW_MATRIX[1].xyz;
		float shine = smoothstep(0.965, 0.985, dot(NORMAL, normalize(VIEW + up * 0.75 + vec3(-0.28, 0.0, 0.0))));
		color += vec3(0.70, 0.78, 0.88) * shine;
		color += vec3(0.016, 0.018, 0.022) * smoothstep(0.1, 0.9, dot(NORMAL, up)) * (1.0 - smoothstep(0.6, 0.7, r));
		gloss *= 0.4;
	} else if (kind == 50) {
		// Glassy wing with veins.
		float vein = smoothstep(0.80, 0.97, abs(sin(UV.x * 21.0 + sin(UV.y * 9.0)))) + smoothstep(0.90, 0.98, abs(sin(UV.y * 34.0)));
		color = mix(base, second, clamp(vein, 0.0, 1.0) * amount);
	} else if (kind == 51) {
		// Butterfly: a painted picture, upper side left, lower side right.
		vec4 picture = texture(wing_picture, vec2((UV.x + under) * 0.5, UV.y));
		if (picture.a < 0.5) {
			discard;
		}
		color = picture.rgb;
	} else if (kind == 60) {
		// Fish: fine scales, spots with pale rings.
		vec2 q = UV * 260.0;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 c = fract(q) - 0.5;
		float detail = 1.0 - smoothstep(0.3, 0.9, max(fwidth(q.x), fwidth(q.y)));
		color *= 1.0 + 0.22 * detail * (0.5 - length(c) * 1.6);
		vec2 cell = UV / pattern_size;
		vec2 id = floor(cell);
		vec2 off = fract(cell) - 0.5 - (vec2(random(id), random(id + 7.0)) - 0.5) * 0.5;
		float d = length(off * vec2(1.0, 0.85));
		float there = step(0.35, random(id + 13.0));
		color = mix(color, color * 1.5 + 0.03, amount * there * (1.0 - smoothstep(0.24, 0.34, d)));
		color = mix(color, second, amount * there * (1.0 - smoothstep(0.13, 0.19, d)));
	} else if (kind == 61) {
		float spots = texture(noise_tex, rest_pos.xz * 21.0 + rest_pos.y * 12.0).r;
		float fine = texture(noise_tex, UV * 60.0).r;
		color = mix(base, second, amount * smoothstep(soft_skin ? 0.42 : 0.50, 0.60, spots));
		color *= 0.82 + 0.36 * fine;
		slope = vec2(fine - 0.5) * 0.35 * relief * (soft_skin ? 0.3 : 1.0);
	} else {
		color = mix(base, second, amount * texture(noise_tex, UV * 40.0).r);
	}

	// Sheen that turns with the light: neck of a pigeon, head of a drake.
	if (size_gloss_sheen.z > 0.01) {
		float turn = clamp(dot(NORMAL, normalize(VIEW + VIEW_MATRIX[1].xyz * 0.6)), 0.0, 1.0);
		vec3 play = mix(sheen_b, sheen_a, smoothstep(0.45, 0.85, turn));
		color = mix(color, play, size_gloss_sheen.z * (0.45 + 0.55 * smoothstep(0.35, 0.95, turn)));
	}

	if (slope != vec2(0.0)) {
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float det = ux.x * uy.y - ux.y * uy.x;
		if (abs(det) > 1e-14) {
			vec3 tu = normalize((px * uy.y - py * ux.y) / det);
			vec3 tv = normalize((py * ux.x - px * uy.x) / det);
			NORMAL = normalize(NORMAL - tu * -slope.x - tv * -slope.y);
		}
	}
	// Little light from below reaches the belly.
	float open_sky = dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.5 + 0.5;
	AO = mix(0.62, 1.0, open_sky);
	AO_LIGHT_AFFECT = 0.3;
	// What hangs in the water takes on its colour, with a fine bright rim where
	// the surface touches the body.
	if (waterline > -999.0) {
		float above = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y - waterline + (texture(noise_tex, rest_pos.xz * 3.0 + TIME * 0.05).r - 0.5) * 0.012;
		float deep = 1.0 - smoothstep(-0.045, 0.004, above);
		float under = 1.0 - smoothstep(-0.004, 0.004, above);
		color = mix(color, color * 0.45, (1.0 - smoothstep(0.0, 0.022, above)) * 0.6);
		color = mix(color, water_tint * (0.45 + 0.5 * dot(color, vec3(0.33))), under * mix(0.78, 0.96, deep));
		color += vec3(0.16, 0.20, 0.21) * (1.0 - smoothstep(0.0, 0.005, abs(above - 0.001))) * 0.8;
	}
	// Warm coats would glow orange in the colours of the game.
	ALBEDO = mix(vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), color, coat_color);
	BACKLIGHT = ALBEDO * mix(0.16, 0.65, thin);
	ROUGHNESS = mix(0.95, 0.22, gloss);
	SPECULAR = 0.06 + gloss * 0.45;
}
