"""Generate original status bar, HUD, and profession textures."""
from pathlib import Path
from math import hypot
import struct


ROOT = Path(__file__).resolve().parent
STAGE = globals().get("STAGE_ROOT", ROOT / "staging-public")
MEDIA = STAGE / "EpochModsStormscion" / "Media"


def smooth(position):
    return .93 + .07 * (1 - position)


def soft_fade(position):
    return 1 - .31 * position**1.7


def gloss(position):
    if position < .4:
        return 1 - .19 * position
    return .78 + .17 * (1 - (position - .4) / .6)


def write_color_texture(relative, width, height, sample):
    target = MEDIA / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    pixels = bytearray()
    for row in range(height):
        for column in range(width):
            red, green, blue, alpha = sample((column + .5) / width, (row + .5) / height)
            pixels.extend((blue, green, red, alpha))
    target.write_bytes(header + pixels)


def write_texture(relative, width, height, sample):
    def monochrome(x, y):
        gray, opacity = sample(x, y)
        shade = round(255 * gray)
        return shade, shade, shade, round(255 * opacity)

    write_color_texture(relative, width, height, monochrome)


def coverage(edge):
    return max(0, min(1, .5 + edge * 64))


def disk(x, y):
    radius = hypot(x - .5, y - .5)
    return 1, coverage(.48 - radius)


def portrait_halo(x, y):
    d = abs(hypot(x - .5, y - .5) - .438)
    return 1, max(0, 1 - d / .062) ** 2


def portrait_spark(x, y):
    u, v = abs(x - .5) * 2, abs(y - .5) * 2
    core = max(0, 1 - hypot(u, v)) ** 4
    rays = max(0, 1 - max(u, v)) ** 2 * max(0, 1 - 9 * min(u, v))
    return 1, min(1, core + rays)


def portrait_edge(x, y):
    # Opaque at every viewport edge, with a smooth circular transition.
    t = min(1, max(0, (hypot(x - .5, y - .5) - .40) / .08))
    return 0, t * t * (3 - 2 * t)


def ring(x, y):
    radius = hypot(x - .5, y - .5)
    return 1, coverage(min(radius - .41, .48 - radius))


def profession_panel(x, y):
    # The two native frame regions show this 714-pixel panel from column 256.
    column, row = int(x * 1024) - 256, int(y * 512)
    edge = min(column, 713 - column, row, 511 - row)
    if edge < 0:
        return 0, 0, 0, 0
    if edge < 2:
        return 12, 12, 13, 255
    if edge < 4:
        return 76, 69, 57, 255
    if edge < 7 or 65 <= row <= 67:
        return 39, 36, 31, 255
    shade = 26 + int(12 * (1 - row / 68)) if row < 68 else 22 + int(4 * y)
    grain = (column * 17 + row * 31 + column * row * 3) % 5 - 2
    return shade + grain + 2, shade + grain, shade + grain - 2, 255


def profession_paper(x, y):
    edge = min(x, 1 - x, y, 1 - y)
    grain = (int(x * 512) * 13 + int(y * 512) * 23 + int(x * y * 1024)) % 7 - 3
    shade = round(21 * min(1, edge * 12)) + grain
    if edge < .007:
        return 91, 70, 46, 255
    return 170 + shade, 143 + shade, 101 + shade, 255


if globals().get("PORTABLE_BUILD", True):
    for name, profile in (("Smooth.tga", smooth), ("SoftFade.tga", soft_fade), ("Gloss.tga", gloss)):
        write_texture(f"UnitFrames/{name}", 32, 32, lambda _, y: (profile(y), 1))
    write_texture("CPA/Circle.tga", 64, 64, disk)
    write_texture("CPA/Ring.tga", 64, 64, ring)
    write_texture("CPA/DebuffGradient.tga", 64, 8, lambda x, _: (1, 1 - x))
    write_texture("ResourceHUD/TimerLine.tga", 64, 8, lambda _, y: (1, 1 - abs(2 * y - 1) ** 4))
write_texture("CPA/PortraitSpark.tga", 32, 32, portrait_spark)
write_texture("CPA/PortraitHalo.tga", 128, 128, portrait_halo)
write_texture("CPA/PortraitEdge.tga", 128, 128, portrait_edge)
write_color_texture("Professions/Panel.tga", 1024, 512, profession_panel)
write_color_texture("Professions/Parchment.tga", 256, 256, profession_paper)
