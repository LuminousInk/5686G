"""Pack a single completed playtest.sh run privately. Run with the printed folder.

    python tools/first_watch/capture_bundle.py /tmp/first-watch.XXXXXXXX

Only the driver trace, revision, verified frames and offline index are included.
The game save, config, engine log and other local files stay on the machine.
"""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
DRIVER = ("observe.gd", "first_fifteen.gd", "playtest.sh")
LINE = re.compile(
    r"wall= *([\d.]+) live= *([\d.]+) moving= *([\d.]+) story_ui= *([\d.]+) m= *([\d.]+)  (.+)"
)
SNAP = re.compile(r"saved (\d{2}_([a-z_0-9]+)\.png) sha256=([a-f0-9]{64}) live_ticks=(\d+) moving_ticks=(\d+)")
REQUIRED = (
    "new_game", "treatment", "cot", "first_steps", "mara", "power_on", "register",
    "identity", "class", "convoy", "deputy", "review", "briefing", "prompt_breaker",
    "randy_ready", "prompt_tires", "prompt_barrel", "truck_ready", "lead", "tomorrow",
    "fire_sleep", "rest_dawn", "day_two", "track_destination", "highway_map",
    *(f"road_{t:03}" for t in range(60, 901, 120)), "minute_15",
)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(run, name):
    path = run / name
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Missing or linked file {name}")
    return path.read_bytes()


def source_revision(data):
    lines = data.decode().splitlines()
    if len(lines) != 4 or not re.fullmatch("[0-9a-f]{40}", lines[0]):
        raise ValueError("Missing revision or changes to the recorded source checkout")
    for name, recorded in zip(DRIVER, lines[1:]):
        path = f"tools/first_watch/{name}"
        code = subprocess.check_output(["git", "show", f"{lines[0]}:{path}"], cwd=ROOT)
        if recorded != f"{digest(code)}  {path}":
            raise ValueError(f"Driver digest mismatch for {path}")
    return lines[0]


def check(run):
    files = {name: read(run, name) for name in ("revision", "trace.txt")}
    receipt = "".join(f"{digest(data)}  {name}\n" for name, data in files.items())
    if read(run, "complete") != receipt.encode():
        raise ValueError("Incomplete capture or changed trace")
    commit = source_revision(files["revision"])
    trace = files["trace.txt"].decode().splitlines()
    engine = read(run, "engine.log").decode()
    if re.search("SCRIPT ERROR|ERROR:|Parse Error| HELD ", engine):
        raise ValueError("Failed run")
    if not trace or trace != [line for line in engine.splitlines() if line.startswith("wall=")]:
        raise ValueError("Trace and engine log disagree")
    rate = re.search(r"entry=res://beta/start.tscn engine=4\.6\.3-.* hz=([1-9]\d*)$", trace[0])
    if not rate or "display=headless" in trace[0]:
        raise ValueError("Expected a rendered First Watch run")
    hz = int(rate[1])
    last = (0.,) * 5
    names, hashes, cards = [], set(), []
    for line in trace:
        row = LINE.fullmatch(line)
        if not row:
            raise ValueError("Unreadable timing record")
        times = tuple(map(float, row.groups()[:5]))
        wall, live, moving, story, metres = times
        if moving > live or any(a < b for a, b in zip(times, last)):
            raise ValueError("Invalid or restarted timer")
        last = times
        if not row[6].startswith("saved "):
            continue
        snap = SNAP.match(row[6])
        if not snap or abs(int(snap[4])/hz - live) > .01 or abs(int(snap[5])/hz - moving) > .01:
            raise ValueError("Unverified frame or tick mismatch")
        name, label, expected = snap.group(1, 2, 3)
        data = read(run, name)
        if not name.startswith(f"{len(names)+1:02}_") or expected in hashes or digest(data) != expected:
            raise ValueError(f"Stale, repeated or out-of-order image {name}")
        files[name] = data
        names.append(label)
        hashes.add(expected)
        title = label.replace("_", " ").capitalize()
        cards.append(f'<figure><a href="{name}"><img src="{name}" loading="lazy" alt="{title}"></a>'
                     f'<figcaption>{len(names):02} · {title} <small>{moving:.2f} s moving · '
                     f'{wall:.2f} s elapsed</small></figcaption></figure>')
    done = re.search(r" WATCH_15_COMPLETE live_ticks=(\d+) moving_ticks=(\d+) stills=(\d+)", trace[-1])
    if (not done or int(done[3]) != len(names) or min(wall, moving, int(done[2])/hz) < 900
            or abs(int(done[1])/hz-live) > .01 or abs(int(done[2])/hz-moving) > .01):
        raise ValueError("No complete 15-minute movement record")
    if tuple(name for name in names if name in REQUIRED) != REQUIRED:
        raise ValueError("Missing or out-of-order campaign chapter")
    if any(f"  {job} verified " not in engine for job in ("breaker", "randy", "tires", "barrel", "truck")):
        raise ValueError("Missing salvage or repair receipt")
    mode = "Sparse chapter rendering" if "sparse=true" in trace[0] else "Continuous rendering"
    files["index.html"] = f"""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>First Watch · New Game</title>
<style>
body{{margin:4%;background:#101918;color:#f1e7c9;font:17px/1.5 system-ui}}
p{{max-width:78ch}} a,small{{color:#96d6bb}} h1{{font-size:clamp(2rem,5vw,4rem);margin:.2em 0}}
main{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,450px),1fr));gap:2em 1.5em}}
figure{{margin:0}}img{{width:100%;height:auto;aspect-ratio:16/9;object-fit:contain}}small{{display:block}}
</style><body><small>LONE STAR &nbsp; / &nbsp; GODOT 4.6.3 &nbsp; / &nbsp; {commit[:12]}</small>
<h1>First Watch · New Game</h1>
<p><strong>{moving:.2f} s moving &nbsp; · &nbsp; {metres:,.1f} m horizontal travel</strong><br>
{live:.2f} s in the live world, {story:.2f} s in story and interfaces, {wall:.2f} s elapsed.</p>
<p>One fresh session with automated keyboard and mouse input at {hz} physics ticks per second.
Movement requires both a held direction and horizontal displacement. Elapsed time includes loading
and rendering after driver initialization. The road labels mark cumulative live seconds.</p>
<p>{mode} with dummy audio. Select any still to see the original.
The <a href="trace.txt">timing trace</a> includes the renderer, choices and resource balances.
See the <a href="revision">source revision</a> and <a href="SHA256SUMS">checksums</a>.</p>
<main>{''.join(cards)}</main></body></html>""".encode()
    files["SHA256SUMS"] = "".join(f"{digest(data)}  {name}\n" for name, data in files.items()).encode()
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    run = parser.parse_args().run.resolve()
    if run.is_relative_to(ROOT):
        parser.error("Keep capture data outside the checkout")
    os.umask(0o077)
    try:
        files = check(run)
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
    dest = run / "First-Watch.zip"
    with zipfile.ZipFile(dest, "x") as archive:
        for name, data in files.items():
            archive.writestr(name, data)
    with zipfile.ZipFile(dest) as archive:
        if archive.testzip():
            raise ValueError("Archive CRC failure")
    print(dest, digest(dest.read_bytes()))


if __name__ == "__main__":
    main()
