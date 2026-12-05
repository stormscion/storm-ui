"""Generate original bordered class-pin atlases for the 3.3.5 minimap renderer."""

from pathlib import Path

from PIL import Image, ImageDraw


# The client's PartyRaidBlips atlas uses eight 32-pixel cells per row.
# The bottom two rows supply the alternate hollow marker.
COLORS = (
    "#c79c6e", "#f58cba", "#abd473", "#fff569", "#f4f4f8", "#c41f3b", "#207ce0", "#69ccf0",
    "#9482c9", "#f4f4f8", "#ff7d0a", "#f4f4f8", "#f4f4f8", "#f4f4f8", "#f4f4f8", "#f4f4f8",
)
SCALES = (60, 80, 100, 120, 140)


def glyph(draw, index, center, diameter):
    factor = diameter * .039
    ink = "#fff9e9"

    def point(x, y):
        return center + x * factor, center + y * factor

    def line(*coords, width=2):
        draw.line([point(x, y) for x, y in coords], fill=ink,
                  width=max(2, round(width * factor)), joint="curve")

    def polygon(*coords):
        draw.polygon([point(x, y) for x, y in coords], fill=ink)

    def oval(left, top, right, bottom, fill=ink):
        draw.ellipse((*point(left, top), *point(right, bottom)), fill=fill)

    if index == 0:  # Warrior sword
        polygon((-4, 3), (2, -5), (6, -6), (5, -2), (-2, 5))
        line((-6, 1), (-1, 6))
        line((-4, 3), (-6, 6))
    elif index == 1:  # Paladin hammer
        polygon((-5, -6), (5, -6), (5, -2), (-5, -2))
        line((0, -2), (0, 6), width=3)
    elif index == 2:  # Hunter bow and arrow
        line((-5, -6), (-1, -4), (2, 0), (-1, 4), (-5, 6))
        line((-5, -6), (-5, 6), width=1.4)
        line((-5, 0), (6, 0), (3, -3), width=1.6)
        line((6, 0), (3, 3), width=1.6)
    elif index == 3:  # Rogue dagger
        polygon((-2, 2), (-1, -2), (6, -6), (2, 1))
        line((-5, 0), (0, 5))
        line((-3, 3), (-6, 6))
    elif index == 4:  # Priest cross
        line((0, -6), (0, 6), width=3)
        line((-5, -1), (5, -1), width=3)
    elif index == 5:  # Death knight skull
        oval(-6, -6, 6, 4)
        polygon((-4, 1), (4, 1), (4, 6), (-4, 6))
        oval(-4, -2, -1, 1, "#40121a")
        oval(1, -2, 4, 1, "#40121a")
    elif index == 6:  # Shaman lightning
        polygon((1, -7), (-5, 1), (-1, 1), (-3, 7), (6, -2), (1, -2))
    elif index == 7:  # Mage frost
        for x, y in ((0, 6), (5, 3), (5, -3)):
            line((-x, -y), (x, y), width=1.7)
        line((-2, -4), (0, -2), (2, -4), width=1.2)
        line((-2, 4), (0, 2), (2, 4), width=1.2)
    elif index == 8:  # Warlock flame
        polygon((1, -7), (5, -2), (6, 2), (3, 6), (-3, 6), (-6, 2), (-4, -3), (-2, 0))
        oval(-2, 1, 2, 5, "#3c2455")
    elif index == 10:  # Druid paw
        oval(-3, 0, 3, 6)
        for x, y in ((-5, -2), (-2, -6), (2, -6), (5, -2)):
            oval(x-1.6, y-1.6, x+1.6, y+1.6)
    else:
        oval(-2, -2, 2, 2)


def cell(index, use_icon, hollow, scale):
    resolution = 4
    cell_size = 32
    size = cell_size * resolution
    canvas = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(canvas)
    center = size / 2 - .5
    diameter = 21 * scale / 100 * resolution
    color = COLORS[index]

    def circle(inset, fill):
        radius = diameter / 2 - inset * resolution
        draw.ellipse((center-radius, center-radius, center+radius, center+radius), fill=fill)

    circle(0, "#171811")
    circle(diameter / resolution * .075, color)
    if use_icon or hollow:
        circle(diameter / resolution * .16, "#282a2d")
    if use_icon:
        glyph(draw, index, center, diameter)
    if hollow and not use_icon:
        circle(diameter / resolution * .24, "#101113")
    return canvas.resize((cell_size, cell_size), Image.Resampling.LANCZOS)


def build():
    out = Path(__file__).resolve().parent / "map-group-pin-media"
    out.mkdir(exist_ok=True)
    for mode in ("Colors", "Icons"):
        for scale in SCALES:
            atlas = Image.new("RGBA", (256, 128))
            for row in range(4):
                for column in range(8):
                    index = row % 2 * 8 + column
                    atlas.paste(cell(index, mode == "Icons", row >= 2, scale), (column * 32, row * 32))
            atlas.save(out / f"{mode}{scale}.tga")


if __name__ == "__main__":
    build()

