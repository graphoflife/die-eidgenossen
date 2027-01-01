/* Finds standing water in the raw heights (swissALTI3D, 2 m): swisstopo sets the surface of a lake to one height, so
   its points agree to a millimetre or two, which no field and no car park does. River pools come out as well;
   make_waters.py sorts them out.
   stdin: <km east> <km north of the south-west corner> per line; stdout, for every level region of a tile:
     int32 east, north, points, runs; float32 lowest, highest; then per run int16 row (from the north), first, last.
   Build: gcc -O2 -w -o .godot/geo/level_water tools/cover/level_water.c -lm
   The files read are downloads: read_tile() of thin.c checks every length and offset. */
#define main thin_main
#include "../alti/thin.c"
#undef main

static const float SAME = 0.0015f;      /* metres between two neighbours of one water */
static const float MOST_RANGE = 0.12f;  /* and between its lowest and highest point */
enum { SMALLEST = 60, AT_THE_EDGE = 8, ALL = KM * KM };

static float heights[ALL];
static int stack[ALL], owner[ALL];

int main(void) {
	int east, north;
	while (scanf("%d %d", &east, &north) == 2) {
		if (!read_tile(east, north, heights)) continue;
		memset(owner, 0, sizeof owner);
		int number = 0;
		for (int i = 0; i < ALL; i++) {
			if (owner[i] || heights[i] < 100.0f) continue;
			int top = 0, count = 0, x0 = KM, x1 = 0, y0 = KM, y1 = 0;
			float low = heights[i], high = low;
			number++;
			owner[i] = number;
			stack[top++] = i;
			while (top) {
				int k = stack[--top], x = k % KM, y = k / KM;
				count++;
				if (x < x0) x0 = x;
				if (x > x1) x1 = x;
				if (y < y0) y0 = y;
				if (y > y1) y1 = y;
				low = fminf(low, heights[k]);
				high = fmaxf(high, heights[k]);
				int beside[4] = {x > 0 ? k - 1 : -1, x < KM - 1 ? k + 1 : -1, y > 0 ? k - KM : -1, y < KM - 1 ? k + KM : -1};
				for (int j = 0; j < 4; j++) {
					int b = beside[j];
					if (b >= 0 && !owner[b] && fabsf(heights[b] - heights[k]) < SAME) { owner[b] = number; stack[top++] = b; }
				}
			}
			int is_at_edge = x0 == 0 || y0 == 0 || x1 == KM - 1 || y1 == KM - 1;
			if (count < (is_at_edge ? AT_THE_EDGE : SMALLEST) || high - low > MOST_RANGE) continue;
			static int16_t runs[ALL * 3];
			int32_t n = 0;
			for (int y = y0; y <= y1; y++)
				for (int x = x0; x <= x1; x++) {
					if (owner[y * KM + x] != number) continue;
					int first = x;
					while (x < x1 && owner[y * KM + x + 1] == number) x++;
					runs[n * 3] = y; runs[n * 3 + 1] = first; runs[n * 3 + 2] = x;
					n++;
				}
			int32_t head[4] = {east, north, count, n};
			float range[2] = {low, high};
			fwrite(head, 4, 4, stdout); fwrite(range, 4, 2, stdout); fwrite(runs, 6, n, stdout);
		}
	}
	return 0;
}
