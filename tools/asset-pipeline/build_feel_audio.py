"""Cut the body, gun-tail, casing, prop and place recordings, then list them in content/audio/library.json.

python build_feel_audio.py SOURCES   (one unpacked folder per work, see WORKS). Needs numpy and ffmpeg.
Writes src/archive/feel/*.ogg, which stays outside the repository like the other recordings."""
import json, re, subprocess, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "src/archive/feel"
RATE = 44100
SRC = Path(sys.argv[1])
OGA = "https://opengameart.org/content/"
WORKS = {
    "owl": ("Sound Effects Pack", "OwlishMedia", "CC0 1.0", OGA + "sound-effects-pack"),
    "gun": ("Gunshots", "kurt", "CC0 1.0", OGA + "gunshots"),
    "leather": ("Footsteps, leather, cloth, armor", "HaelDB", "CC0 1.0", OGA + "footsteps-leather-cloth-armor"),
    "crow": ("Crow", "fvcalderan", "CC0 1.0", OGA + "crow"),
    "dog": ("Dog barking (mono)", "HaelDB", "CC0 1.0", OGA + "dog-barking-mono"),
    "wind": ("Windy Ambient Noise", "Some Weirdo", "CC0 1.0", OGA + "windy-ambient-noise"),
    "foley": ("Real Foley SFX: 20 Recorded Sounds", "DailySounds", "CC-BY 4.0", OGA + "real-foley-sfx-20-recorded-sounds"),
    "red": ('Red Eclipse sounds', 'Quinton "quin" Reeves and the Red Eclipse team', "CC-BY-SA 3.0", OGA + "red-eclipse-sounds"),
    "rub1": ("100 CC0 metal and wood SFX", "rubberduck", "CC0 1.0", OGA + "100-cc0-metal-and-wood-sfx"),
    "rub2": ("100 CC0 SFX #2", "rubberduck", "CC0 1.0", OGA + "100-cc0-sfx-2"),
    "steps": ("Footsteps on different surfaces", "congusbongus, from recordings by swuing, Eelke and Ali_6868", "CC-BY 3.0", OGA + "footsteps-on-different-surfaces"),
    "sand": ("Fantozzi's Footsteps (Grass/Sand & Stone)", "Fantozzi", "CC0 1.0", OGA + "fantozzis-footsteps-grasssand-stone"),
}
dice = np.random.default_rng(6)
made, used = {}, {}


def load(path, at=0.0, length=None):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    return x[int(at * RATE):None if length is None else int((at + length) * RATE)].copy()


def band(x, low=0.0, high=20000.0, order=4):
    f = np.fft.rfftfreq(len(x) * 2, 1 / RATE)
    keep = 1 / np.sqrt(1 + (f / high) ** (2 * order))
    if low:
        keep *= 1 / np.sqrt(1 + (low / np.maximum(f, .1)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x, len(x) * 2) * keep)[:len(x)]


def pitch(x, by):
    return np.interp(np.arange(0, len(x) - 1, by), np.arange(len(x)), x)


def glide(x, start, stop):
    walk = np.cumsum(np.geomspace(start, stop, int(len(x) / min(start, stop))))
    return np.interp(walk[walk < len(x) - 1], np.arange(len(x)), x)


