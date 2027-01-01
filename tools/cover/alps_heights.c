/* Heights abroad for tools/cover/make_alps.py: puts the raw Copernicus tiles (float, 3600 x 3600, north first) into
 * three nets of Swiss coordinates (LV03) and joins them softly to what swisstopo has measured.
 *   gcc -O2 -fopenmp -o .godot/geo/alps_heights tools/cover/alps_heights.c -lm
 *   alps_heights <folder with N46_E008.raw> <wide in> <wide out> <alps out> <fine out>
 * wide and alps: red + 256 * green = height in 0.25 m; blue 255 = water, 64 = measured abroad, 128 = nobody knows. */
#include <fcntl.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define TILE 3600
#define WIDE_W 3540
#define WIDE_H 2280
#define WIDE_EAST 480037.5
#define WIDE_NORTH 301962.5
/* All land there is: whole tiles of 16 km, counted from the corner in true_heights.gd. As in make_alps.py, thin.c, alps_land.gd. */
#define AREA_WEST 330000.0
#define AREA_NORTH 434000.0
#define ALPS_STEP 200.0
#define ALPS_W 5040
#define ALPS_H 3360
#define FINE 32.0
#define FINE_W 31500
#define FINE_H 21000
#define PLAIN 330.0f     /* metres above the sea, where nobody knows the land */
#define JOIN 15          /* cells of 100 m over which the two measurements become one */
#define SMALLEST 6       /* cells of 200 m: smaller water is left out */
static float *tiles[90][60];
static const char *folder;

/* The files are mapped, so that all of them together need no memory of their own. */
static void open_tiles(void) {
	for (int lat = 0; lat < 90; lat++)
		for (int lon = 0; lon < 60; lon++) {
			char path[1000];
			struct stat about;
			snprintf(path, sizeof path, "%s/N%02d_E%03d.raw", folder, lat, lon);
			int file = open(path, O_RDONLY);
			if (file < 0) continue;
			if (!fstat(file, &about) && about.st_size == 4L * TILE * TILE) {
				void *data = mmap(NULL, about.st_size, PROT_READ, MAP_PRIVATE, file, 0);
				if (data != MAP_FAILED) tiles[lat][lon] = data;
			}
			close(file);
		}
}

/* Column and row are counted over the whole earth: 3600 to a degree, rows from the pole. */
static float value(long column, long row) {
	int lon = column / TILE, lat = 89 - row / TILE;
	/* The first row of a tile lies on its northern edge. */
	if (lat < 0 || lon < 0 || lat >= 90 || lon >= 60) return NAN;
	float *t = tiles[lat][lon];
	return t ? t[(row % TILE) * TILE + column % TILE] : NAN;
}

/* LV03 to WGS84 without shortcuts: swisstopo, "Formeln und Konstanten fuer die Berechnung der Schweizerischen
 * schiefachsigen Zylinderprojektion", then the three shifts from Bessel to WGS84. */
static void to_wgs(double east, double north, double *lon, double *lat) {
	const double A = 6377397.155, E2 = 0.006674372230614, R = 6378815.90365, ALPHA = 1.00072913843038, K = 0.0030667323772751;
	const double B0 = (46 + 54 / 60.0 + 27.83324844 / 3600) * M_PI / 180, LON0 = (7 + 26 / 60.0 + 22.5 / 3600) * M_PI / 180;
	double e = sqrt(E2), l1 = (east - 600000) / R, b1 = 2 * (atan(exp((north - 200000) / R)) - M_PI / 4);
	double b = asin(cos(B0) * sin(b1) + sin(B0) * cos(b1) * cos(l1));
	double l = atan(sin(l1) / (cos(B0) * cos(l1) - sin(B0) * tan(b1)));
	double phi = b, lambda = LON0 + l / ALPHA;
	for (int i = 0; i < 6; i++)
		phi = 2 * atan(exp((log(tan(M_PI / 4 + b / 2)) - K) / ALPHA + e * log(tan(M_PI / 4 + asin(e * sin(phi)) / 2)))) - M_PI / 2;
	double n = A / sqrt(1 - E2 * sin(phi) * sin(phi));
	double x = n * cos(phi) * cos(lambda) + 674.374, y = n * cos(phi) * sin(lambda) + 15.056, z = n * (1 - E2) * sin(phi) + 405.346;
	const double A2 = 6378137.0, E22 = 0.00669437999014;
	double p = sqrt(x * x + y * y);
	phi = atan2(z, p * (1 - E22));
	for (int i = 0; i < 4; i++) {
		n = A2 / sqrt(1 - E22 * sin(phi) * sin(phi));
		phi = atan2(z + E22 * n * sin(phi), p);
	}
	*lon = atan2(y, x) * 180 / M_PI;
	*lat = phi * 180 / M_PI;
}

