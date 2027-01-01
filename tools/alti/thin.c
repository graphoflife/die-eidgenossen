/* Thins the measured heights (swissALTI3D, 2 m) of one block of 8 x 8 km. Called by thin_blocks.py.
   One line on stdin per block:  <km east> <km north of the south-west corner> <tolerance> <step> <steepest> <method> <out>
   method 0 = pyramid: every point of the 2 m net that the rounded surface through the coarser points
              meets within the tolerance is left out. What the game reads.
   method 1 = right-angled triangles (RTIN), only to compare numbers.
   method 2 = one tile of 512 x 512 points every 32 m (steepest = 4) or 64 m (5) for far away, out of
              the points every 16 m that method 0 left in .godot/geo/l3/, and abroad out of ALPS.
              Answers -1 where part of it is not known.
   The out file is a row of records: int32 level, column, row, kept, bytes; float worst, mean; then the bytes.
   Build: gcc -O2 -Wall -o .godot/geo/thin tools/alti/thin.c -lm
   The files read are downloads: every length and offset is checked before use. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>

/* Below the home folder. */
static const char *TILES = "/Documents/CodingProjects/swisstopo_data/swissalti3d_2m/tiles";
/* The land around the country every 32 m, 16 bits of 0.25 m, 0 = unknown: tools/cover/alps_heights.c. */
static const char *ALPS = "/Documents/CodingProjects/copernicus_data/alps32.raw";
static const double ALPS_EAST = 2330016, ALPS_NORTH = 1433984, ALPS_STEP = 32;   /* the first value */
enum { ALPS_W = 31500, ALPS_H = 21000 };

enum { KM = 500, BLOCK_KM = 8, RIM = 48, SIDE = KM * BLOCK_KM + 2 * RIM, TILE = 512, BORDER = 6, ROOT = 3 };
enum { MOST_FILE = 6000000 };

static float *land, *slope;      /* SIDE x SIDE, north-west first */
static uint8_t *known;
static const uint16_t *alps;

/* ---- GeoTIFF: 500 x 500 float32, tiles of 128, LZW or plain, little endian ---- */
static uint32_t u32(const uint8_t *p) { return p[0] | p[1] << 8 | p[2] << 16 | (uint32_t)p[3] << 24; }
static uint32_t u16(const uint8_t *p) { return p[0] | p[1] << 8; }

static int unlzw(const uint8_t *in, size_t n, uint8_t *out, size_t want) {
	static uint16_t before[4097]; static uint8_t last[4097]; static uint16_t length[4097];
	size_t bit = 0, done = 0; int width = 9, next = 258, old = -1;
	for (int i = 0; i < 256; i++) { last[i] = i; length[i] = 1; before[i] = 0; }
	while (bit + width <= n * 8 && done < want) {
		uint32_t v = 0;
		for (int i = 0; i < 4; i++) v = v << 8 | (bit / 8 + i < n ? in[bit / 8 + i] : 0);
		int code = v << (bit % 8) >> (32 - width);
		bit += width;
		if (code == 257) break;
		if (code == 256) { width = 9; next = 258; old = -1; continue; }
		if (old < 0) { if (code > 255) return 0; out[done++] = code; old = code; continue; }
		if (code > next || (code > 255 && code < 258) || next > 4096) return 0;
		int from = code < next ? code : old;
		int len = length[from], c = from;
		size_t total = len + (code < next ? 0 : 1);
		uint8_t first = 0;
		for (int k = len - 1; k >= 0; k--) { if (done + k < want) out[done + k] = last[c]; first = last[c]; c = before[c]; }
		if (code == next && done + len < want) out[done + len] = first;
		done += total;
		if (next < 4096) { before[next] = old; last[next] = first; length[next] = length[old] + 1; next++; }
		if (next == 511) width = 10; else if (next == 1023) width = 11; else if (next == 2047) width = 12;
		old = code;
	}
	return done >= want;
}

