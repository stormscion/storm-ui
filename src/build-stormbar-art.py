"""Generate small bevelled StormBar end pieces as uncompressed 32-bit TGA."""
from pathlib import Path
import math
import struct

dest = Path(STAGE_ROOT) / "EpochModsStormscion/Media/StormBar"
dest.mkdir(parents=True, exist_ok=True)
# A relief mask, a winged bird and an engraved steel chevron. Coordinates in 64x64.
pieces = {
    "stone": [
        (0, [(3,9),(17,13),(32,3),(47,13),(61,9),(55,33),(42,52),(32,60),(22,52),(9,33)]),
        (1, [(9,15),(24,20),(32,10),(40,20),(55,15),(46,40),(32,54),(18,40)]),
        (2, [(8,12),(28,21),(30,27),(13,22)]),
        (2, [(56,12),(36,21),(34,27),(51,22)]),
        (3, [(15,25),(27,29),(24,32),(19,31)]),
        (3, [(49,25),(37,29),(40,32),(45,31)]),
        (0, [(32,12),(38,36),(32,42),(26,36)]),
        (2, [(19,35),(31,45),(45,35),(41,44),(32,52),(23,44)])],
    "steel": [
        (0, [(3,5),(31,15),(61,5),(44,28),(32,61),(20,28)]),
        (2, [(6,8),(32,19),(58,8),(36,30),(32,53),(28,30)]),
        (1, [(13,13),(32,21),(51,13),(32,33)]),
        (3, [(32,14),(39,23),(32,33),(25,23)])],
    "gryphon": [
        (0, [(2,5),(29,18),(36,11),(49,15),(50,22),(61,26),(58,36),(53,31),(44,32),(35,50),(16,59),(21,41),(9,29)]),
        (2, [(4,8),(31,22),(24,25),(9,18)]),
        (2, [(9,21),(25,28),(23,32),(14,29)]),
        (2, [(15,32),(23,35),(22,39)]),
        (1, [(17,55),(31,24),(25,14),(39,16),(47,19),(49,28),(39,33),(29,47)]),
        (2, [(28,18),(44,20),(49,25),(38,23)]),
        (3, [(39,24),(46,25),(42,28)]),
        (2, [(48,23),(59,28),(58,34),(54,29),(43,32)]),
        (2, [(25,48),(35,30),(39,31),(32,42)])],
}
palette = [(70,78,91),(144,154,162),(206,162,84),(255,215,91)]

def generate(name, layers):
    size = 128
    grid = [[-1]*size for _ in range(size)]
    for tone, points in layers:
        for iy, row in enumerate(grid):
            y = (iy+.5)/2
            xs = sorted(a+(y-b)*(c-a)/(d-b) for (a,b),(c,d) in zip(points,points[1:]+points[:1])
                        if (b <= y < d) or (d <= y < b))
            for l,r in zip(xs[::2],xs[1::2]):
                for x in range(round(2*l),round(2*r)):
                    row[x] = tone
    data = bytearray()
    for y,row in enumerate(grid):
        for x,tone in enumerate(row):
            if tone == -1:
                data.extend(bytes(4))
                continue
            edge = (grid[y-1][x]!=tone or row[x-1]!=tone) - (grid[y+1][x]!=tone or row[x+1]!=tone)
            light = .76 + .24*math.cos((x+y*.6)/14) + .13*math.cos(y/8) + .47*edge
            data.extend(min(255,max(0,round(c*light))) for c in reversed(palette[tone]))
            data.append(255)
    header = struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,size,size,32,0x28)
    (dest/(name+'.tga')).write_bytes(header+data)

for name, layers in pieces.items():
    generate(name,layers)

# Periodic vine with lanceolate leaves, a recessed vein and a bevel lit from above.
# Keep the relief translucent so labels remain legible at Compact size.
def relief(x, y):
    stem = 32 + 6 * math.sin(x * math.tau / 128)
    height = max(0, 1 - abs(y-stem)/2)
    for side in (-1, 1):
        u = (x + side*8) % 32
        origin = x-u
        root = 32 + 6 * math.sin(origin * math.tau / 128)
        t = u / 32
        v = side*(y-root) - 19*t - 3*math.sin(t*math.pi)
        half = 6 * math.sin(t*math.pi)
        height = max(height, min(1, (half-abs(v))*.35) - .42*max(0, 1-abs(v)))
    return height

def laurel():
    w, h = 256, 64
    data = bytearray(struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,w,h,32,0x28))
    for y in range(h):
        for x in range(w):
            z = relief(x,y)
            slope = relief(x+1,y+1)-relief(x-1,y-1)
            brightness = min(1,max(0,.30*z+.75*slope))
            alpha = min(1,.46*z+.6*abs(slope))
            data.extend((int(24+114*brightness),int(30+166*brightness),
                         int(36+195*brightness),int(255*alpha)))
    (dest/'laurel.tga').write_bytes(data)

laurel()
