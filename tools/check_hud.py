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


# Preserve the historical yard comparison, dimensions, crop, and tolerance.
# The two reviewed Shed9 public-fallback views may also have a separate,
# immutable, exact-current-source reference; never overwrite the old yard.
from hashlib import sha256
from PIL import ImageChops, ImageStat
import json
import evidence

LIMIT = 8.0
CROP = (0, 60, 1280, 610)
REVIEW_INPUT = "540866be2479a768ffd1cf4fdc5251081d1e52f0be289507410fe002eac87856"
CANDIDATE_INPUT = "668148f1d0d7798a815c29d1bfb971ffff87cb8bfc7d572d33f13f8c77523869"
SHED9 = {"04_shed9_west_yard_gi_off.png", "04_shed9_west_yard_gi_on.png"}
REFERENCE_MANIFEST = Path(__file__).resolve().parent / "yard_current_reference.json"
REFERENCE_FOLDER = Path("artifacts/yard_current/0508be97")


def frame_hash(path):
    return sha256(path.read_bytes()).hexdigest()


def compare_image(path, reference):
    if path.resolve() == reference.resolve():
        raise ValueError("A capture cannot be its own reference")
    with Image.open(path) as actual, Image.open(reference) as baseline:
        if actual.format != "PNG" or baseline.format != "PNG" or actual.size != (1280, 720) or baseline.size != (1280, 720):
            raise ValueError("Bad environment comparison dimensions or format")
        difference = ImageChops.difference(actual.convert("RGB").crop(CROP), baseline.convert("RGB").crop(CROP))
        return sum(ImageStat.Stat(difference).mean) / 3


# Always calculate and report all eight original historical deltas first.
historical = {}
for frame in sorted(frames):
    delta = compare_image(frame, Path("artifacts/yard") / frame.name)
    historical[frame.name] = delta
    print(f"{frame.name} historic mean absolute environment delta {delta:.3f}/255 (limit {LIMIT:g}; {'PASS' if delta <= LIMIT else 'DRIFT'})")

# A changed input has no approval under the previous source's reference;
# the original historical limit automatically remains in force.
review = None
current_input = evidence.inputs()
if current_input in {REVIEW_INPUT, CANDIDATE_INPUT} and REFERENCE_MANIFEST.is_file():
    review = json.loads(REFERENCE_MANIFEST.read_text())
    if (review.get("render_inputs_sha256") != REVIEW_INPUT
            or review.get("source_commit") != "0508be97326047c93b5d9e204229f8f3b0b66b14"
            or review.get("source_tree") != "6d42a0f2e01f246aa1bff5d205af131b67c7f1be"
            or review.get("reference_run") != 52684578126
            or review.get("reference_job") != 163046530657
            or review.get("reference_artifact") != 18213748505
            or review.get("review_status") != "APPROVED_INTENTIONAL_ART"
            or not review.get("acceptance_reason")
            or not review.get("reviewer")
            or set(review.get("frames", {})) != SHED9):
        raise ValueError("Unrecognized prior-source reference manifest")
    if current_input != REVIEW_INPUT:
        prior = review.get("candidate_review", {})
        if (prior.get("runtime_input_sha256") != CANDIDATE_INPUT
                or prior.get("reference_input_sha256") != REVIEW_INPUT
                or prior.get("reference_accepted_canonical_commit") != "3ae49e28110a835538f2386f5f2a1633f7ca3a59"
                or prior.get("review_status") != "APPROVED_PRIOR_SCENE_REFERENCE_FOR_NON_LAYOUT_CHANGE"
                or not isinstance(prior.get("reviewed_runtime_paths"), list)
                or not prior.get("reviewed_runtime_paths")
                or not prior.get("reviewer")
                or not prior.get("acceptance_reason")):
            raise ValueError("New runtime input has no explicit prior-scene reference approval")

failed = []
for frame in sorted(frames):
    if review is None or frame.name not in SHED9:
        if historical[frame.name] > LIMIT:
            failed.append(frame.name + " historical comparison")
        continue
    record = review["frames"][frame.name]
    archived = Path("artifacts/yard") / frame.name
    current_reference = REFERENCE_FOLDER / frame.name
    if frame_hash(archived) != record["historical_sha256"] or frame_hash(current_reference) != record["reference_sha256"]:
        raise ValueError("Current-source reference identity mismatch: " + frame.name)
    # Reference bytes arose in the earlier reviewed Q run and are never overwritten.
    # The new candidate capture is independent and must meet the same threshold.
    # New runtimes use this only after separate explicit non-layout reference review.
    delta = compare_image(frame, current_reference)
    reference_kind = "current-source" if current_input == REVIEW_INPUT else "approved prior-scene"
    print(f"{frame.name} independent {reference_kind} mean absolute environment delta {delta:.3f}/255 (limit {LIMIT:g}; {'PASS' if delta <= LIMIT else 'DRIFT'})")
    if delta > LIMIT:
        failed.append(frame.name + " reviewed reference comparison")
if failed:
    raise ValueError("Review lighting drift in " + ", ".join(failed))