static int read_tile(int e, int n, float *out) {
	char path[512]; static uint8_t *d; static uint8_t *piece;
	if (!d) { d = malloc(MOST_FILE + 8); piece = malloc(128 * 128 * 4); }
	snprintf(path, sizeof path, "%s%s/%d/%d_%d.tif", getenv("HOME"), TILES, e, e, n);
	FILE *f = fopen(path, "rb");
	if (!f) return 0;
	size_t size = fread(d, 1, MOST_FILE, f); fclose(f);
	if (size < 1000 || memcmp(d, "II*\0", 4)) goto bad;
	uint32_t at = u32(d + 4);
	if (at > size - 2 || at + 2 + u16(d + at) * 12 > size) goto bad;
	uint32_t w = 0, h = 0, bits = 0, packed = 1, guess = 1, tw = 0, th = 0, form = 0, offs = 0, lens = 0, count = 0;
	for (uint32_t i = 0; i < u16(d + at); i++) {
		const uint8_t *t = d + at + 2 + i * 12; uint32_t v = u16(t + 2) == 3 ? u16(t + 8) : u32(t + 8);
		switch (u16(t)) {
			case 256: w = v; break; case 257: h = v; break; case 258: bits = v; break; case 259: packed = v; break;
			case 317: guess = v; break; case 322: tw = v; break; case 323: th = v; break; case 339: form = v; break;
			case 324: offs = v; count = u32(t + 4); break; case 325: lens = v; if (u32(t + 4) != count || u16(t + 2) != 4) goto bad; break;
		}
	}
	if (w != KM || h != KM || bits != 32 || form != 3 || tw != 128 || th != 128 || guess != 1 || count != 16) goto bad;
	if (offs > size - 64 || lens > size - 64) goto bad;
	for (int k = 0; k < 16; k++) {
		uint32_t from = u32(d + offs + k * 4), len = u32(d + lens + k * 4);
		if (from > size || len > size - from) goto bad;
		if (packed == 5) { if (!unlzw(d + from, len, piece, 128 * 128 * 4)) goto bad; }
		else if (packed == 1 && len == 128 * 128 * 4) memcpy(piece, d + from, len);
		else goto bad;
		for (int y = 0; y < 128; y++) for (int x = 0; x < 128; x++) {
			int X = k % 4 * 128 + x, Y = k / 4 * 128 + y;
			if (X < KM && Y < KM) memcpy(out + Y * KM + X, piece + (y * 128 + x) * 4, 4);
		}
	}
	return 1;
bad:
	fprintf(stderr, "BAD FILE %s\n", path);
	return 0;
}

/* ---- the block with its rim, and what lies beyond the border of the country ---- */
static double abroad_at(double east, double north) {   /* NAN = nobody knows */
	double x = (east - ALPS_EAST) / ALPS_STEP, y = (ALPS_NORTH - north) / ALPS_STEP;
	if (x < 0 || y < 0 || x >= ALPS_W - 1 || y >= ALPS_H - 1) return NAN;
	const uint16_t *p = alps + (long)y * ALPS_W + (long)x; double a = x - (long)x, b = y - (long)y;
	if (!p[0] || !p[1] || !p[ALPS_W] || !p[ALPS_W + 1]) return NAN;
	return ((p[0] * (1 - a) + p[1] * a) * (1 - b) + (p[ALPS_W] * (1 - a) + p[ALPS_W + 1] * a) * b) * 0.25;
}

