// Cracks and veins of quartz with depth, for boulder.gdshaderinc. A picture
// around the rock (octahedral, by the direction from its middle) says how far
// the next one is; rock_marks.gd paints it.
uniform sampler2D marks_tex : repeat_disable, filter_linear;  // r = crack through, g = quartz, b = crack in the skin
uniform float marks_reach = 0.08;     // metres that are 1 in the picture
uniform float through_width = 0.013;  // half width of the crack that goes through, 0 = none
uniform float skin_width = 0.011;
uniform float vein_width = 0.026;
uniform vec4 holes[3];                // in the space of the rock, w = radius
uniform vec4 broken = vec4(0.0);      // middle and radius of fresh stone around an opening

varying vec3 rock_pos;

struct RockMarks {
	float height;  // metres over the skin
	float dark;
	float stain;
	float quartz;
	float fresh;
	float grain;
	float fine;
};

// The middle of the picture lies half way between front and top.
vec2 around_rock(vec3 p) {
	p = vec3(p.x, (p.y - p.z) * 0.70711, (p.y + p.z) * 0.70711);
	p /= abs(p.x) + abs(p.y) + abs(p.z);
	vec2 at = p.z >= 0.0 ? p.xy : (1.0 - abs(p.yx)) * vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
	return at * 0.5 + 0.5;
}

// A groove whose width wanders; its edges have crumbled.
void open_crack(inout RockMarks m, float off, float width, float broad, float fine) {
	float w = width * (0.62 + 1.1 * smoothstep(0.25, 0.80, broad));
	m.dark = max(m.dark, smoothstep(w, w * 0.35, off));
	m.stain = max(m.stain, smoothstep(w * 2.0 + 0.030, w * 0.5, off) * (0.35 + 0.5 * fine));
	m.height = min(m.height, -0.030 * smoothstep(w * 1.9 + 0.004, w * 0.2, off));
}

RockMarks rock_marks(sampler2D noise) {
	// Painted from the front, where one works; top and sides are a little stretched.
	vec2 flat_at = rock_pos.xy + rock_pos.z * vec2(0.55, 0.60);
	float broad = clamp((texture(noise, flat_at * 0.62).r - 0.5) * 1.5 + 0.5, 0.0, 1.0);
	float fine = clamp((texture(noise, flat_at.yx * 2.3 + 0.37).r - 0.5) * 1.6 + 0.5, 0.0, 1.0);
	float grain = texture(noise, flat_at * 7.9).r;
	RockMarks m = RockMarks(0.0, 0.0, 0.0, 0.0, 0.0, grain, fine);
	vec3 far = texture(marks_tex, around_rock(rock_pos)).rgb * marks_reach;
	// Nothing in stone is a drawn line.
	float shake = (fine - 0.5) * 0.030 + (grain - 0.5) * 0.010;
	if (through_width > 0.0) {
		open_crack(m, max(far.r + shake * 0.45, 0.0), through_width, broad, fine);
	}
	open_crack(m, far.b + abs(shake) * 0.8, skin_width, fine * 0.7 + broad * 0.3, fine);
	// Quartz: a swelling band that feathers out into the rock.
	float width = vein_width * (0.35 + 1.9 * smoothstep(0.28, 0.75, broad * 0.6 + fine * 0.4));
	float off = far.g + shake * 1.5;
	m.quartz = smoothstep(width + 0.010, width - 0.012, off);
	float threads = smoothstep(0.60, 0.72, fine) * smoothstep(0.085, 0.030, far.g);
	m.quartz = max(m.quartz, threads * 0.55);
	m.stain = max(m.stain, smoothstep(width + 0.055, width, off) * 0.55);
	m.height += m.quartz * (0.003 + 0.007 * fine + 0.010 * grain);
	for (int i = 0; i < 3; i++) {
		if (holes[i].w > 0.0) {
			float d = distance(rock_pos, holes[i].xyz) / holes[i].w + (grain - 0.5) * 0.35;
			m.dark = max(m.dark, smoothstep(0.85, 0.30, d));
			m.fresh = max(m.fresh, smoothstep(1.9, 1.1, d + (fine - 0.5)));
			m.height = min(m.height, -holes[i].w * 0.9 * smoothstep(1.1, 0.2, d));
		}
	}
	if (broken.w > 0.0) {
		m.fresh = max(m.fresh, smoothstep(1.12, 0.94, distance(rock_pos, broken.xyz) / broken.w + (fine - 0.5) * 0.7));
	}
	return m;
}

vec3 marks_color(vec3 color, RockMarks m) {
	float grain = m.grain;
	float fine = m.fine;
	color = mix(color, vec3(0.42, 0.385, 0.325) * (0.65 + 0.7 * grain), m.fresh * 0.85);
	color = mix(color, color * vec3(0.62, 0.49, 0.37), m.stain);
	vec3 quartz = mix(vec3(0.40, 0.385, 0.36), vec3(0.84, 0.84, 0.82), smoothstep(0.2, 0.75, grain * 0.6 + fine * 0.4));
	color = mix(color, quartz, m.quartz);
	return mix(color, vec3(0.012, 0.010, 0.009), m.dark * 0.94);
}

// Tilts the normal by the slope of a height, whatever the mesh is.
vec3 marks_normal(vec3 n, float height) {
	vec3 dx = dFdx(lit_pos);
	vec3 dy = dFdy(lit_pos);
	vec3 a = cross(dy, n);
	vec3 b = cross(n, dx);
	float det = dot(dx, a);
	if (abs(det) < 1e-9) {
		return n;
	}
	vec3 slope = (dFdx(height) * a + dFdy(height) * b) / det;
	return normalize(n - slope * min(1.0, 2.2 / max(length(slope), 0.001)));
}
