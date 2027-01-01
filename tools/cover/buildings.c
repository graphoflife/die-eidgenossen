// The outlines of all buildings of swissTLM3D as rectangles for the game. Called by make_buildings.py:
//   buildings <out> <shp> <dbf> [<shp> <dbf> ...]
// A crooked outline becomes several rectangles. The heights are not in the data: they come from the kind, the size
// and how densely the ground around is built (a guess, see height_of). Out: for each tile its columns, see main().
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>

#define WEST 474000.0            // LV03, the corner of all maps of the game
#define TOP 306000.0
#define SMALLEST 14.0            // square metres: nothing smaller
#define FULL 0.80                // a rectangle that is built over so far is good enough
#define MOST_PARTS 7
#define DENSE 100                // metres of the squares in which the built share is counted
#define ACROSS 3840
#define DOWN 2560

// The same numbers in scripts/land/real_houses.gd.
enum { HOUSE, OPEN, CHURCH, CHAPEL, SPIRE, GLASS, TANK, TOWER, CHIMNEY, HIGH, KINDS, NONE = 255 };
static const struct { const char *name; int kind; } NAMES[] = {
	{"Gebaeude", HOUSE}, {"Offenes Gebaeude", OPEN}, {"Flugdach", OPEN}, {"Sakrales Gebaeude", CHURCH}, {"Kapelle", CHAPEL},
	{"Sakraler Turm", SPIRE}, {"Treibhaus", GLASS}, {"Lagertank", TANK}, {"Turm", TOWER}, {"Hochkamin", CHIMNEY}, {"Hochhaus", HIGH},
	{"Kuehlturm", TANK}, {"Verbindungsbruecke", NONE}, {"Unterirdisches Gebaeude", NONE}, {"Mauer gross", NONE}, {"Mauer gross gedeckt", NONE},
	{"Historische Baute", TOWER}, {"Im Bau", NONE}, {"Lueftungsschacht", TANK}};
static long unknown;

typedef struct { double x, y; } P;
typedef struct { double x, y, z, across, along, turn, area, height; int kind; } House;
static House *houses;
static long count, room;
static float *built;

static void *mapped(const char *path, size_t *size) {
	int f = open(path, O_RDONLY);
	struct stat s;
	if (f < 0 || fstat(f, &s)) { perror(path); exit(1); }
	*size = s.st_size;
	void *at = mmap(0, s.st_size, PROT_READ, MAP_PRIVATE, f, 0);
	if (at == MAP_FAILED) { perror(path); exit(1); }
	return at;
}

static double area_of(const P *p, int n) {
	double a = 0;
	for (int i = 0, j = n - 1; i < n; j = i++) a += p[j].x * p[i].y - p[i].x * p[j].y;
	return a * 0.5;
}

// What of the outline lies on one side of a line; axis 0 = x, 1 = y; side 1 = below.
static int cut(const P *p, int n, int axis, double at, int side, P *out) {
	int m = 0;
	for (int i = 0; i < n; i++) {
		P a = p[i], b = p[(i + 1) % n];
		double da = (axis ? a.y : a.x) - at, db = (axis ? b.y : b.x) - at;
		if (side) { da = -da; db = -db; }
		if (da >= 0) out[m++] = a;
		if ((da > 0 && db < 0) || (da < 0 && db > 0)) {
			double t = da / (da - db);
			out[m++] = (P){a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t};
		}
	}
	return m;
}

typedef struct { double x0, y0, x1, y1; } Box;
static Box box_of(const P *p, int n) {
	Box b = {1e18, 1e18, -1e18, -1e18};
	for (int i = 0; i < n; i++) {
		b.x0 = fmin(b.x0, p[i].x); b.x1 = fmax(b.x1, p[i].x);
		b.y0 = fmin(b.y0, p[i].y); b.y1 = fmax(b.y1, p[i].y);
	}
	return b;
}
static double space(Box b) { return b.x1 > b.x0 ? (b.x1 - b.x0) * (b.y1 - b.y0) : 0; }