/* Where swisstopo has nothing: the heights abroad, lifted so that they meet the fine ones softly. */
static void fill_gaps(int E, int N) {
	static float *off[14], *sure[14]; int side[14], top = 0;
	side[0] = SIDE;
	while (side[top] > 2) { side[top + 1] = (side[top] + 1) / 2; top++; }
	for (int l = 0; l <= top; l++) if (!off[l]) { off[l] = malloc(4L * side[l] * side[l]); sure[l] = malloc(4L * side[l] * side[l]); }
	for (int y = 0; y < SIDE; y++) for (int x = 0; x < SIDE; x++) {
		int i = y * SIDE + x; double w = abroad_at(E * 1000 + 1 + (x - RIM) * 2, (N + BLOCK_KM) * 1000 - 1 - (y - RIM) * 2);
		sure[0][i] = known[i]; off[0][i] = known[i] ? land[i] - w : 0; if (!known[i]) land[i] = w;
	}
	for (int l = 1; l <= top; l++) for (int y = 0; y < side[l]; y++) for (int x = 0; x < side[l]; x++) {
		float s = 0, o = 0; int p = side[l - 1];
		for (int k = 0; k < 4; k++) { int X = 2 * x + (k & 1), Y = 2 * y + (k >> 1); if (X < p && Y < p) { s += sure[l - 1][Y * p + X]; o += off[l - 1][Y * p + X] * sure[l - 1][Y * p + X]; } }
		off[l][y * side[l] + x] = s > 0 ? o / s : 0; sure[l][y * side[l] + x] = fminf(1, s);
	}
	for (int l = top - 1; l >= 0; l--) for (int y = 0; y < side[l]; y++) for (int x = 0; x < side[l]; x++) {
		int p = side[l + 1], i = y * side[l] + x; float u = fmaxf(0, x * 0.5f - 0.25f), v = fmaxf(0, y * 0.5f - 0.25f);
		int X = u, Y = v, X1 = X + 1 < p ? X + 1 : X, Y1 = Y + 1 < p ? Y + 1 : Y; u -= X; v -= Y;
		float up = (off[l + 1][Y * p + X] * (1 - u) + off[l + 1][Y * p + X1] * u) * (1 - v) + (off[l + 1][Y1 * p + X] * (1 - u) + off[l + 1][Y1 * p + X1] * u) * v;
		off[l][i] = off[l][i] * sure[l][i] + up * 0.9f * (1 - sure[l][i]);
	}
	for (long i = 0; i < (long)SIDE * SIDE; i++) if (!known[i]) land[i] += off[0][i];
}

static int load_block(int E, int N) {
	static float tile[KM * KM]; int found = 0, gaps = 0;
	memset(known, 0, (long)SIDE * SIDE);
	for (int n = N - 1; n <= N + BLOCK_KM; n++) for (int e = E - 1; e <= E + BLOCK_KM; e++) {
		if (!read_tile(e, n, tile)) { gaps++; continue; }
		if (e >= E && n >= N && e < E + BLOCK_KM && n < N + BLOCK_KM) found++;
		int X = RIM + (e - E) * KM, Y = RIM + (N + BLOCK_KM - 1 - n) * KM;
		for (int y = 0; y < KM; y++) for (int x = 0; x < KM; x++) {
			int a = X + x, b = Y + y; float v = tile[y * KM + x];
			if (a < 0 || b < 0 || a >= SIDE || b >= SIDE || !(v > 100 && v < 4900)) continue;
			land[b * SIDE + a] = v; known[b * SIDE + a] = 1;
		}
	}
	long open = 0; for (long i = 0; i < (long)SIDE * SIDE; i++) open += !known[i];
	if (open) fill_gaps(E, N);
	for (int y = 0; y < SIDE; y++) for (int x = 0; x < SIDE; x++) {
		int l = x > 0 ? x - 1 : x, r = x < SIDE - 1 ? x + 1 : x, o = y > 0 ? y - 1 : y, u = y < SIDE - 1 ? y + 1 : y;
		float a = (land[y * SIDE + r] - land[y * SIDE + l]) / 4, b = (land[u * SIDE + x] - land[o * SIDE + x]) / 4;
		slope[y * SIDE + x] = 1 + a * a + b * b;   /* 1 on the flat, 2 at 45 degrees, 4 at 60 */
	}
	return found;
}

/* ---- method 0, the pyramid ---- */
static uint8_t *gaps_out, *values_out, *wide_out; static size_t ng, nv, nw;
static double T, Q, STEEPEST; static FILE *out;

static void record(int level, int c, int r, int kept, double worst, double mean, const float *base) {
	int32_t head[5] = { level, c, r, kept, 0 }; float err[2] = { worst, mean }; uint32_t len[3] = { ng, nv, nw };
	head[4] = 12 + ng + nv + nw + (base ? 32 * 32 * 2 : 0);
	fwrite(head, 4, 5, out); fwrite(err, 4, 2, out); fwrite(len, 4, 3, out);
	if (base) for (int i = 0; i < 32 * 32; i++) { int16_t v = lrint(base[i]); fwrite(&v, 2, 1, out); }
	fwrite(gaps_out, 1, ng, out); fwrite(values_out, 1, nv, out); fwrite(wide_out, 1, nw, out);
}

