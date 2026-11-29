"""Generate launcher resources from the selected logo. Requires Pillow."""
from pathlib import Path
from math import hypot
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BRANDING = ROOT / 'assets/branding'
RES = ROOT / 'android/app/src/main/res'
source = Image.open(BRANDING / 'partove-ghanoun-logo.png').convert('RGB')
background = source.getpixel((0, 0))
mark = source.convert('RGBA')
pixels = mark.load()
for y in range(mark.height):
    for x in range(mark.width):
        r, g, b, _ = pixels[x, y]
        distance = max(abs(r - background[0]), abs(g - background[1]), abs(b - background[2]))
        alpha = round(max(0, min(1, (distance - 22) / 34)) * 255)
        pixels[x, y] = (r, g, b, alpha)
mark = mark.crop(mark.getbbox())
mark.save(BRANDING / 'brand-mark.png', optimize=True)
# Keep every visible pixel inside the adaptive icon's central 62dp circle.
cx, cy = mark.width / 2, mark.height / 2
radius = max(hypot(x-cx, y-cy) for y in range(mark.height)
             for x in range(mark.width) if mark.getpixel((x,y))[3] > 10)
factor = (432 * 31 / 108) / radius
small = mark.resize((round(mark.width*factor), round(mark.height*factor)), Image.Resampling.LANCZOS)
foreground = Image.new('RGBA', (432,432))
foreground.alpha_composite(small, ((432-small.width)//2,(432-small.height)//2))
folder = RES / 'drawable-nodpi'
folder.mkdir(parents=True, exist_ok=True)
foreground.save(folder/'ic_launcher_foreground.png', optimize=True)
monochrome = Image.new('RGBA', foreground.size, (255,255,255,0))
monochrome.putalpha(foreground.getchannel('A'))
monochrome.save(folder/'ic_launcher_monochrome.png', optimize=True)
for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    canvas=Image.new('RGBA',(size,size),(255,250,238,255))
    emblem=mark.copy();emblem.thumbnail((round(size*.8),round(size*.8)),Image.Resampling.LANCZOS)
    canvas.alpha_composite(emblem,((size-emblem.width)//2,(size-emblem.height)//2))
    directory=RES/f'mipmap-{density}';directory.mkdir(parents=True,exist_ok=True)
    canvas.convert('RGB').save(directory/'ic_launcher.png',optimize=True)
print('Generated launcher icons, transparent brand mark and themed monochrome icon.')
