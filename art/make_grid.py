"""Build the north-up instrument grid and its transparent close-threat ring."""
import math
from pathlib import Path
from PIL import Image, ImageDraw

dest = Path(__file__).resolve().parents[1] / 'Contents/mods/SuQingWristRadar/42/media/ui/SuQingWristRadar'
scale = 4
size = 188
center = size * scale / 2
radius = (size / 2 - 1) * scale

def circle(draw, fraction, color, width, fill=None):
    r = radius * fraction
    draw.ellipse((center-r, center-r, center+r, center+r),
                 fill=fill, outline=color, width=round(scale*width))

grid = Image.new('RGBA', (size*scale, size*scale))
d = ImageDraw.Draw(grid)
circle(d, 1, '#526f65', 1, '#122020')
for f in (.25, .5):
    circle(d, f, '#324b45', .8)
d.line((center-radius,center,center+radius,center), fill='#314c46',width=3)
d.line((center,center-radius+15*scale,center,center+radius), fill='#314c46',width=3)
for n in range(48):
    angle = n*math.pi/24
    x,y = math.sin(angle), -math.cos(angle)
    length = 6 if n%12==0 else 4 if n%4==0 else 2.4
    inside = radius - length*scale
    d.line((center+x*inside, center+y*inside, center+x*radius, center+y*radius),
           fill='#749083' if n%4==0 else '#3b514a',width=3)
grid.resize((size,size), Image.Resampling.LANCZOS).save(dest/'RangeGrid.png')
ring = Image.new('RGBA',grid.size)
circle(ImageDraw.Draw(ring), 1, 'white', 2.5)
ring.resize((size,size),Image.Resampling.LANCZOS).save(dest/'AlertRing.png')