// Rectangles for an outline in its own frame: divided where the two pieces fill theirs best.
static int divide(const P *p, int n, int left, Box *out) {
	Box all = box_of(p, n);
	double whole = space(all), a = fabs(area_of(p, n));
	if (n < 3 || whole <= 0 || a < 6.0) return 0;
	if (left <= 1 || a / whole >= FULL || a < 60.0) { out[0] = all; return 1; }
	double best = whole * 0.97, where = 0;
	int axis = -1;
	P *one = malloc(sizeof(P) * (2 * n + 4)), *two = malloc(sizeof(P) * (2 * n + 4));
	int every = n > 120 ? n / 60 : 1;
	for (int k = 0; k < 2; k++)
		for (int i = 0; i < n; i += every) {
			double at = k ? p[i].y : p[i].x;
			if (at < (k ? all.y0 : all.x0) + 2.0 || at > (k ? all.y1 : all.x1) - 2.0) continue;
			int m1 = cut(p, n, k, at, 0, one), m2 = cut(p, n, k, at, 1, two);
			double sum = space(box_of(one, m1)) + space(box_of(two, m2));
			if (sum < best) { best = sum; axis = k; where = at; }
		}
	int made = 0;
	if (axis < 0) { out[0] = all; made = 1; }
	else {
		int m1 = cut(p, n, axis, where, 0, one), m2 = cut(p, n, axis, where, 1, two);
		made = divide(one, m1, left - 1, out);
		if (made < left) made += divide(two, m2, left - made, out + made);
	}
	free(one); free(two);
	return made;
}

static void add(House h) {
	if (count == room) { room = room ? room * 2 : 1 << 20; houses = realloc(houses, room * sizeof(House)); if (!houses) exit(2); }
	houses[count++] = h;
}

static int by_x(const void *a, const void *b) {
	const P *p = a, *q = b;
	return p->x < q->x ? -1 : p->x > q->x ? 1 : p->y < q->y ? -1 : p->y > q->y;
}
static double turned(P o, P a, P b) { return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x); }

// The way in which the smallest rectangle around the outline lies.
static double best_turn(const P *p, int n) {
	P *s = malloc(sizeof(P) * n), *h = malloc(sizeof(P) * 2 * (n + 1));
	memcpy(s, p, sizeof(P) * n);
	qsort(s, n, sizeof(P), by_x);
	int m = 0;
	for (int i = 0; i < n; i++) { while (m > 1 && turned(h[m - 2], h[m - 1], s[i]) <= 0) m--; h[m++] = s[i]; }
	for (int i = n - 2, low = m + 1; i >= 0; i--) { while (m >= low && turned(h[m - 2], h[m - 1], s[i]) <= 0) m--; h[m++] = s[i]; }
	double least = 1e18, found = 0;
	for (int i = 0; i + 1 < m; i++) {
		double t = atan2(h[i + 1].y - h[i].y, h[i + 1].x - h[i].x), c = cos(t), d = sin(t);
		Box b = {1e18, 1e18, -1e18, -1e18};
		for (int k = 0; k < m; k++) {
			double x = h[k].x * c + h[k].y * d, y = -h[k].x * d + h[k].y * c;
			b.x0 = fmin(b.x0, x); b.x1 = fmax(b.x1, x); b.y0 = fmin(b.y0, y); b.y1 = fmax(b.y1, y);
		}
		if (space(b) < least) { least = space(b); found = t; }
	}
	free(s); free(h);
	return found;
}

