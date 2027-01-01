"""Shared by the tools in tools/alti: running thin.c, reading its records."""
import os
import struct
import subprocess

GEO = ".godot/geo"
THIN = GEO + "/thin"
HEAD = struct.Struct("<5i2f")


def build():
    os.makedirs(GEO, exist_ok=True)
    if not os.path.exists(THIN) or os.path.getmtime(THIN) < os.path.getmtime("tools/alti/thin.c"):
        subprocess.run(["gcc", "-O2", "-Wall", "-o", THIN, "tools/alti/thin.c", "-lm"], check=True)


def start():
    return subprocess.Popen(["nice", "-n", "19", THIN], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)


def thin(worker, east, north, tolerance, step, steepest, method, out):
    """Number of measured tiles in the block; -1 = a far tile with land nobody knows, nothing was written."""
    worker.stdin.write("%d %d %f %f %f %d %s\n" % (east, north, tolerance, step, steepest, method, out))
    worker.stdin.flush()
    answer = worker.stdout.readline().split()
    if len(answer) != 3:
        raise RuntimeError("thin.c stopped")
    return int(answer[2])


def records(path):
    """(level, column, row, kept, worst, mean, bytes)"""
    data = open(path, "rb").read()
    at = 0
    while at < len(data):
        level, c, r, kept, size, worst, mean = HEAD.unpack_from(data, at)
        at += HEAD.size
        yield level, c, r, kept, worst, mean, data[at:at + size]
        at += size
