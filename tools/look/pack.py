"""Full-size maps (photo_materials.py, as PNG) to what the game ships: 2K webp for desktop, 1K for phones. Pillow.
python3 tools/look/pack.py <folder of PNGs> [src/world/look/maps]
"""
import glob
import os
import sys
from PIL import Image

OUT = sys.argv[2] if len(sys.argv) > 2 else "src/world/look/maps"
os.makedirs(OUT + "/phone", exist_ok=True)
for path in sorted(glob.glob(sys.argv[1] + "/*_[an].png")):
    name = os.path.basename(path)[:-4]
    full = Image.open(path)
    # Grain is all fine detail, so timber ships at half size.
    if name.startswith("timber"):
        full = Image.merge("RGBA", [c.resize((full.width // 2,) * 2, Image.BOX) for c in full.split()])
    how = dict(quality=80 if name.endswith("_a") else 86, alpha_quality=60, method=4, exact=True)
    full.save(f"{OUT}/{name}.webp", **how)
    # One channel at a time: a joint resize would weight colour by alpha, and alpha is data here.
    half = Image.merge("RGBA", [c.resize((full.width // 2,) * 2, Image.BOX) for c in full.split()])
    half.save(f"{OUT}/phone/{name}.webp", **how)