static void outline(P *p, int n, double ground, int kind) {
	if (n > 1 && p[0].x == p[n - 1].x && p[0].y == p[n - 1].y) n--;
	if (n < 3) return;
	P first = p[0];
	for (int i = 0; i < n; i++) { p[i].x -= first.x; p[i].y -= first.y; }
	double a = fabs(area_of(p, n));
	if (a < (kind == SPIRE || kind == CHIMNEY || kind == TOWER ? 3.0 : SMALLEST)) return;
	double t = best_turn(p, n), c = cos(t), d = sin(t);
	for (int i = 0; i < n; i++) p[i] = (P){p[i].x * c + p[i].y * d, -p[i].x * d + p[i].y * c};
	Box parts[MOST_PARTS];
	int m = divide(p, n, kind == HOUSE || kind == OPEN || kind == CHURCH || kind == HIGH ? MOST_PARTS : 1, parts);
	for (int i = 0; i < m; i++) {
		double x = (parts[i].x0 + parts[i].x1) * 0.5, y = (parts[i].y0 + parts[i].y1) * 0.5;
		double w = parts[i].x1 - parts[i].x0, l = parts[i].y1 - parts[i].y0;
		if (w < 1.2 || l < 1.2) continue;
		House h = {first.x + x * c - y * d, first.y + x * d + y * c, ground, w, l, t + M_PI * 0.5, w * l, 0, kind};
		if (w > l) { h.across = l; h.along = w; h.turn = t; }     // the ridge runs along the longer side
		int col = (h.x - WEST) / DENSE, row = (TOP - h.y) / DENSE;
		if (col < 0 || row < 0 || col >= ACROSS || row >= DOWN) continue;
		built[row * ACROSS + col] += h.area;
		add(h);
	}
}

static int kind_of(const uint8_t *text, int size) {
	while (size && (text[size - 1] == ' ' || !text[size - 1])) size--;
	for (size_t i = 0; i < sizeof NAMES / sizeof *NAMES; i++)
		if ((int)strlen(NAMES[i].name) == size && !memcmp(NAMES[i].name, text, size)) return NAMES[i].kind;
	if (!unknown++) fprintf(stderr, "unknown kind %.*s\n", size, text);
	return HOUSE;
}

static int32_t big(const uint8_t *b) { return (int32_t)((uint32_t)b[0] << 24 | b[1] << 16 | b[2] << 8 | b[3]); }
static int32_t i32(const uint8_t *b) { int32_t v; memcpy(&v, b, 4); return v; }

static void file(const char *shp, const char *dbf) {
	size_t size, wide;
	const uint8_t *s = mapped(shp, &size), *d = mapped(dbf, &wide);
	int head = d[8] | d[9] << 8, line = d[10] | d[11] << 8, at = 1, kind_at = -1, kind_size = 0;
	long lines = (uint32_t)i32(d + 4);
	for (const uint8_t *f = d + 32; *f != 13; f += 32) {
		if (!strncmp((const char *)f, "OBJEKTART", 11)) { kind_at = at; kind_size = f[16]; }
		at += f[16];
	}
	if (kind_at < 0) { fprintf(stderr, "no OBJEKTART in %s\n", dbf); exit(1); }
	static P points[200000];
	long i = 0;
	for (size_t p = 100; p + 8 < size && i < lines; i++) {
		size_t length = (size_t)(uint32_t)big(s + p + 4) * 2;
		const uint8_t *r = s + p + 8;
		p += 8 + length;
		if (p > size) { fprintf(stderr, "%s ends early\n", shp); exit(1); }
		if (i32(r) != 15) continue;
		int kind = kind_of(d + head + (size_t)line * i + kind_at, kind_size);
		int rings = i32(r + 36), all = i32(r + 40);
		if (kind == NONE || rings < 1 || all < 4 || all >= 200000 || 44 + 4 * (size_t)rings + 24 * (size_t)all + 16 > length) continue;
		const uint8_t *xy = r + 44 + 4 * rings;
		const uint8_t *zs = xy + 16 * (size_t)all + 16;
		for (int k = 0; k < rings; k++) {
			int from = i32(r + 44 + 4 * k), to = k + 1 < rings ? i32(r + 48 + 4 * k) : all;
			if (from < 0 || to > all || to - from < 4) continue;
			memcpy(points, xy + 16 * (size_t)from, sizeof(P) * (to - from));
			if (area_of(points, to - from) > 0) continue;          // a hole: courtyards
			double low = 1e9, mean = 0;
			for (int j = from; j < to; j++) { double z; memcpy(&z, zs + 8 * (size_t)j, 8); low = fmin(low, z); mean += z / (to - from); }
			for (int j = 0; j < to - from; j++) { points[j].x -= 2000000.0; points[j].y -= 1000000.0; }
			outline(points, to - from, fmax(low, mean - 4.0), kind);
		}
	}
	fprintf(stderr, "%s: %ld of %ld buildings, %ld rectangles so far\n", shp, i, lines, count);
}