/* Means over 2 x 2 cells, again and again: heights and slopes of every level, SIDE >> level wide. */
static float *high[9], *tilt[9];
static void make_levels(int side, int levels) {
	high[0] = land; tilt[0] = slope;
	for (int l = 1; l < levels; l++) {
		int n = side >> l, p = side >> (l - 1);
		if (!high[l]) { high[l] = malloc(4L * (SIDE >> l) * (SIDE >> l)); tilt[l] = malloc(4L * (SIDE >> l) * (SIDE >> l)); }
		for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
			long i = (long)2 * y * p + 2 * x;
			high[l][y * n + x] = (high[l - 1][i] + high[l - 1][i + 1] + high[l - 1][i + p] + high[l - 1][i + p + 1]) / 4;
			tilt[l][y * n + x] = (tilt[l - 1][i] + tilt[l - 1][i + 1] + tilt[l - 1][i + p] + tilt[l - 1][i + p + 1]) / 4;
		}
	}
}

/* Image.resize() of Godot 4.7 with INTERPOLATE_CUBIC, twice the size: the new points lie a quarter
   of a step beside the old ones. Checked by tools/true_heights_test. */
static void twice(const float *in, int n, float *res) {
	static float *mid; if (!mid) mid = malloc(4L * 1200 * 1200);
	static const float W[4] = { -0.0703125f, 0.8671875f, 0.2265625f, -0.0234375f };
	#define CLAMP(i) ((i) < 0 ? 0 : (i) >= n ? n - 1 : (i))
	for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		const float *q = in + y * n; float a = 0, b = 0;
		for (int k = 0; k < 4; k++) { a += W[k] * q[CLAMP(x + 1 - k)]; b += W[k] * q[CLAMP(x - 1 + k)]; }
		mid[y * 2 * n + 2 * x] = a; mid[y * 2 * n + 2 * x + 1] = b;
	}
	for (int y = 0; y < n; y++) for (int x = 0; x < 2 * n; x++) {
		float a = 0, b = 0;
		for (int k = 0; k < 4; k++) { a += W[k] * mid[CLAMP(y + 1 - k) * 2 * n + x]; b += W[k] * mid[CLAMP(y - 1 + k) * 2 * n + x]; }
		res[2 * y * 2 * n + x] = a; res[(2 * y + 1) * 2 * n + x] = b;
	}
}

/* res: what is expected; becomes what the game will have. The wanted heights: want, `wide` cells across, from X, Y on. */
static int mend(float *res, int n, const float *want, const float *steep, int across, int X, int Y, double *worst, double *mean) {
	int kept = 0, gap = 0, counted = 0; ng = nv = nw = 0; *worst = *mean = 0;
	for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		long i = (long)(Y + y) * across + X + x; float *have = res + y * n + x; double off = want[i] - *have;
		double limit = T * fmin(steep[i], STEEPEST);
		if (fabs(off) > limit) {
			/* Only so far that it is within the limit again. Set right wholly, it would stand out of its
			   neighbours, which are just within and stay as they are: a pimple on every meadow. The coarser
			   levels are set right wholly: what is left there the finer ones would have to mend. */
			int v = across == SIDE ? lrint((fabs(off) - limit + Q / 2) / Q) : lrint(fabs(off) / Q); if (v < 1) v = 1;
			if (off < 0) v = -v;
			v = v > 32767 ? 32767 : v < -32768 ? -32768 : v;
			*have += v * Q; kept++;
			while (gap >= 255) { gaps_out[ng++] = 255; gap -= 255; }
			gaps_out[ng++] = gap; gap = 0;
			if (v >= -127 && v <= 127) values_out[nv++] = v + 128;
			else { values_out[nv++] = 0; int16_t s = v; memcpy(wide_out + nw, &s, 2); nw += 2; }
		} else gap++;
		if (n != TILE || (x >= BORDER && y >= BORDER && x < BORDER + KM && y < BORDER + KM)) { double e = fabs(want[i] - *have); if (e > *worst) *worst = e; *mean += e; counted++; }
	}
	*mean /= counted; return kept;
}

