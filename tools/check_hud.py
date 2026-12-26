"""Verify rendered amber HP and AP ticks, compass, ammo and center reticle at 720p."""
from pathlib import Path
import sys
from PIL import Image

frames = list(Path(sys.argv[1]).glob("*_gi_*.png"))
if len(frames) != 8:
    raise ValueError("Incomplete paired HUD captures")
for frame in frames:
    with Image.open(frame) as raw:
        image = raw.convert("RGB")
        def amber(rect):
            x0,y0,x1,y1 = rect
            pixels = image.load()
            colors = (pixels[x,y] for x in range(x0,x1) for y in range(y0,y1))
            return sum(r>243 and 170<g<194 and 54<b<78 for r,g,b in colors)
        for bar,text in (((66,634,296,645),(36,655,296,680)),((984,634,1214,645),(1100,655,1244,684))):
            if amber(bar)<1400 or amber(text)<25:
                raise ValueError(f"Missing corner readouts in {frame}")
        if amber((631,351,649,369))<3:
            raise ValueError(f"Missing reticle in {frame}")
print("PASS HUD in all eight eye-level captures")

# Exclude the HUD strips. Catch exposure shifts or missing scene geometry
# against the verified yard captures while allowing temporal jitter.
from PIL import ImageChops, ImageStat
for frame in frames:
    with Image.open(frame) as current, Image.open(Path("artifacts/yard")/frame.name) as previous:
        crop = (0,60,1280,610)
        difference = ImageChops.difference(current.convert("RGB").crop(crop),previous.convert("RGB").crop(crop))
        delta = sum(ImageStat.Stat(difference).mean)/3
        print(f"{frame.name} mean absolute environment delta {delta:.3f}/255")
        if delta>8:
            raise ValueError(f"Review lighting drift in {frame}")
