shader_type spatial;
// Paint on old lime plaster, simple shapes only. what 0 = night sky with sun, mountains, firs and a
// road, over an altar; 1 = a painted cloth that hangs along the foot of the walls. UV in metres.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform int what = 0;
uniform vec2 size = vec2(4.5, 3.2);
uniform float luck = 0.0;

const vec3 LIME = vec3(0.70, 0.645, 0.535);
const vec3 GOLD = vec3(0.72, 0.44, 0.09);
const vec3 RED = vec3(0.38, 0.085, 0.045);
const vec3 BLUE = vec3(0.045, 0.10, 0.27);

float soft(vec2 p) {
	return texture(noise_tex, p + luck).r - 0.5;
}

float inside(float away, float edge) {
	return smoothstep(edge, -edge, away);
}

float peak(vec2 p, vec2 top, float steep) {
	return p.y - (top.y - abs(p.x - top.x) * steep);
}

vec3 sky_picture(vec2 p) {
	vec2 q = p + vec2(soft(p * 0.23), soft(p.yx * 0.23 + 0.4)) * 0.05;   // an unsteady hand
	float share = q.y / size.y;
	vec3 color = mix(vec3(0.62, 0.33, 0.12), vec3(0.17, 0.24, 0.36), smoothstep(0.18, 0.42, share));
	color = mix(color, BLUE, smoothstep(0.36, 0.68, share));
	// Gold stars with eight points.
	vec2 cell = q / 0.34;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 star = fract(cell) - 0.5;
	float angle = atan(star.y, star.x);
	float ray = 0.10 + 0.11 * pow(abs(cos(angle * 4.0)), 5.0);
	color = mix(color, GOLD, inside(length(star) - ray, 0.02) * smoothstep(0.52, 0.60, share));
	// The sun with waving rays.
	vec2 sun = q - vec2(0.0, size.y * 0.64);
	float round_by = atan(sun.y, sun.x);
	float away = length(sun);
	float rays = 0.40 + 0.20 * pow(0.5 + 0.5 * cos(round_by * 16.0 + sin(away * 20.0) * 0.8), 1.4);
	color = mix(color, vec3(0.70, 0.24, 0.05), inside(away - rays, 0.015));
	color = mix(color, GOLD * 1.15, inside(away - 0.33, 0.012));
	color = mix(color, RED, inside(abs(away - 0.27) - 0.012, 0.008) * 0.8);
	// Mountains, the far ones blue, snow on their heads.
	float far = min(peak(q, vec2(-1.45, 1.42), 0.95), min(peak(q, vec2(0.10, 1.10), 0.70), peak(q, vec2(1.35, 1.55), 1.10)));
	color = mix(color, vec3(0.17, 0.26, 0.36), inside(far, 0.01));
	float snow = min(peak(q, vec2(-1.45, 1.42), 0.95) + 0.30, peak(q, vec2(1.35, 1.55), 1.10) + 0.34) + 0.07 * sin(q.x * 26.0);
	color = mix(color, vec3(0.72, 0.70, 0.64), inside(far, 0.01) * step(0.0, snow));
	float hill = q.y - (0.50 + 0.16 * sin(q.x * 1.7 + 0.6));
	color = mix(color, vec3(0.13, 0.20, 0.065), inside(hill, 0.01));
	float road = abs(q.x - 0.25 * sin(q.y * 9.0) * (0.8 - q.y)) - mix(0.17, 0.015, clamp(q.y / 0.62, 0.0, 1.0));
	color = mix(color, vec3(0.56, 0.42, 0.21), inside(max(road, hill), 0.01));
	// Firs in a row, each a pointed leaf.
	float place = q.x / 0.36;
	float own = floor(place);
	float tall = 0.34 + 0.12 * sin(own * 2.4);
	float foot = 0.40 + 0.16 * sin((own + 0.5) * 0.36 * 1.7 + 0.6);
	float up = (q.y - foot + 0.10) / tall;
	float fir = abs(fract(place) - 0.5) * 0.36 - 0.11 * (1.0 - up) * (0.75 + 0.25 * fract(up * 3.0));
	color = mix(color, vec3(0.045, 0.10, 0.04), inside(fir, 0.008) * step(0.0, up) * step(up, 1.0) * step(0.42, abs(q.x)));
	// A border below.
	float low = q.y;
	color = mix(color, LIME * 0.9, step(low, 0.22));
	color = mix(color, RED, step(low, 0.18) * step(0.04, low));
	vec2 lozenge = vec2(abs(fract(q.x / 0.24) - 0.5) * 0.24, abs(low - 0.11));
	color = mix(color, GOLD, inside(lozenge.x + lozenge.y - 0.055, 0.005));
	return color;
}

vec3 cloth_picture(vec2 p) {
	float along = p.x / 0.62;
	float swing = 0.075 * pow(abs(fract(along) - 0.5) * 2.0, 2.0);       // hangs between nails
	float top = size.y - 0.20;
	float hang = p.y - (top - 0.075 + swing);
	vec3 linen = mix(vec3(0.60, 0.50, 0.33), vec3(0.42, 0.19, 0.09), 0.5 + 0.5 * sin(floor(along) * 3.1416));
	float folds = sin(fract(along) * 25.0 + soft(p * 0.4) * 5.0);
	linen *= 0.80 + 0.22 * folds * smoothstep(0.0, 0.6, top - p.y);
	vec3 color = mix(LIME, linen, inside(hang, 0.006));
	color = mix(color, RED, inside(abs(hang + 0.045) - 0.014, 0.004));
	color = mix(color, RED, inside(abs(p.y - (size.y - 0.05)) - 0.03, 0.004));
	color = mix(color, GOLD, inside(abs(p.y - (size.y - 0.115)) - 0.010, 0.004));
	color = mix(color, BLUE, inside(length(vec2((fract(along) - 0.5) * 0.62, p.y - top * 0.55)) - 0.055, 0.006) * 0.8);
	return color;
}

void fragment() {
	vec3 color = what == 0 ? sky_picture(UV) : cloth_picture(UV);
	// Age: washed out in clouds, flaked down to the lime, smoke.
	float cloud = soft(UV * 0.11 + 0.2);
	color = mix(color, LIME * 0.85, clamp(0.10 + cloud * 0.35, 0.0, 0.4));
	float flaked = soft(UV * 0.29) + 0.55 * soft(UV * 1.3 + 0.7);
	color = mix(color, LIME, smoothstep(0.36, 0.39, flaked));
	color *= 0.90 + 0.40 * soft(UV * vec2(0.7, 2.1));
	ALBEDO = max(color, vec3(0.0));
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