/* The four finer tiles of a tile. c, r: its place among those of its level in this block. */
static void down(const float *parent, int level, int c, int r) {
	if (level < 0) return;
	float *part = malloc(4 * 260 * 260), *big = malloc(4 * 520 * 520), *res = malloc(4 * TILE * TILE);
	for (int q = 0; q < 4; q++) {
		int ox = (q & 1) * 250, oy = (q >> 1) * 250, C = 2 * c + (q & 1), R = 2 * r + (q >> 1); double worst, mean;
		for (int y = 0; y < 260; y++) memcpy(part + y * 260, parent + (oy + 1 + y) * TILE + ox + 1, 4 * 260);
		twice(part, 260, big);
		for (int y = 0; y < TILE; y++) memcpy(res + y * TILE, big + (y + 4) * 520 + 4, 4 * TILE);
		int rim = (RIM >> level) - BORDER;
		int kept = mend(res, TILE, high[level], tilt[level], SIDE >> level, rim + C * KM, rim + R * KM, &worst, &mean);
		record(level, C, R, kept, worst, mean, NULL);
		down(res, level - 1, C, R);
	}
	free(part); free(big); free(res);
}

/* A tile that stands alone: first 32 x 32 points, then twice as many again and again. first: its level in high[]. */
static void pyramid(int first, int root) {
	static float now[TILE * TILE], next[TILE * TILE]; double worst, mean;
	for (int i = 0; i < 32 * 32; i++) now[i] = lrint(high[first + 4][i]);
	ng = nv = nw = 0; record(root + 4, 0, 0, 1024, 0.5, 0.25, now);
	for (int n = 64, k = 3; n <= TILE; n *= 2, k--) {
		twice(now, n / 2, next);
		int kept = mend(next, n, high[first + k], tilt[first + k], n, 0, 0, &worst, &mean);
		record(root + k, 0, 0, kept, worst, mean, NULL);
		memcpy(now, next, 4L * n * n);
	}
	if (root == ROOT) down(now, ROOT - 1, 0, 0);
}

/* ---- method 2, far away ---- */
static void keep_coarse(int E, int N) {
	char path[300]; static float part[KM * KM];
	for (int y = 0; y < KM; y++) for (int x = 0; x < KM; x++) part[y * KM + x] = high[ROOT][(BORDER + y) * TILE + BORDER + x];
	snprintf(path, sizeof path, ".godot/geo/l3/%d_%d.raw", E, N);
	FILE *f = fopen(path, "wb"); if (f) { fwrite(part, 4, KM * KM, f); fclose(f); }
}

static int far_tile(int E, int N, int level) {
	enum { MOST = 6 }; int whole = 1; static float *raw[MOST * MOST]; char path[300];
	int blocks = 1 << (level - ROOT), apart = 1 << (level - ROOT), top = N + 8 * blocks;
	for (int r = -1; r <= blocks; r++) for (int c = -1; c <= blocks; c++) {
		int i = (r + 1) * MOST + c + 1; if (!raw[i]) raw[i] = malloc(4 * KM * KM);
		snprintf(path, sizeof path, ".godot/geo/l3/%d_%d.raw", E + c * 8, top - 8 * (r + 1));
		FILE *f = fopen(path, "rb"); raw[i][0] = 0;
		if (f) { if (fread(raw[i], 4, KM * KM, f) != KM * KM) raw[i][0] = 0; fclose(f); }
	}
	for (int y = 0; y < TILE; y++) for (int x = 0; x < TILE; x++) {
		int X = (x - BORDER) * apart + KM, Y = (y - BORDER) * apart + KM; const float *b = raw[Y / KM * MOST + X / KM];
		double sum = 0, half = 8. * apart;
		for (int k = 0; k < apart * apart; k++) sum += b[0] > 0 ? b[(Y % KM + k / apart) * KM + X % KM + k % apart] : 0;
		land[y * TILE + x] = b[0] > 0 ? sum / (apart * apart) : abroad_at(E * 1000. + half + (x - BORDER) * 2 * half, top * 1000. - half - (y - BORDER) * 2 * half);
		slope[y * TILE + x] = 1;
		whole &= !isnan(land[y * TILE + x]);
	}
	make_levels(TILE, 5);
	return whole;
}