/* Mean of n x n samples of a cell given by its four corners (south-west, south-east, north-west, north-east);
 * wet = share that lies in level water. NAN outside the tiles. */
static float mean(const double lon[4], const double lat[4], int n, float *wet) {
	double sum = 0;
	int level = 0;
	for (int j = 0; j < n; j++)
		for (int i = 0; i < n; i++) {
			double u = (i + 0.5) / n, v = (j + 0.5) / n;
			double c = ((lon[0] * (1 - u) + lon[1] * u) * (1 - v) + (lon[2] * (1 - u) + lon[3] * u) * v) * TILE;
			double r = (90 - ((lat[0] * (1 - u) + lat[1] * u) * (1 - v) + (lat[2] * (1 - u) + lat[3] * u) * v)) * TILE;
			long x = floor(c), y = floor(r);
			float a = value(x, y), b = value(x + 1, y), d = value(x, y + 1), e = value(x + 1, y + 1);
			if (isnan(a) || isnan(b) || isnan(d) || isnan(e)) return NAN;
			double s = c - x, t = r - y;
			sum += (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + e * s) * t;
			/* Water was made level by hand there: exactly the same number, which land never has. */
			level += a == b && a == d && a == e;
		}
	*wet = level / (float)(n * n);
	return sum / (n * n);
}


static float cell(double east, double north, double step, int n, float *wet) {
	double lon[4], lat[4];
	for (int k = 0; k < 4; k++) to_wgs(east + (k % 2 ? 0.5 : -0.5) * step, north + (k / 2 ? 0.5 : -0.5) * step, &lon[k], &lat[k]);
	return mean(lon, lat, n, wet);
}

static void put(uint8_t *p, float height, int mark) {
	long v = lround(height * 4);
	v = v < 0 ? 0 : v > 65535 ? 65535 : v;
	p[0] = v & 255;
	p[1] = v >> 8;
	p[2] = mark;
}

static float height_of(const uint8_t *p) { return (p[0] + 256 * p[1]) / 4.0f; }

/* Leaves out pools of fewer cells. */
static void drop_small(uint8_t *net, int w, int h, int least) {
	uint8_t *seen = calloc(w * (size_t)h, 1);
	int *stack = malloc(sizeof(int) * w * (size_t)h);
	for (int s = 0; s < w * h; s++) {
		if (seen[s] || net[s * 3 + 2] != 254) continue;
		int count = 0, next = 0;
		stack[count++] = s;
		seen[s] = 1;
		while (next < count) {
			int at = stack[next++], x = at % w, y = at / w;
			int beside[4] = {x > 0 ? at - 1 : -1, x < w - 1 ? at + 1 : -1, y > 0 ? at - w : -1, y < h - 1 ? at + w : -1};
			for (int k = 0; k < 4; k++)
				if (beside[k] >= 0 && !seen[beside[k]] && net[beside[k] * 3 + 2] == 254) {
					seen[beside[k]] = 1;
					stack[count++] = beside[k];
				}
		}
		for (int k = 0; k < count; k++) net[stack[k] * 3 + 2] = count >= least ? 255 : 64;
	}
	free(seen);
	free(stack);
}

/* What has to be added to Copernicus: all of it where swisstopo has measured, fading out over JOIN cells abroad. */
static float *off;

static float off_at(double east, double north) {
	double x = (east - WIDE_EAST) / 100, y = (WIDE_NORTH - north) / 100;
	if (x < 0 || y < 0 || x >= WIDE_W - 1 || y >= WIDE_H - 1) return 0;
	const float *o = off + (int)y * (long)WIDE_W + (int)x;
	x -= (int)x;
	y -= (int)y;
	return (o[0] * (1 - x) + o[1] * x) * (1 - y) + (o[WIDE_W] * (1 - x) + o[WIDE_W + 1] * x) * y;
}

