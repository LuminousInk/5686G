#!/usr/bin/env python3
"""Optional Handcraft MIT source intake, original cosmetic hand animation only."""
import hashlib
import json
from pathlib import Path
import struct
import urllib.request

PIN = "af2c578e6489afe88bf5dcc092a5da5cac11be68"
ROOT = f"https://raw.githubusercontent.com/kevintngo/handcraft/{PIN}"
SHA = "def547a76b6e7d81ea7b1f3398cc8ddcebcc2723f71b480d3b2833252cd6893a"
SOURCE_SIZE = 8745672
CLIPS = {"Rest_r", "Rest_r_wrist", "Resolve_r", "Resolve_r_wrist", "Handle_r", "Handle_r_wrist"}
ROOT_DIR = Path(__file__).resolve().parents[2]
OUTPUT = ROOT_DIR / "src/archive/viewmodel"

def get(url, max_bytes):
    req = urllib.request.Request(url, headers={"User-Agent": "LoneStar-Optional-Visual-Intake/1.0"})
    with urllib.request.urlopen(req, timeout=45) as response:
        data = response.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise ValueError("Handcraft source exceeds pinned budget")
    return data

def main():
    data = get(f"{ROOT}/library/hands.glb", SOURCE_SIZE)
    if len(data) != SOURCE_SIZE or hashlib.sha256(data).hexdigest() != SHA:
        raise ValueError("Handcraft source digest mismatch")
    magic, version, length = struct.unpack("<4sII", data[:12])
    if (magic, version, length) != (b"glTF", 2, len(data)):
        raise ValueError("Unexpected Handcraft container")
    length, kind = struct.unpack("<II", data[12:20])
    doc = json.loads(data[20:20 + length])
    if len(doc["meshes"]) != 2 or len(doc["skins"]) != 2:
        raise ValueError("Handcraft anatomy scene differs from pin")
    doc["animations"] = [a for a in doc["animations"] if a["name"] in CLIPS]
    if {a["name"] for a in doc["animations"]} != CLIPS:
        raise ValueError("Missing source hand motions")
    blob = json.dumps(doc, separators=(",", ":")).encode()
    blob += b" " * ((-len(blob)) % 4)
    tail = data[20 + length:]
    out = struct.pack("<4sII", b"glTF", 2, 20 + len(blob) + len(tail))
    out += struct.pack("<II", len(blob), kind) + blob + tail
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "handcraft_preview.glb").write_bytes(out)
    for title in ("LICENSE", "NOTICE"):
        (OUTPUT / f"Handcraft-{title}.txt").write_bytes(get(f"{ROOT}/{title}", 8192))
    print("Handcraft optional visual ready:", len(out), hashlib.sha256(out).hexdigest())

if __name__ == "__main__":
    main()
