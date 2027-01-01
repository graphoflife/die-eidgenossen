/* How far it is to the shore, for make_waters.py. stdin: int32 lakes; then per lake int32 runs and per run
   3 x int32 (row, first, last) in points of 2 m from the corner of the map. Arguments: metres of the net, and west and
   north of its first point, counted from the same corner. stdout per lake: int32 cells, then per cell
   int32 column, row and float32 metres: above 0 on the water, below 0 beside it, up to REACH.
   Build: gcc -O2 -w -o .godot/geo/shore_distance tools/cover/shore_distance.c -lm */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { BLOCK = 1000, RIM = 40, SIDE = BLOCK + 2 * RIM };
static const float REACH = 64.0f;
static uint8_t wet[SIDE * SIDE];
static float inside[SIDE * SIDE], outside[SIDE * SIDE];

/* Felzenszwalb and Huttenlocher: squares of the distance along one line. */
static void line(float *f, int n, int step) {
	static float d[SIDE], z[SIDE + 1], g[SIDE];
	static int v[SIDE];
	int k = 0;
	for (int i = 0; i < n; i++) g[i] = f[i * step];
	v[0] = 0; z[0] = -1e20f; z[1] = 1e20f;
	for (int q = 1; q < n; q++) {
		float s = ((g[q] + (float)q * q) - (g[v[k]] + (float)v[k] * v[k])) / (2 * q - 2 * v[k]);
		while (s <= z[k]) { k--; s = ((g[q] + (float)q * q) - (g[v[k]] + (float)v[k] * v[k])) / (2 * q - 2 * v[k]); }
		k++; v[k] = q; z[k] = s; z[k + 1] = 1e20f;
	}
	k = 0;
	for (int q = 0; q < n; q++) { while (z[k + 1] < q) k++; d[q] = (float)(q - v[k]) * (q - v[k]) + g[v[k]]; }
	for (int i = 0; i < n; i++) f[i * step] = d[i];
}

/* Only between these columns and rows: what the lake can reach. */
static void spread(float *f, int x0, int x1, int y0, int y1) {
	for (int x = x0; x <= x1; x++) line(f + y0 * SIDE + x, y1 - y0 + 1, SIDE);
	for (int y = y0; y <= y1; y++) line(f + y * SIDE + x0, x1 - x0 + 1, 1);
}

static int within(int v) { return v < 0 ? 0 : v > SIDE - 1 ? SIDE - 1 : v; }

int main(int count_of_words, char **words) {
	if (count_of_words != 4) return 1;
	double net = atof(words[1]), west = atof(words[2]), north = atof(words[3]);
	int32_t lakes, n;
	if (fread(&lakes, 4, 1, stdin) != 1) return 1;
	for (int l = 0; l < lakes; l++) {
		if (fread(&n, 4, 1, stdin) != 1 || n < 1 || n > 50000000) return 2;
		int32_t *runs = malloc(12L * n);
		if (fread(runs, 12, n, stdin) != (size_t)n) return 2;
		int x0 = 1 << 30, x1 = 0, y0 = 1 << 30, y1 = 0;
		for (int i = 0; i < n; i++) {
			if (runs[i * 3] < y0) y0 = runs[i * 3];
			if (runs[i * 3] > y1) y1 = runs[i * 3];
			if (runs[i * 3 + 1] < x0) x0 = runs[i * 3 + 1];
			if (runs[i * 3 + 2] > x1) x1 = runs[i * 3 + 2];
		}
		int32_t *cells = NULL, many = 0, room = 0;
		for (int by = (y0 - RIM) / BLOCK - 1; by <= (y1 + RIM) / BLOCK; by++) for (int bx = (x0 - RIM) / BLOCK - 1; bx <= (x1 + RIM) / BLOCK; bx++) {
			int left = bx * BLOCK - RIM, top = by * BLOCK - RIM, any = 0;
			memset(wet, 0, sizeof wet);
			for (int i = 0; i < n; i++) {
				int y = runs[i * 3] - top;
				if (y < 0 || y >= SIDE) continue;
				int a = runs[i * 3 + 1] - left, b = runs[i * 3 + 2] - left;
				if (a < 0) a = 0;
				if (b > SIDE - 1) b = SIDE - 1;
				if (a <= b) { memset(wet + y * SIDE + a, 1, b - a + 1); any = 1; }
			}
			if (!any) continue;
			int l = within(x0 - RIM - left), m = within(x1 + RIM - left), t = within(y0 - RIM - top), u = within(y1 + RIM - top);
			for (int y = t; y <= u; y++) for (int x = l; x <= m; x++) { int i = y * SIDE + x; inside[i] = wet[i] ? 1e9f : 0; outside[i] = wet[i] ? 0 : 1e9f; }
			spread(inside, l, m, t, u); spread(outside, l, m, t, u);
			/* Points of the net whose place lies in this block without its rim. A point of 2 m has its middle at + 1 m. */
			int c0 = ceil((bx * BLOCK * 2.0 - west) / net), c1 = ceil(((bx + 1) * BLOCK * 2.0 - west) / net);
			int r0 = ceil((by * BLOCK * 2.0 - north) / net), r1 = ceil(((by + 1) * BLOCK * 2.0 - north) / net);
			for (int r = r0; r < r1; r++) for (int c = c0; c < c1; c++) {
				double x = (west + c * net - 1.0) / 2.0 - left, y = (north + r * net - 1.0) / 2.0 - top;
				int ix = floor(x), iy = floor(y);
				if (ix < l || ix >= m || iy < t || iy >= u) continue;
				float sum = 0;
				for (int k = 0; k < 4; k++) {
					int i = (iy + k / 2) * SIDE + ix + k % 2;
					float share = (k % 2 ? x - ix : 1 - x + ix) * (k / 2 ? y - iy : 1 - y + iy);
					sum += share * (wet[i] ? sqrtf(inside[i]) - 0.5f : 0.5f - sqrtf(outside[i])) * 2.0f;
				}
				if (sum <= -REACH) continue;
				if (many == room) { room = room ? room * 2 : 1024; cells = realloc(cells, 12L * room); }
				if (sum > REACH) sum = REACH;
				cells[many * 3] = c; cells[many * 3 + 1] = r; memcpy(&cells[many * 3 + 2], &sum, 4); many++;
			}
		}
		fwrite(&many, 4, 1, stdout); fwrite(cells, 12, many, stdout);
		free(cells); free(runs);
	}
	return 0;
}
