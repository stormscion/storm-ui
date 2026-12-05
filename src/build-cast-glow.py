"""Small cross-bar glow with no bright vertical spike; original-client TGA."""
from pathlib import Path
import struct,math
root=Path(__file__).resolve().parent
target=globals().get('STAGE_ROOT',root/'staging-companion')/'EpochModsStormscion/Media/CPA/CastGlow.tga'
target.parent.mkdir(parents=True,exist_ok=True)
w,h=64,32
data=bytearray()
for y in range(h):
    along=math.exp(-(((y+.5)/h-.5)/.22)**2)
    for x in range(w):
        edge=min(1,(x+.5)/4,(w-x-.5)/4)
        edge=edge*edge*(3-2*edge)
        data.extend((255,255,255,round(255*along*edge)))
target.write_bytes(struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,w,h,32,0x28)+data)