/* The whole Alps every FINE metres, for tools/alti/thin.c: 16 bits a value, 0.25 m, 0 = nobody knows. */
static void write_fine(const char *path) {
	enum { NODE = 16 };
	FILE *f = fopen(path, "wb");
	uint16_t *band = malloc(2L * FINE_W * NODE);
	for (int top = 0; top < FINE_H; top += NODE) {
#pragma omp parallel for schedule(dynamic, 32)
		for (int left = 0; left < FINE_W; left += NODE) {
			/* The projection is worked out every 512 m; between, straight lines are right to a centimetre. */
			double lon[4], lat[4];
			for (int k = 0; k < 4; k++) to_wgs(AREA_WEST + (left + (k % 2) * NODE) * FINE, AREA_NORTH - (top + (k / 2) * NODE) * FINE, &lon[k], &lat[k]);
			for (int y = 0; y < NODE; y++)
				for (int x = 0; x < NODE && left + x < FINE_W; x++) {
					double a[4], b[4];
					float wet;
					for (int k = 0; k < 4; k++) {
						double u = (x + k % 2) / (double)NODE, v = (y + 1 - k / 2) / (double)NODE;
						a[k] = (lon[0] * (1 - u) + lon[1] * u) * (1 - v) + (lon[2] * (1 - u) + lon[3] * u) * v;
						b[k] = (lat[0] * (1 - u) + lat[1] * u) * (1 - v) + (lat[2] * (1 - u) + lat[3] * u) * v;
					}
					float height = mean(a, b, 2, &wet);
					long v = isnan(height) ? 0 : lround((height + off_at(AREA_WEST + (left + x + 0.5) * FINE, AREA_NORTH - (top + y + 0.5) * FINE)) * 4);
					band[(long)y * FINE_W + left + x] = isnan(height) ? 0 : v < 1 ? 1 : v > 65535 ? 65535 : v;
				}
		}
		fwrite(band, 2, (long)FINE_W * NODE, f);
	}
	fclose(f);
}

/* Beyond the last tiles the land runs out into a plain, from cell to cell; reach = cells until most of it is gone. */
static void fill_unknown(uint8_t *net, int w, int h, float reach) {
	int *queue = malloc(sizeof(int) * w * (size_t)h), count = 0;
	for (int i = 0; i < w * h; i++)
		if (net[i * 3 + 2] != 128) queue[count++] = i;
	for (int next = 0; next < count; next++) {
		int at = queue[next], x = at % w, y = at / w;
		int beside[4] = {x > 0 ? at - 1 : -1, x < w - 1 ? at + 1 : -1, y > 0 ? at - w : -1, y < h - 1 ? at + w : -1};
		for (int k = 0; k < 4; k++) {
			uint8_t *p = net + beside[k] * 3L;
			if (beside[k] < 0 || p[2] != 128 || p[0] || p[1]) continue;
			float sum = 0;
			int n = 0;
			for (int b = -1; b <= 1; b++)
				for (int a = -1; a <= 1; a++) {
					int X = x + a, Y = y + b;
					if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
					const uint8_t *q = net + ((long)Y * w + X) * 3;
					if (q[2] == 128 && !q[0] && !q[1]) continue;
					sum += height_of(q);
					n++;
				}
			put(p, fmaxf(sum / n + (PLAIN - sum / n) / reach, 0.25f), 128);
			queue[count++] = beside[k];
		}
	}
	free(queue);
}

