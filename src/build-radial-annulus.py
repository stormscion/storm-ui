"""Build a DXT5 BLP2 annulus with an antialiased inner edge and radial fade."""
from math import atan2, hypot, pi, sin
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parent
TARGET = globals().get("STAGE_ROOT", ROOT / "staging-companion") / "EpochModsStormscion/Media/RadialRings/Annulus.blp"
SIZE = 512
INNER = .29


def opacity(x, y, size):
    radius = hypot(2 * (x + .5) / size - 1, 2 * (y + .5) / size - 1)
    pixel = 2 / size
    coverage = min(1, max(0, (radius - INNER) / pixel + .5))
    outer = 1 - pixel / 2
    fade = min(1, max(0, (outer - radius) / (outer - INNER)))
    return round(coverage * fade * 255)


def compress(alpha, size):
    """Encode white DXT5 pixels with an independently interpolated alpha channel."""
    blocks = bytearray()
    for y in range(0, size, 4):
        for x in range(0, size, 4):
            samples = [
                alpha[min(y + row, size - 1) * size + min(x + col, size - 1)]
                for row in range(4) for col in range(4)
            ]
            high, low = max(samples), min(samples)
            values = [high, low] + [(high * (7 - step) + low * step) // 7 for step in range(1, 7)]
            indices = 0
            if high != low:
                for i, value in enumerate(samples):
                    closest = min(range(8), key=lambda index: abs(value - values[index]))
                    indices |= closest << (3 * i)
            blocks.extend(bytes((high, low)) + indices.to_bytes(6, "little"))
            blocks.extend(struct.pack("<HHI", 65535, 65535, 0))
    return bytes(blocks)


def write_blp(target, alpha, size):
    sizes, offsets, levels = [], [], []
    first_data = 20 + 16 * 4 * 2 + 256 * 4
    original_size, offset = size, first_data
    while True:
        level = compress(alpha, size)
        offsets.append(offset)
        sizes.append(len(level))
        levels.append(level)
        if size == 1:
            break
        offset += len(level)
        stride = size
        size //= 2
        alpha = bytes(
            (alpha[i] + alpha[i + 1] + alpha[i + stride] + alpha[i + stride + 1] + 2) // 4
            for y in range(size)
            for i in range(y * stride * 2, y * stride * 2 + stride, 2)
        )
    header = b"BLP2" + struct.pack("<I4BII", 1, 2, 8, 7, 1, original_size, original_size)
    for values in (offsets, sizes):
        header += struct.pack("<16I", *(values + [0] * (16 - len(values))))
    unused_palette = bytes(256 * 4)
    assert len(header + unused_palette) == first_data
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(header + unused_palette + b"".join(levels))


def wedge(x, y, size, count):
    dx, dy = x + .5 - size / 2, size / 2 - y - .5
    distance = hypot(dx, dy)
    margin = pi / count - abs(atan2(dx, dy))
    coverage = min(1, max(0, distance * sin(margin) - .25))
    return round(opacity(x, y, size) * coverage)


def swipe_atlas():
    # 63 angular steps plus the full dark icon. Fill recedes clockwise.
    tile, size = 32, 256
    pixels = bytearray(size * size)
    for phase in range(64):
        x_offset, y_offset = (phase % 8) * tile, (phase // 8) * tile
        for y in range(tile):
            for x in range(tile):
                dx, dy = x + .5 - tile / 2, tile / 2 - y - .5
                turn = atan2(dx, dy) / (2 * pi) % 1
                distance = (turn - phase / 64) * 2 * pi * hypot(dx, dy)
                a = 1 if phase == 0 else min(1, max(0, distance + .5))
                pixels[(y_offset + y) * size + x_offset + x] = round(255 * a)
    return pixels


def build():
    alpha = bytes(opacity(x, y, SIZE) for y in range(SIZE) for x in range(SIZE))
    write_blp(TARGET, alpha, SIZE)
    size = 256
    for count in range(2, 13):
        alpha = bytes(wedge(x, y, size, count) for y in range(size) for x in range(size))
        write_blp(TARGET.with_name(f"Annulus{count}.blp"), alpha, size)
    write_blp(TARGET.parent.parent / "NameplateSwipe.blp", swipe_atlas(), 256)


build()
