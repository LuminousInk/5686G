"""Verify or rebuild CC0 landscape maps and the reduced Rock Face 01 glTF."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
from urllib.parse import urlparse
from urllib.request import Request, urlopen


HERE = Path(__file__).resolve().parent
MAPS = HERE.parents[2] / "src" / "afterstorm" / "landscape" / "maps"
LICENSE = MAPS / "LICENSE.txt"
DIGESTS = {
    name: expected
    for expected, name in re.findall(r"^([0-9a-f]{64})  (\S+)", LICENSE.read_text(), re.M)
}
SOURCES = json.loads((HERE / "manifest.json").read_text())
ORIGINAL_MESH = {"rock_face_01.bin", "rock_face_01.gltf"}


def verify(name, data):
    if hashlib.sha256(data).hexdigest() != DIGESTS[name]:
        raise ValueError(f"SHA-256 mismatch for {name}")


def check_library(folder):
    count = 0
    for name in DIGESTS.keys() - ORIGINAL_MESH:
        verify(name, (folder / name).read_bytes())
        count += 1
    print(f"Verified {count} CC0 files in {folder}")


def download(url):
    def validate(target):
        parts = urlparse(target)
        if parts.scheme != "https" or parts.hostname != "dl.polyhaven.org":
            raise ValueError(f"Unexpected source {target}")

    validate(url)
    request = Request(url, headers={"User-Agent": "LoneStar/1.0 CC0-materials"})
    with urlopen(request, timeout=45) as response:
        validate(response.geturl())
        return response.read()


def fetch_inputs(cache, offline):
    cache.mkdir(exist_ok=True, parents=True)
    for name, url in SOURCES.items():
        path = cache / name
        if not path.exists():
            if offline:
                raise FileNotFoundError(path)
            data = download(url)
            verify(name, data)
            path.write_bytes(data)
        else:
            verify(name, path.read_bytes())


def reduced_scan(cache):
    import numpy as np

    scene = json.loads((cache / "rock_face_01.gltf").read_text())
    raw = (cache / "rock_face_01.bin").read_bytes()

    def read(index, width):
        block = scene["bufferViews"][index]
        begin = block["byteOffset"]
        data = raw[begin:begin + block["byteLength"]]
        return np.frombuffer(data, "<f4").reshape(-1, width)

    faces = np.fromfile(cache / "reduced.bin", dtype="<u4")
    used, remap = np.unique(faces, return_inverse=True)

    # Seat the lowest edge on y = 0 and orient the cut toward +Z.
    rotation = np.array([[1, 0, 0], [0, .984, -.176], [0, .176, .984]])
    position = (read(0, 3) @ rotation.T)[used]
    position -= [np.median(position[:, 0]), position[:, 1].min(), np.median(position[:, 2])]
    normal = (read(1, 3) @ rotation.T)[used]
    uv = read(2, 2)[used]
    arrays = [position.astype("<f4"), normal.astype("<f4"), uv, remap.astype("<u2")]
    data = bytearray()
    for i, array in enumerate(arrays):
        scene["bufferViews"][i].update(byteOffset=len(data), byteLength=array.nbytes)
        scene["accessors"][i]["count"] = len(array)
        if i == 0:
            scene["accessors"][i].update(min=array.min(0).tolist(), max=array.max(0).tolist())
        data += array.tobytes()
        data += bytes(-len(data) % 4)

    # The live material binds the original maps and responds to the weather.
    scene["buffers"] = [{"byteLength": len(data)}]
    for key in ["images", "samplers", "materials", "textures", "extensionsUsed"]:
        scene.pop(key, None)
    scene["meshes"][0]["primitives"][0].pop("material", None)
    scene["asset"] = {
        "version": "2.0",
        "generator": "meshoptimizer 0.24, reduced Rock Face 01, Dario Barresi (CC0 1.0)",
    }
    meta = json.dumps(scene, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    header = struct.pack("<4sIII4s", b"glTF", 2, 28 + len(meta) + len(data), len(meta), b"JSON")
    chunk = struct.pack("<I4s", len(data), b"BIN\x00")
    return header + meta + chunk + data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="Rebuild into a new directory")
    parser.add_argument("--cache", type=Path, help="External source cache with meshoptimizer installed")
    parser.add_argument("--offline", action="store_true", help="Use downloaded files from cache")
    args = parser.parse_args()
    if set(SOURCES) != DIGESTS.keys() - {"ledge.glb"}:
        raise ValueError("Material sources and license do not match")
    if any(Path(name).name != name for name in DIGESTS):
        raise ValueError("Expected plain filenames in the license")
    if args.output is None:
        check_library(MAPS)
        return
    if not args.cache:
        parser.error("A rebuild requires an external --cache directory")
    if args.output.exists():
        parser.error("Choose a new --output directory to protect existing files")
    fetch_inputs(args.cache, args.offline)
    subprocess.run(["node", HERE / "decimate.mjs", args.cache], check=True)
    binary = reduced_scan(args.cache)
    verify("ledge.glb", binary)
    args.output.mkdir(parents=True)
    for name in SOURCES.keys() - ORIGINAL_MESH:
        shutil.copyfile(args.cache / name, args.output / name)
    (args.output / "ledge.glb").write_bytes(binary)
    shutil.copyfile(LICENSE, args.output / LICENSE.name)
    check_library(args.output)


if __name__ == "__main__":
    main()