int main(int count, char **word) {
	if (count != 6) return 1;
	folder = word[1];
	open_tiles();
	double lon, lat;
	to_wgs(600000, 200000, &lon, &lat);
	printf("Bern: %.6f %.6f (should be 7.438637 46.951083)\n", lon, lat);

	size_t cells = (size_t)WIDE_W * WIDE_H;
	uint8_t *wide = malloc(cells * 3), *abroad = malloc(cells);
	FILE *f = fopen(word[2], "rb");
	if (!f || fread(wide, 3, cells, f) != cells) return 2;
	fclose(f);
	int *from = malloc(sizeof(int) * cells);
	for (size_t i = 0; i < cells; i++) {
		abroad[i] = wide[i * 3 + 2] == 128 || wide[i * 3 + 2] == 64;
		from[i] = abroad[i] ? -1 : (int)i;
	}
	/* For each cell abroad the nearest measured one, found by passing it on. */
	for (int pass = 0; pass < 2; pass++)
		for (int k = 0; k < (int)cells; k++) {
			int i = pass ? (int)cells - 1 - k : k, x = i % WIDE_W, y = i / WIDE_W, d = pass ? 1 : -1;
			if (!abroad[i]) continue;
			int near[4][2] = {{x + d, y}, {x, y + d}, {x + d, y + d}, {x - d, y + d}};
			for (int n = 0; n < 4; n++) {
				if (near[n][0] < 0 || near[n][1] < 0 || near[n][0] >= WIDE_W || near[n][1] >= WIDE_H) continue;
				int one = from[near[n][1] * WIDE_W + near[n][0]];
				if (one >= 0 && (from[i] < 0 || hypot(one % WIDE_W - x, one / WIDE_W - y) < hypot(from[i] % WIDE_W - x, from[i] / WIDE_W - y))) from[i] = one;
			}
		}
	float *raw = malloc(4 * cells), *water = malloc(4 * cells);
	off = calloc(cells, sizeof(float));
#pragma omp parallel for schedule(dynamic, 8)
	for (int y = 0; y < WIDE_H; y++)
		for (int x = 0; x < WIDE_W; x++) {
			size_t i = (size_t)y * WIDE_W + x;
			raw[i] = cell(WIDE_EAST + x * 100.0, WIDE_NORTH - y * 100.0, 100, 5, water + i);
			if (!abroad[i] && !isnan(raw[i])) off[i] = height_of(wide + i * 3) - raw[i];
		}
	double sum = 0, square = 0;
	long known = 0, filled = 0, unknown = 0;
	for (size_t i = 0; i < cells; i++)
		if (!abroad[i]) sum += off[i], square += off[i] * off[i], known++;
	printf("in Switzerland, %ld cells: swisstopo minus Copernicus %.2f m, spread %.1f m\n", known, sum / known, sqrt(square / known - sum / known * sum / known));
	for (int y = 0; y < WIDE_H; y++)
		for (int x = 0; x < WIDE_W; x++) {
			size_t i = (size_t)y * WIDE_W + x;
			if (!abroad[i]) continue;
			if (isnan(raw[i])) { unknown++; put(wide + i * 3, 0, 128); continue; }
			double away = from[i] < 0 ? JOIN : hypot(from[i] % WIDE_W - x, from[i] / WIDE_W - y);
			if (away < JOIN && water[i] <= 0.5) off[i] = off[from[i]] * (1 - away / JOIN);
			put(wide + i * 3, raw[i] + off[i], water[i] > 0.5 ? 254 : 64);
			filled++;
		}
	drop_small(wide, WIDE_W, WIDE_H, SMALLEST * 4);
	fill_unknown(wide, WIDE_W, WIDE_H, 60);
	printf("wide: %ld cells abroad measured, %ld unknown\n", filled, unknown);
	f = fopen(word[3], "wb");
	fwrite(wide, 3, cells, f);
	fclose(f);

	uint8_t *alps = malloc((size_t)ALPS_W * ALPS_H * 3);
	long there = 0;
#pragma omp parallel for schedule(dynamic, 8) reduction(+ : there)
	for (int y = 0; y < ALPS_H; y++)
		for (int x = 0; x < ALPS_W; x++) {
			uint8_t *p = alps + ((size_t)y * ALPS_W + x) * 3;
			double east = AREA_WEST + (x + 0.5) * ALPS_STEP, north = AREA_NORTH - (y + 0.5) * ALPS_STEP;
			float wet, height = cell(east, north, ALPS_STEP, 8, &wet);
			there += !isnan(height);
			if (isnan(height)) put(p, 0, 128);
			else put(p, fmaxf(height + off_at(east, north), 0.25f), wet > 0.5 ? 254 : 64);
		}
	drop_small(alps, ALPS_W, ALPS_H, SMALLEST);
	fill_unknown(alps, ALPS_W, ALPS_H, 30);
	printf("alps: %d x %d, %.0f %% known\n", ALPS_W, ALPS_H, 100.0 * there / ((double)ALPS_W * ALPS_H));
	f = fopen(word[4], "wb");
	fwrite(alps, 3, (size_t)ALPS_W * ALPS_H, f);
	fclose(f);
	write_fine(word[5]);
	return 0;
}
