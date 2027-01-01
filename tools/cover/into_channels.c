/* Moves the rivers and streams of the map (1:200000) into the channels that the raw heights (swissALTI3D, 2 m) show,
   for make_streams.py. stdin: per line int32 number of points, float64 width, then float64 east, north (LV95) each;
   stdout: int32 number of points, float32 mean and greatest way moved, then float64 east, north each.
   Every STEP metres the ground is read across the line, and of all ways through these cuts the one is taken that lies
   deepest between its own banks and does not leap. Where nothing is measured the line stays as it is.
   Build: gcc -O2 -w -o .godot/geo/into_channels tools/cover/into_channels.c -lm */
#define main thin_main
#include "../alti/thin.c"
#undef main

enum { KEEP = 160, SIDES = 12, ACROSS = 2 * SIDES + 1, MOST_POINTS = 200000 };
static const double STEP = 12.0, APART = 4.0;     /* metres along the line, metres across it */
static const double DEEPEST = 4.0;                /* metres under the banks; more does not count */
static const double STAYS = 0.0007, STRAIGHT = 0.22;  /* price of being away from the line of the map, and of one leap */
static const double EXACT = 1.2;                  /* metres a point may be off to be left out */

static struct { int e, n, there; long used; float *h; } shelf[KEEP];
static long now;

static float *tile(int e, int n) {
	int old = 0;
	for (int i = 0; i < KEEP; i++) {
		if (shelf[i].h && shelf[i].e == e && shelf[i].n == n) { shelf[i].used = ++now; return shelf[i].there ? shelf[i].h : 0; }
		if (shelf[i].used < shelf[old].used) old = i;
	}
	if (!shelf[old].h) shelf[old].h = malloc(KM * KM * 4);
	shelf[old].e = e; shelf[old].n = n; shelf[old].used = ++now;
	shelf[old].there = read_tile(e, n, shelf[old].h);
	return shelf[old].there ? shelf[old].h : 0;
}

static double ground(double east, double north) {
	int e = floor(east / 1000), n = floor(north / 1000);
	float *h = tile(e, n);
	if (!h) return NAN;
	int x = (east - e * 1000.0) / 2, y = (n * 1000.0 + 1000.0 - north) / 2;
	double v = h[(y > 499 ? 499 : y) * KM + (x > 499 ? 499 : x)];
	return v > 100 && v < 5000 ? v : NAN;
}

static double px[MOST_POINTS], py[MOST_POINTS], qx[MOST_POINTS], qy[MOST_POINTS];
static float price[MOST_POINTS][ACROSS]; static signed char from[MOST_POINTS][ACROSS];
static char keep[MOST_POINTS];

static void thin_line(int a, int b) {
	double dx = qx[b] - qx[a], dy = qy[b] - qy[a], len = dx * dx + dy * dy, worst = 0; int at = 0;
	for (int i = a + 1; i < b; i++) {
		double t = len > 0 ? ((qx[i] - qx[a]) * dx + (qy[i] - qy[a]) * dy) / len : 0;
		t = fmin(fmax(t, 0), 1);
		double off = hypot(qx[i] - qx[a] - t * dx, qy[i] - qy[a] - t * dy);
		if (off > worst) { worst = off; at = i; }
	}
	if (worst > EXACT) { keep[at] = 1; thin_line(a, at); thin_line(at, b); }
}

int main(void) {
	int32_t given; double width;
	while (fread(&given, 4, 1, stdin) == 1 && fread(&width, 8, 1, stdin) == 1) {
		if (given < 2 || given > MOST_POINTS) return 1;
		static double raw[2 * MOST_POINTS];
		if (fread(raw, 16, given, stdin) != given) return 1;
		int count = 0;
		for (int i = 0; i + 1 < given; i++) {
			double len = hypot(raw[2 * i + 2] - raw[2 * i], raw[2 * i + 3] - raw[2 * i + 1]);
			int parts = ceil(len / STEP); if (parts < 1) parts = 1;
			for (int k = 0; k < parts && count < MOST_POINTS - 1; k++, count++) {
				px[count] = raw[2 * i] + (raw[2 * i + 2] - raw[2 * i]) * k / parts;
				py[count] = raw[2 * i + 1] + (raw[2 * i + 3] - raw[2 * i + 1]) * k / parts;
			}
		}
		px[count] = raw[2 * given - 2]; py[count++] = raw[2 * given - 1];
		double arm = fmax(16.0, width * 0.7), half = width * 0.3, sum = 0, most = 0;
		static double nx[MOST_POINTS], ny[MOST_POINTS];
		for (int i = 0; i < count; i++) {
			int a = i > 2 ? i - 3 : 0, b = i + 3 < count ? i + 3 : count - 1;
			double dx = px[b] - px[a], dy = py[b] - py[a], len = fmax(hypot(dx, dy), 0.01);
			nx[i] = -dy / len; ny[i] = dx / len;
			for (int s = 0; s < ACROSS; s++) {
				double o = (s - SIDES) * APART, h[5];
				for (int k = 0; k < 5; k++) {
					double at = o + (k == 0 ? -arm : k == 4 ? arm : (k - 2) * half);
					h[k] = ground(px[i] + nx[i] * at, py[i] + ny[i] * at);
				}
				double deep = (h[1] + h[2] + h[3]) / 3 - (h[0] + h[4]) / 2;
				deep = isnan(deep) ? 0 : fmin(fmax(deep, -DEEPEST), DEEPEST);
				double here = deep + STAYS * o * o + (isnan(h[2]) && s != SIDES ? 3 : 0), best = 1e30; int where = s;
				if (i == 0) best = 0;
				else for (int p = s < 3 ? 0 : s - 3; p <= s + 3 && p < ACROSS; p++) {
					double v = price[i - 1][p] + STRAIGHT * (p - s) * (p - s);
					if (v < best) { best = v; where = p; }
				}
				price[i][s] = best + here; from[i][s] = where;
			}
		}
		int s = 0;
		for (int k = 1; k < ACROSS; k++) if (price[count - 1][k] < price[count - 1][s]) s = k;
		static double off[MOST_POINTS];
		for (int i = count - 1; i >= 0; i--) { off[i] = (s - SIDES) * APART; s = from[i][s]; }
		for (int i = 0; i < count; i++) {
			/* The steps of APART metres are rounded away. */
			double o = 0, w = 0;
			for (int k = -2; k <= 2; k++) if (i + k >= 0 && i + k < count) { double v = 3 - abs(k); o += off[i + k] * v; w += v; }
			o /= w; sum += fabs(o); most = fmax(most, fabs(o));
			qx[i] = px[i] + nx[i] * o; qy[i] = py[i] + ny[i] * o; keep[i] = 0;
		}
		keep[0] = keep[count - 1] = 1;
		thin_line(0, count - 1);
		int32_t left = 0; float says[2] = { sum / count, most };
		for (int i = 0; i < count; i++) left += keep[i];
		fwrite(&left, 4, 1, stdout); fwrite(says, 4, 2, stdout);
		for (int i = 0; i < count; i++) if (keep[i]) { fwrite(qx + i, 8, 1, stdout); fwrite(qy + i, 8, 1, stdout); }
	}
	return 0;
}
