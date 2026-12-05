"""Build Storm UI's shield engine and original procedurally drawn segment masks."""
from pathlib import Path
import math
import runpy
import shutil
import struct


ROOT = Path(__file__).resolve().parent
STYLES = ("Rounded", "Chevron", "Curved")


def inside(style, x, y):
    # Normalized design coordinates are independent of the destination aspect ratio.
    if style == "Rounded":
        return (max(0, abs(x) - .73) / .19) ** 2 + (y / .74) ** 2 <= 1
    if style == "Chevron":
        return abs(x) <= .92 and abs(y - .28 * abs(x)) <= .59 - .10 * abs(x) ** 4
    return abs(x) <= .91 and abs(y + .25 * (1 - x * x)) <= .60 - .055 * abs(x) ** 4


def segment(style, width, height, horizontal):
    # Supersample directly at each resolution, including the one-pixel masks
    # used at small interface scales.
    steps = 16 if min(width, height) <= 4 else 4
    pixels = bytearray()
    for row in range(height):
        for column in range(width):
            hits = 0
            for dy in range(steps):
                y = 2 * (row + (dy + .5) / steps) / height - 1
                for dx in range(steps):
                    x = 2 * (column + (dx + .5) / steps) / width - 1
                    u, v = (y, -x) if horizontal else (x, y)
                    hits += inside(style, u, v)
            pixels.extend((255, 255, 255, round(255 * hits / (steps * steps))))
    return pixels


def write_tga(path, width, height, pixels):
    path.parent.mkdir(parents=True, exist_ok=True)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + pixels)


def build(stage_root):
    stage_root = Path(stage_root)
    runpy.run_path(str(ROOT / "build-shield-host.py"))["write_host"](stage_root)
    optional = stage_root / "StormUIShieldRuntime"
    optional.mkdir(parents=True, exist_ok=True)
    (optional / f"{optional.name}.toc").write_text(
        "## Interface: 30300\n## Title: Storm UI - Shield Runtime\n"
        "## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nEngine.lua\n", encoding="utf-8"
    )
    shutil.copyfile(ROOT / "storm-shield-engine.lua", optional / "Engine.lua")
    media = stage_root / "EpochModsStormscion" / "Media" / "Shield"
    for style in STYLES:
        for horizontal in (False, True):
            orientation = "Horizontal" if horizontal else ""
            name = f"Segment{style if style != 'Rounded' else ''}{orientation}.tga"
            location = media / ("Textures" if name != "Segment.tga" else "") / name
            width, height = (32, 128) if horizontal else (128, 32)
            write_tga(location, width, height, segment(style, width, height, horizontal))
            for extent in (1, 2, 4, 8, 16, 32):
                width, height = extent, max(1, extent // 2)
                if horizontal:
                    width, height = height, width
                location = media / "Textures" / "Scaled" / f"Segment{style}{orientation}{extent}.tga"
                write_tga(location, width, height, segment(style, width, height, horizontal))
    line = bytearray()
    for row in range(8):
        alpha = round(255 * math.sin(math.pi * (row + .5) / 8))
        for column in range(64):
            line.extend((255, 255, 255, alpha if 0 < column < 63 else 0))
    write_tga(media / "Textures" / "WeakenedSoulLine.tga", 64, 8, line)


if __name__ != "<run_path>" or "STAGE_ROOT" in globals():
    build(globals().get("STAGE_ROOT", ROOT / "staging-companion"))
