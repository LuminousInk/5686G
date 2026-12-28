"""Verify the actual 720p HUD composition of the reconciled source."""
from pathlib import Path
import sys
from PIL import Image


# Hud.update_info at 1280x720: unit=1, edge=52, w=256, y=607.
# HudArt.bracket: rule=y+34; ticks are 86% of width at rule-17.
# Reticle has four separate 7x2 strokes around the center, not a center dot.
TEXT = {
    "HP": (60, 601, 151, 622),
    "caps": (230, 601, 304, 622),
    "AP": (1148, 601, 1220, 622),
    "weapon": (1150, 581, 1224, 602),
    "ammo": (1090, 649, 1220, 678),
}
TICK_START = (57.0, 1228.0 - 5.0 - 256.0 * .86)
TICK_LENGTH = 256.0 * .86
TICK_COUNT = round(TICK_LENGTH / 6.0)
TICK_STEP = TICK_LENGTH / TICK_COUNT


def hud_checks(image):
    if image.size != (1280, 720):
        raise ValueError("HUD fixture requires exact 1280x720 captures")
    pixels = image.load()

    def ink(x, y):
        r, g, b = pixels[x, y]
        # Same original amber predicate, without widened color tolerances.
        return r > 243 and 170 < g < 194 and 54 < b < 78

    def amber(rect):
        x0, y0, x1, y1 = rect
        return sum(ink(x, y) for y in range(y0, y1) for x in range(x0, x1))

    checks = {name: amber(rect) >= 25 for name, rect in TEXT.items()}
    for prefix, start, rule in zip(("HP", "AP"), TICK_START, ((52, 308), (972, 1228))):
        cores = [round(start + (i + .48) * TICK_STEP) for i in range(TICK_COUNT)]
        # Full fresh player has all 37 ticks; independently require every tick
        # core near its source position, not a large amber blob elsewhere.
        checks[prefix + " ticks"] = all(amber((x - 1, 633, x + 2, 639)) >= 2 for x in cores)
        for y in (640, 641, 644, 645):
            checks[f"{prefix} rule {y}"] = amber((rule[0], y, rule[1], y + 1)) >= 150

    checks["compass pointer"] = amber((172, 646, 186, 654)) >= 25
    checks["compass left"] = amber((58, 658, 176, 674)) >= 100
    checks["compass right"] = amber((176, 658, 302, 674)) >= 100

    def stroke(seq):
        longest = run = 0
        for solid in seq:
            run = run + 1 if solid else 0
            longest = max(longest, run)
        return longest >= 6

    # The two-pixel-wide strokes must each have six contiguous pixels of the
    # seven drawn by HudArt. Gap spread can move the stroke within its corridor.
    checks["reticle left"] = stroke(ink(x, 359) and ink(x, 360) for x in range(616, 634))
    checks["reticle right"] = stroke(ink(x, 359) and ink(x, 360) for x in range(646, 664))
    checks["reticle top"] = stroke(ink(639, y) and ink(640, y) for y in range(336, 354))
    checks["reticle bottom"] = stroke(ink(639, y) and ink(640, y) for y in range(366, 384))
    return checks


def check_hud(image, frame):
    failed = [name for name, good in hud_checks(image).items() if not good]
    if failed:
        raise ValueError(f"Missing HUD elements {', '.join(failed)} in {frame}")


frames = list(Path(sys.argv[1]).glob("*_gi_*.png"))
if len(frames) != 8:
    raise ValueError("Incomplete paired HUD captures")
for frame in frames:
    with Image.open(frame) as raw:
        check_hud(raw.convert("RGB"), frame)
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