/* ---- method 1, right-angled triangles: 512 cells of 2 m, without the seams of neighbours ---- */
static float worst_below[513 * 513]; static uint8_t used[513 * 513]; static int TX, TY; static uint8_t *bits; static long nbits; static int shown;
static float at513(int x, int y) { return land[(TY + y) * SIDE + TX + x]; }
static double rtin_error(int ax, int ay, int bx, int by, int cx, int cy) {
	int mx = (ax + bx) / 2, my = (ay + by) / 2; if (abs(ax - cx) + abs(ay - cy) <= 1) return 0;
	double e = fabs((at513(ax, ay) + at513(bx, by)) / 2 - at513(mx, my)) / fmin(slope[(TY + my) * SIDE + TX + mx], STEEPEST);
	e = fmax(e, fmax(rtin_error(cx, cy, ax, ay, mx, my), rtin_error(bx, by, cx, cy, mx, my)));
	e = fmax(e, worst_below[my * 513 + mx]);
	worst_below[my * 513 + mx] = e;
	return e;
}
static void rtin_walk(int ax, int ay, int bx, int by, int cx, int cy) {
	int mx = (ax + bx) / 2, my = (ay + by) / 2; int split = abs(ax - cx) + abs(ay - cy) > 1 && worst_below[my * 513 + mx] > T;
	if (split) bits[nbits / 8] |= 1 << nbits % 8;
	nbits++;
	if (!split) { shown++; return; }
	if (!used[my * 513 + mx]) { used[my * 513 + mx] = 1; int v = lrint((at513(mx, my) - (at513(ax, ay) + at513(bx, by)) / 2) / Q);
		values_out[nv++] = v > 127 || v < -127 ? 0 : v + 128; if (v > 127 || v < -127) nv += 2; }
	rtin_walk(cx, cy, ax, ay, mx, my); rtin_walk(bx, by, cx, cy, mx, my);
}
static void rtin(void) {
	bits = gaps_out;
	for (int r = 0; r < 7; r++) for (int c = 0; c < 7; c++) {
		TX = RIM + c * 512; TY = RIM + r * 512; memset(worst_below, 0, sizeof worst_below); memset(used, 0, sizeof used); memset(bits, 0, 300000);
		nbits = 0; nv = 0; nw = 0; shown = 0;
		for (int k = 0; k < 4; k++) { rtin_error(0, 0, 512, 512, 512, 0); rtin_error(512, 512, 0, 0, 0, 512); }
		rtin_walk(0, 0, 512, 512, 512, 0); rtin_walk(512, 512, 0, 0, 0, 512);
		int kept = nv; ng = nbits / 8 + 1; record(0, c, r, kept, T, shown, NULL);
	}
}

int main(void) {
	land = malloc(4L * SIDE * SIDE); slope = malloc(4L * SIDE * SIDE); known = malloc((long)SIDE * SIDE);
	gaps_out = malloc(400000); values_out = malloc(1000000); wide_out = malloc(600000);
	char path[400]; struct stat about;
	snprintf(path, sizeof path, "%s%s", getenv("HOME"), ALPS);
	int file = open(path, O_RDONLY);
	if (file < 0 || fstat(file, &about) || about.st_size < 2L * ALPS_W * ALPS_H) { fprintf(stderr, "no %s\n", path); return 1; }
	alps = mmap(NULL, about.st_size, PROT_READ, MAP_PRIVATE, file, 0);
	if (alps == MAP_FAILED) return 1;
	int E, N, method, was_e = 0, was_n = 0, found = 0;
	while (scanf("%d %d %lf %lf %lf %d %399s", &E, &N, &T, &Q, &STEEPEST, &method, path) == 7) {
		if (method != 2 && (E != was_e || N != was_n)) { found = load_block(E, N); make_levels(SIDE, 8); was_e = E; was_n = N; if (method == 0) keep_coarse(E, N); }
		if (!(out = fopen(path, "wb"))) return 1;
		if (method == 0) pyramid(ROOT, ROOT);
		else if (method == 2) { int level = STEEPEST; STEEPEST = 1; was_e = 0; if (level != 4 && level != 5) return 1; found = far_tile(E, N, level) ? 0 : -1; if (!found) pyramid(0, level); }
		else rtin();
		if (fclose(out)) return 1;
		printf("%d %d %d\n", E, N, found); fflush(stdout);
	}
	return 0;
}
