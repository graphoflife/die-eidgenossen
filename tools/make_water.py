#!/usr/bin/env python3
"""Calculates the two seamless water patterns in assets/textures/ (plain Python,
about a minute; only needed again when a value below changes).

water_waves.png: red, green = slope of the surface, blue = height,
    alpha = slope squared. In the smaller mipmaps alpha minus the squared mean
    slope tells how rough the averaged waves are, so far water stays correct.
water_marks.png: red = light that waves focus on the bed, green = foam lace,
    blue = soft patches. Green and blue are spread evenly from 0 to 1.
"""
import cmath
import math
import random
import struct
import zlib

SIZE = 512
FOLDER = "assets/textures/"
WAVE_LENGTHS = (6.0, 110.0)    # longest and shortest wave: so many fit into the tile
WAVE_FALL = 1.80               # larger = smoother, long waves dominate
WAVE_SPREAD = 1.6              # larger = more waves run in the same direction (+x)
CREST = 0.75                   # pulls the crests together: 0 = round, 1 = sharp
SLOPE_RANGE = 1.0              # slope that red = 255 stands for
SLOPE_MEAN = 0.27              # root mean square of the slope
CAUSTIC_WAVES = (3.0, 13.0)
CAUSTIC_FOCUS = 0.040          # depth of the bed, in tile widths
FOAM_CELLS = (13, 31)


def fft(a, sign):
    """Radix-2, in place, length a power of two."""
    n = len(a)
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j |= bit
        if i < j:
            a[i], a[j] = a[j], a[i]
    length = 2
    while length <= n:
        half = length // 2
        roots = [cmath.exp(sign * 2j * math.pi * k / length) for k in range(half)]
        for start in range(0, n, length):
            for k in range(half):
                u = a[start + k]
                v = a[start + k + half] * roots[k]
                a[start + k] = u + v
                a[start + k + half] = u - v
        length *= 2
    return a


def to_field(spectrum):
    rows = [fft(row[:], 1) if any(row) else row[:] for row in spectrum]
    columns = [fft(list(column), 1) for column in zip(*rows)]
    return [[value.real for value in row] for row in zip(*columns)]


def spectrum_of(rng, low, high, fall, spread):
    """Random waves between two wave numbers, as rows of ky with kx inside."""
    grid = [[0j] * SIZE for _ in range(SIZE)]
    reach = int(high * 1.5)
    for y in range(-reach, reach + 1):
        for x in range(-reach, reach + 1):
            k = math.hypot(x, y)
            if k < 1.0:
                continue
            strength = k ** -(fall + 1.0) * math.exp(-(low / k) ** 4 * 0.6 - (k / high) ** 4)
            facing = abs(math.cos(math.atan2(y, x)))
            strength *= 0.35 + 0.65 * facing ** spread if spread > 0.0 else 1.0
            grid[y % SIZE][x % SIZE] = strength * complex(rng.gauss(0, 1), rng.gauss(0, 1))
    return grid


def pulled(spectrum, axis):
    """Sideways shift that sharpens the crests."""
    result = [[0j] * SIZE for _ in range(SIZE)]
    for y, row in enumerate(spectrum):
        for x, value in enumerate(row):
            if value:
                kx = x if x < SIZE // 2 else x - SIZE
                ky = y if y < SIZE // 2 else y - SIZE
                result[y][x] = 1j * value * (kx if axis == 0 else ky) / math.hypot(kx, ky)
    return result


def look_up(field, x, y):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    a, b = field[iy % SIZE], field[(iy + 1) % SIZE]
    left, right = ix % SIZE, (ix + 1) % SIZE
    return (a[left] * (1 - fx) + a[right] * fx) * (1 - fy) + (b[left] * (1 - fx) + b[right] * fx) * fy


def slopes(field):
    dx = [[(row[(x + 1) % SIZE] - row[x - 1]) * 0.5 * SIZE for x in range(SIZE)] for row in field]
    dy = [[(field[(y + 1) % SIZE][x] - field[y - 1][x]) * 0.5 * SIZE for x in range(SIZE)] for y in range(SIZE)]
    return dx, dy


def root_mean_square(*fields):
    return math.sqrt(sum(v * v for f in fields for row in f for v in row) / SIZE ** 2)


def spread_evenly(field):
    order = sorted((v, y, x) for y, row in enumerate(field) for x, v in enumerate(row))
    result = [[0.0] * SIZE for _ in range(SIZE)]
    for rank, (_, y, x) in enumerate(order):
        result[y][x] = rank / (len(order) - 1)
    return result