// The same for the same house: 0-1.
static double chance(const House *h) {
	uint32_t v = (uint32_t)(int)(h->x * 2) * 2654435761u ^ (uint32_t)(int)(h->y * 2) * 1597334677u;
	v ^= v >> 15; v *= 2246822519u; v ^= v >> 13;
	return (v % 4096) / 4095.0;
}

static double height_of(const House *h) {
	int col = (h->x - WEST) / DENSE, row = (TOP - h->y) / DENSE, n = 0;
	double share = 0, luck = chance(h);
	for (int r = row - 1; r <= row + 1; r++)
		for (int c = col - 1; c <= col + 1; c++)
			if (r >= 0 && c >= 0 && r < DOWN && c < ACROSS) { share += built[r * ACROSS + c]; n++; }
	share /= n * (double)DENSE * DENSE;
	switch (h->kind) {
	case OPEN: return 4.0 + luck * 1.5;
	case CHURCH: return fmin(9.0 + sqrt(h->area) * 0.42, 26.0);
	case CHAPEL: return 6.0 + sqrt(h->area) * 0.12;
	case SPIRE: return fmin(17.0 + h->across * 3.4, 72.0) * (0.92 + luck * 0.16);
	case GLASS: return 4.2;
	case TANK: return fmin(5.0 + h->across * 0.4, 18.0);
	case TOWER: return fmin(10.0 + h->across * 1.2, 28.0);
	case CHIMNEY: return 48.0;
	case HIGH: return 38.0 + luck * 20.0;
	}
	if (h->area < 45.0) return 2.9 + luck * 0.8;
	if (h->area < 80.0) return 5.4 + luck * 1.6;
	double floors = 2.0 + 9.5 * fmax(share - 0.13, 0.0) + (luck - 0.5) * 0.9;
	if (h->area > 1300.0 && share < 0.42) floors = fmin(floors, 3.0);
	return 2.9 * fmin(floors, 6.0) + (h->area > 500.0 ? 1.0 : 2.6);
}

static const double SIDE[] = {2000, 4000, 16000}, CELL[] = {0, 80, 200};      // metres; the same in real_houses.gd
static int deep;
static int tile_of(const House *h, int *c, int *r) { *c = (h->x - WEST) / SIDE[deep]; *r = (TOP - h->y) / SIDE[deep]; return 0; }
static int by_tile(const void *a, const void *b) {
	const House *p = a, *q = b;
	int c, r, c2, r2;
	tile_of(p, &c, &r); tile_of(q, &c2, &r2);
	if (r != r2) return r - r2;
	if (c != c2) return c - c2;
	return p->y > q->y ? -1 : p->y < q->y ? 1 : p->x < q->x ? -1 : p->x > q->x;
}

typedef struct { double x, y, z, area, volume, c, s; } Sum;

static House *merged(long *n) {
	double cell = CELL[deep];
	int across = 384000 / cell, down = 256000 / cell;
	Sum *sums = calloc((size_t)across * down, sizeof(Sum));
	for (long i = 0; i < count; i++) {
		House *h = houses + i;
		if (h->kind == OPEN || h->kind == GLASS) continue;
		Sum *s = sums + (size_t)(int)((TOP - h->y) / cell) * across + (int)((h->x - WEST) / cell);
		s->x += h->x * h->area; s->y += h->y * h->area; s->z += h->z * h->area; s->area += h->area; s->volume += h->area * h->height;
		s->c += cos(4 * h->turn) * h->area; s->s += sin(4 * h->turn) * h->area;
	}
	House *out = malloc(sizeof(House) * count);
	*n = 0;
	for (long i = 0; i < (long)across * down; i++) {
		Sum *s = sums + i;
		if (s->area < 100.0) continue;
		double side = fmin(sqrt(s->area) * 1.08, cell * 0.8);
		out[(*n)++] = (House){s->x / s->area, s->y / s->area, s->z / s->area, side * 0.85, side * 1.17, atan2(s->s, s->c) / 4, s->area, s->volume / s->area, HOUSE};
	}
	free(sums);
	return out;
}

