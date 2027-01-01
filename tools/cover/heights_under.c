/* Raw heights (swissALTI3D, 2 m) under given runs, for make_waters.py. stdin: int32 east, north (km), runs, then per run
   3 x int32 (row from the north, first, last); stdout: float32 per point, 0 where the tile is missing.
   Build: gcc -O2 -w -o .godot/geo/heights_under tools/cover/heights_under.c -lm */
#define main thin_main
#include "../alti/thin.c"
#undef main

int main(void) {
	static float heights[KM * KM];
	int32_t head[3], run[3];
	while (fread(head, 4, 3, stdin) == 3) {
		if (!read_tile(head[0], head[1], heights)) memset(heights, 0, sizeof heights);
		for (int i = 0; i < head[2]; i++) {
			if (fread(run, 4, 3, stdin) != 3) return 1;
			if (run[0] < 0 || run[0] >= KM || run[1] < 0 || run[2] >= KM || run[1] > run[2]) return 2;
			fwrite(heights + run[0] * KM + run[1], 4, run[2] - run[1] + 1, stdout);
		}
	}
	return 0;
}