def make_waves():
    rng = random.Random(1478)
    spectrum = spectrum_of(rng, *WAVE_LENGTHS, WAVE_FALL, WAVE_SPREAD)
    height = to_field(spectrum)
    pull_x, pull_y = to_field(pulled(spectrum, 0)), to_field(pulled(spectrum, 1))
    # The pull is right when neighbouring points nearly meet on the steepest crests.
    steep = root_mean_square(*slopes(pull_x))
    by = CREST * SIZE / steep * 0.36
    height = [[look_up(height, x - pull_x[y][x] * by, y - pull_y[y][x] * by) for x in range(SIZE)] for y in range(SIZE)]
    dx, dy = slopes(height)
    scale = SLOPE_MEAN / root_mean_square(dx, dy)
    tall = 3.2 * root_mean_square(height)
    pixels = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            sx = max(-1.0, min(1.0, dx[y][x] * scale / SLOPE_RANGE))
            sy = max(-1.0, min(1.0, dy[y][x] * scale / SLOPE_RANGE))
            level = max(0.0, min(1.0, height[y][x] / tall * 0.5 + 0.5))
            pixels += bytes((round(sx * 127) + 128, round(sy * 127) + 128, round(level * 255), round(min(sx * sx + sy * sy, 1.0) * 255)))
    write_png(FOLDER + "water_waves.png", pixels, 4)
    print("height of the waves (rms) in tile widths: %.5f, blue covers +-%.5f" % (root_mean_square(height) * scale, tall * scale))


def make_caustics():
    """Sends a grid of light rays through waves and counts where they land."""
    rng = random.Random(7)
    field = to_field(spectrum_of(rng, *CAUSTIC_WAVES, 1.6, 0.0))
    dx, dy = slopes(field)
    bend = CAUSTIC_FOCUS / root_mean_square(dx, dy) * SIZE
    light = [[0.0] * SIZE for _ in range(SIZE)]
    for y2 in range(SIZE * 2):
        for x2 in range(SIZE * 2):
            x, y = x2 * 0.5, y2 * 0.5
            tx, ty = x - look_up(dx, x, y) * bend, y - look_up(dy, x, y) * bend
            ix, iy = math.floor(tx), math.floor(ty)
            fx, fy = tx - ix, ty - iy
            for oy, wy in ((0, 1 - fy), (1, fy)):
                for ox, wx in ((0, 1 - fx), (1, fx)):
                    light[(iy + oy) % SIZE][(ix + ox) % SIZE] += wx * wy * 0.25
    for _ in range(2):
        light = [[(row[x - 1] + 2 * row[x] + row[(x + 1) % SIZE]) * 0.25 for x in range(SIZE)] for row in light]
        light = [[(light[y - 1][x] + 2 * light[y][x] + light[(y + 1) % SIZE][x]) * 0.25 for x in range(SIZE)] for y in range(SIZE)]
    return light


def cell_edges(count, seed):
    """Distance to the border between random cells, seamless."""
    rng = random.Random(seed)
    points = [[(rng.random(), rng.random()) for _ in range(count)] for _ in range(count)]
    result = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        cy = y * count / SIZE
        for x in range(SIZE):
            cx = x * count / SIZE
            first = second = 9.0
            for oy in (-1, 0, 1):
                for ox in (-1, 0, 1):
                    gx, gy = int(cx) + ox, int(cy) + oy
                    px, py = points[gy % count][gx % count]
                    d = math.hypot(gx + px - cx, gy + py - cy)
                    if d < first:
                        first, second = d, first
                    elif d < second:
                        second = d
            result[y][x] = second - first
    return result


def make_marks():
    caustics = make_caustics()
    rng = random.Random(3)
    patches = to_field(spectrum_of(rng, 1.5, 60.0, 1.35, 0.0))
    size = root_mean_square(patches)
    big, small = cell_edges(FOAM_CELLS[0], 1), cell_edges(FOAM_CELLS[1], 2)
    foam = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            # Bent cells look like torn foam instead of a net.
            wx = x + patches[(y + 90) % SIZE][x] / size * 9.0
            wy = y + patches[y][(x + 170) % SIZE] / size * 9.0
            net = max(1.0 - look_up(big, wx, wy) * 2.4, 0.0) * 0.6 + max(1.0 - look_up(small, wx, wy) * 1.8, 0.0) * 0.55
            foam[y][x] = net + patches[(y + 256) % SIZE][(x + 256) % SIZE] / size * 0.30
    foam, patches = spread_evenly(foam), spread_evenly(patches)
    pixels = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            pixels += bytes((min(round(caustics[y][x] * 64), 255), round(foam[y][x] * 255), round(patches[y][x] * 255)))
    write_png(FOLDER + "water_marks.png", pixels, 3)


def write_png(path, pixels, channels):
    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    row = SIZE * channels
    raw = b"".join(b"\0" + bytes(pixels[y * row:(y + 1) * row]) for y in range(SIZE))
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6 if channels == 4 else 2, 0, 0, 0)
    with open(path, "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print(path)


make_waves()
make_marks()