def fade(x, up=.002, down=.03):
    a, b = int(up * RATE), min(len(x) // 2, int(down * RATE))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def trim(x, floor=.02):
    loud = np.flatnonzero(abs(x) > abs(x).max() * floor)
    return x[max(0, loud[0] - 60):loud[-1] + 1]


def level(x, peak=.7, rms=None):
    x = x / (abs(x).max() + 1e-9)
    if rms:
        x = np.tanh(x * rms / (np.sqrt((x ** 2).mean()) + 1e-9))
        x = x / (abs(x).max() + 1e-9)
    return x * peak


def mix(*parts):
    y = np.zeros(max(int(at * RATE) + len(x) for x, at, _ in parts))
    for x, at, gain in parts:
        i = int(at * RATE)
        y[i:i + len(x)] += x / (abs(x).max() + 1e-9) * gain
    return y


def room(x, gaps, decay, dark, seconds):
    """Walls answering a shot: a few plain echoes, then a wash of them."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    wall = dice.normal(0, 1, n) * np.exp(-t * decay) * (t > gaps[0]) * .05
    for i, gap in enumerate(gaps):
        wall[int(gap * RATE)] += .8 * np.exp(-gap * decay * .7) * (-1) ** i
    size = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(band(wall, 60, dark, 1), size))[:n]
    return y


def keep(sound, x, works, gain, bus="SFX", up=.002, down=.03, peak=.7, rms=None, **more):
    entry = made.setdefault(sound, {"files": [], "gain": gain, "bus": bus, **more})
    name = "%s_%d" % (sound.replace(".", "_"), len(entry["files"]) + 1)
    x = fade(level(x, peak, rms), up, down)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "4", str(OUT / (name + ".ogg"))], input=x.astype(np.float32).tobytes(), check=True)
    entry["files"].append("res://archive/feel/%s.ogg" % name)
    used.setdefault(sound, [])
    used[sound] += [w for w in works if w not in used[sound]]


def loop(x, seam):
    n = int(seam * RATE)
    ramp = np.sqrt(np.linspace(0, 1, n))
    y = x[n:].copy()
    y[-n:] = y[-n:] * ramp[::-1] + x[:n] * ramp
    return y


OUT.mkdir(parents=True, exist_ok=True)
old = ROOT / "src/archive/audio/sfx"
owl, red, r1, r2 = SRC / "owl", SRC / "red", SRC / "rub1", SRC / "rub2"
soles = [trim(load(SRC / "leather" / f)) for f in ("step_lth1.ogg", "step_lth2.ogg", "step_lth33.ogg", "step_lth4.ogg")]
heels = [trim(load(owl / ("step%d.wav" % i))) for i in (1, 2, 3, 4)]
stones = [trim(load(r2 / ("sfx100v2_stones_0%d.ogg" % i))) for i in (1, 2, 3)]
for i in range(6):
    grit = load(old / ("step_sand_%d.ogg" % (i + 1)))
    gravel = load(old / ("step_gravel_%d.ogg" % (i + 1)))
    sole, heel, stone = soles[i % 4], heels[(i + 1) % 4], stones[i % 3]
    toe = .055 + .012 * (i % 3)
    keep("step.dirt", mix((band(grit, 90, 5200), .012, .8), (sole, 0, .5), (band(heel, 0, 700), 0, .55), (band(grit, 700, 4000), toe, .25)),
         ["sand", "leather", "owl"], -19, reach=28, down=.06)
    keep("step.ballast", mix((gravel, .004, .85), (band(stone, 900, 9000), .02, .42), (band(heel, 0, 500), 0, .4),
         (pitch(band(stone, 700, 7000), .86), toe + .03, .28)), ["steps", "rub2", "owl"], -17, reach=34, down=.08)
    keep("step.brick", mix((band(load(owl / ("hard-footstep%d.wav" % (i % 4 + 1)), .06, .3), 80, 9000), 0, .7), (sole, .004, .4),
         (band(grit, 1500, 8000), .02, .16)), ["owl", "leather", "sand"], -19, reach=30, down=.08)
    keep("step.plank", mix((band(load(old / ("step_wood_%d.ogg" % (i % 5 + 1))), 55, 900), 0, .8), (heel, 0, .6), (sole, .01, .35)),
         ["steps", "owl", "leather"], -18, reach=32, down=.08)
rub = load(owl / "320137__owlstorm__blanket-movement-1.wav")
for at in (.3, 1.4, 2.7, 4.3, 6.4, 8.3):
    keep("gear.cloth", band(rub[int(at * RATE):int((at + .34) * RATE)], 250, 7000), ["owl"], -27, up=.09, down=.18, reach=10)
for i in (2, 4, 5, 6):
    keep("gear.rattle", band(pitch(trim(load(r1 / ("keys_0%d.ogg" % i))), .72)[:int(.3 * RATE)], 300, 6000), ["rub1"], -32, up=.01, down=.15, reach=10)
for i in range(3):
    keep("body.land", mix((band(heels[i], 0, 900), 0, .9), (soles[i], .004, .5), (band(rub[int((1 + i) * RATE):int((1.35 + i) * RATE)], 200, 5000), .02, .2)),
         ["owl", "leather"], -12, reach=24, down=.1)
puffs = load(owl / "breath-male.wav")
for at in (.12, .92, 1.88, 2.66, 3.52, 4.38):
    keep("breath.hard", band(puffs[int(at * RATE):int((at + .62) * RATE)], 140, 8000), ["owl"], -21, up=.04, down=.16, reach=8)
for at in (7.75, 8.9, 10.0, 11.4):
    keep("breath.slow", band(puffs[int(at * RATE):int((at + .8) * RATE)], 140, 6500), ["owl"], -27, up=.06, down=.25, reach=8)

# Gun tails. The report itself is a separate recording; this is only what the place gives back.
shots = [("a.wav", .2, .55), ("b.wav", .55, .4), ("c.wav", .1, .6), ("d.wav", .2, 1.4), ("d.wav", 2.25, 1.2)]
for f, at, length in shots:
    x = trim(load(SRC / "gun" / f, at, length), .01)
    body = x.copy()
    body[:int(.02 * RATE)] *= .35
    k = 1 + dice.uniform(-.12, .12)
    keep("tail.yard", room(band(body, 50, 5200, 2), [.075 * k, .13 * k, .21 * k, .34 * k, .52 * k], 3.4, 2300, 2.4), ["gun"], -9, up=.02, down=.8, reach=160)
    keep("tail.shed", room(band(body, 70, 7000, 2), [.016 * k, .027 * k, .041 * k, .058 * k, .083 * k], 4.6, 4200, 1.5), ["gun"], -5, up=.004, down=.5, reach=120)
    keep("shot.far", room(band(body, 40, 900, 2), [.001, .09 * k, .24 * k, .47 * k], 3.2, 700, 2.6), ["gun"], -7, up=.003, down=.9, reach=420)
for f, at in (("a.wav", .2), ("a.wav", .9), ("b.wav", .56), ("c.wav", .1), ("d.wav", 2.26)):
    keep("shot.snap", band(trim(load(SRC / "gun" / f, at, .2), .05), 700, 16000, 2)[:int(.13 * RATE)], ["gun"], -7, up=.0003, down=.09, peak=.8)
whizz = trim(load(red / "weapons/whizz.ogg"))
snap = [load(SRC / "gun" / f, at, .05) for f, at in (("a.wav", .2), ("b.wav", .56), ("c.wav", .1), ("d.wav", 2.26))]
for i, by in enumerate((.82, .95, 1.1, 1.26)):
    keep("near.crack", mix((band(trim(snap[i], .2), 1800, 15000), 0, .9), (band(pitch(whizz, by), 900, 9000), .006, .42)), ["gun", "red"], -8, down=.06, reach=40)
for i, (a, b) in enumerate(((1.7, .75), (1.3, .62), (2.0, 1.0), (1.5, .55))):
    ring = trim(load(r1 / ("metal_hit_0%d.ogg" % (2, 4, 5, 3)[i])))
    keep("impact.ricochet", mix((ring, 0, .55), (glide(band(whizz, 500, 8000), a, b), .012, .6), (glide(band(ring, 1500, 9000), a * .9, b), .02, .4)),
         ["rub1", "red"], -11, down=.12, reach=70)
for i in range(1, 6):
    keep("impact.brick", mix((load(old / ("impact_dirt_%d.ogg" % i)), 0, .7), (band(heels[i % 4], 100, 3000), 0, .5), (band(stones[i % 3], 1500, 9000), .05, .3)),
         ["rub2", "owl"], -8, down=.08)
for i in range(1, 5):
    keep("impact.sheet", mix((trim(load(r1 / ("metal_sheet_0%d.ogg" % (1, 2, 3, 6)[i - 1]))), 0, .8), (band(snap[i - 1], 900, 9000), 0, .4)), ["rub1", "gun"], -8, down=.12, reach=80)
for i in range(1, 7):
    keep("case.hard", mix((trim(load(red / ("sfx/shell%s.ogg" % ("" if i == 1 else i)))), 0, .8),
         (pitch(trim(load(red / ("sfx/shell%s.ogg" % (i % 6 + 1 if i % 6 else ""))) if i % 6 else trim(load(red / "sfx/shell.ogg"))), 1.06), .07 + .02 * (i % 3), .35)), ["red"], -20, down=.03, reach=16)
    if i < 5:
        keep("case.soft", band(trim(load(red / ("sfx/shell%s.ogg" % ("" if i == 1 else i)))), 200, 2600, 2), ["red", "owl"], -29, down=.03, reach=10)
drop = next((SRC / "foley").glob("**/*Bullet_Shell*"))
keep("case.hard", load(drop, .22, .9), ["foley"], -20, down=.2, reach=16)

# Loose things in the yard.
for i, name in enumerate(("sfx100v2_metal_hit_02", "sfx100v2_metal_06", "sfx100v2_metal_03", "sfx100v2_metal_04")):
    keep("prop.can", pitch(trim(load(r2 / (name + ".ogg"))), 1.12 - .05 * i), ["rub2"], -13, reach=45)
for i in (3, 5, 7, 1):
    keep("prop.bucket", trim(load(owl / ("clamour%d.wav" % i))), ["owl"], -10, reach=55, down=.08)
for i in (2, 4, 7, 9):
    keep("prop.plank", trim(load(r1 / ("wood_hit_0%d.ogg" % i))), ["rub1"], -12, reach=45)
for i in range(3):
    keep("prop.tyre", mix((band(heels[i], 0, 420), 0, .9), (band(soles[i], 0, 1200), .01, .35)), ["owl", "leather"], -12, reach=30, down=.1)

# The place itself.
for i, by in ((1, .34), (2, .4), (3, .36), (6, .3)):
    x = trim(load(r1 / ("metal_sheet_0%d.ogg" % i)))
    keep("tin.creak", band(glide(x, by, by * 1.35), 70, 2600), ["rub1"], -17, up=.12, down=.4, reach=45, bus="Ambience")
for i, at in enumerate((.25, 1.6, 3.5)):
    keep("tin.creak", band(pitch(load(owl / "scrape3.wav", at, .55), .42), 90, 2400), ["owl"], -19, up=.12, down=.35, reach=45, bus="Ambience")
for i in (1, 2):
    keep("wood.creak", band(pitch(trim(load(r1 / ("wood_squeak_0%d.ogg" % i))), .5), 90, 3500), ["rub1"], -19, up=.05, down=.2, reach=35, bus="Ambience")
caw = trim(load(SRC / "crow/c.ogg"))
for by, calls in ((.94, 2), (1.0, 3), (.88, 1)):
    keep("far.crow", mix(*[(pitch(band(caw, 400, 3200), by * (1 + .02 * n)), n * .85, 1 - .15 * n) for n in range(calls)]), ["crow"], -17, up=.01, down=.1, reach=260, bus="Ambience")
for at, length in ((2.75, .5), (4.5, .45), (6.2, .9)):
    keep("far.dog", band(load(SRC / "dog/a.wav", at, length), 250, 2200), ["dog"], -18, up=.01, down=.12, reach=260, bus="Ambience")
air = band(load(SRC / "wind/a.ogg", 20, 44), 35, 5200, 1)
keep("wind.yard", loop(air, 4), ["wind"], -9, bus="Ambience", up=0.00005, down=0.00005, peak=.6, loop=True)
inside = load(red / "ambience/hollowwind.ogg")
keep("wind.shed", loop(band(inside, 45, 1500, 1), 3), ["red"], -15, bus="Ambience", up=0.00005, down=0.00005, peak=.6, loop=True)

path = ROOT / "content/audio/library.json"
book = json.loads(path.read_text(encoding="utf-8"))
line = lambda w: "%s by %s (%s)" % WORKS[w][:3]
for sound, entry in made.items():
    entry["credit"] = "; ".join(line(w) for w in used[sound])
    book["sounds"][sound] = entry
path.write_text(json.dumps(book, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
marks = ("<!-- feel -->", "<!-- /feel -->")
rows = ["| %s | %s | %s | %s | %s |" % (*WORKS[w], ", ".join(s for s in used if w in used[s])) for w in sorted(WORKS, key=lambda w: WORKS[w][0].lower())]
table = "\n".join([marks[0], "", "## Body, gun tails, casings, loose things and the place", "",
    "Cut, layered and filtered by `tools/asset-pipeline/build_feel_audio.py`.", "", "| Work | Author | Licence | Source | Used for |", "|---|---|---|---|---|", *rows, marks[1], ""])
notes = ROOT / "content/audio/CREDITS-AUDIO.md"
text = re.sub(re.escape(marks[0]) + ".*?" + re.escape(marks[1]) + "\n?", "", notes.read_text(encoding="utf-8"), flags=re.S).rstrip() + "\n\n"
notes.write_text(text + table, encoding="utf-8")
credits = ROOT / "content/credits/people_audio.json"
roll = json.loads(credits.read_text(encoding="utf-8"))
for w in WORKS.values():
    if not any(w[3] in row for row in roll["lines"]):
        roll["lines"].append("%s by %s, %s, %s. Changes: cut, layered, filtered and re-encoded." % w)
credits.write_text(json.dumps(roll, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
print(len(made), "sounds,", sum(len(e["files"]) for e in made.values()), "takes")