static uint16_t whole(double v) { return v < 0 ? 0 : v > 65535 ? 65535 : (uint16_t)(v + 0.5); }

int main(int argc, char **argv) {
	built = calloc(ACROSS * DOWN, sizeof(float));
	for (int i = 2; i + 1 < argc; i += 2) file(argv[i], argv[i + 1]);
	long kinds[KINDS] = {0};
	for (long i = 0; i < count; i++) { houses[i].height = height_of(houses + i); kinds[houses[i].kind]++; }
	for (int i = 0; i < KINDS; i++) fprintf(stderr, "kind %d: %ld\n", i, kinds[i]);
	if (unknown) fprintf(stderr, "of unknown kind: %ld\n", unknown);
	FILE *out = fopen(argv[1], "wb");
	// The same outline twice: only the higher one stays, or both flicker.
	qsort(houses, count, sizeof(House), by_tile);
	long left = 0;
	for (long i = 0; i < count; i++) {
		int twice = 0;
		for (long k = left - 1; k >= 0 && k > left - 400 && houses[k].y - houses[i].y < 0.4 && !twice; k--)
			if (fabs(houses[k].x - houses[i].x) < 0.4 && fabs(houses[k].area - houses[i].area) < houses[i].area * 0.1) {
				if (houses[i].height > houses[k].height) houses[k].height = houses[i].height;
				twice = 1;
			}
		if (!twice) houses[left++] = houses[i];
	}
	fprintf(stderr, "twice: %ld\n", count - left);
	count = left;
	for (deep = 0; deep < 3; deep++) {
		long n = count;
		House *all = deep ? merged(&n) : houses;
		qsort(all, n, sizeof(House), by_tile);
		int tiles = 0;
		long most = 0;
		for (long from = 0, to; from < n; from = to) {
			int c, r, c2, r2;
			tile_of(all + from, &c, &r);
			for (to = from + 1; to < n; to++) { tile_of(all + to, &c2, &r2); if (c2 != c || r2 != r) break; }
			int32_t head[4] = {deep, c, r, to - from};
			fwrite(head, 4, 4, out);
			double unit = SIDE[deep] / 40000.0;
			// x and south from the corner of the tile, ground every 0.1 m; the sides every 0.1 m
			for (int k = 0; k < 5; k++)
				for (long i = from; i < to; i++) {
					House *h = all + i;
					uint16_t v = whole(k == 0 ? (h->x - WEST - c * SIDE[deep]) / unit : k == 1 ? (TOP - h->y - r * SIDE[deep]) / unit
							: k == 2 ? h->z * 10 : k == 3 ? h->across * 10 : h->along * 10);
					fwrite(&v, 2, 1, out);
				}
			// 256 steps for half a turn of the ridge, 0 = east, counted towards north; height every half metre; kind
			for (int k = 0; k < 3; k++)
				for (long i = from; i < to; i++) {
					House *h = all + i;
					double turn = fmod(h->turn / M_PI + 8.0, 1.0) * 256.0;
					uint8_t v = k == 0 ? (uint8_t)((int)(turn + 0.5) & 255) : k == 1 ? (uint8_t)fmin(h->height * 2 + 0.5, 255) : (uint8_t)h->kind;
					fwrite(&v, 1, 1, out);
				}
			tiles++;
			if (to - from > most) most = to - from;
		}
		fprintf(stderr, "level %d: %ld houses in %d tiles, at most %ld\n", deep, n, tiles, most);
	}
	return fclose(out);
}
