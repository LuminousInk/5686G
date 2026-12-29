"""Rebuild approved source GLBs from CC0 publisher packages, outside the checkout."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request

from checksums import checksums, provider

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "asset-pipeline"))
import prepare_world_tagged_asset as gltf


def read(url, host):
    def validate(value):
        parsed = urllib.parse.urlsplit(value)
        if parsed.scheme != "https" or parsed.hostname != host:
            raise ValueError("Unexpected source host")

    validate(url)
    req = urllib.request.Request(url, headers={"User-Agent": gltf.UA})
    with urllib.request.urlopen(req, timeout=60) as reply:
        validate(reply.geturl())
        data = reply.read(gltf.MAX_TOTAL + 1)
    if len(data) > gltf.MAX_TOTAL:
        raise ValueError("File exceeds source limit")
    return data


def polyhaven(name):
    # Use only the provider's 1K glTF files. Preserve the original JPEG maps.
    api = "https://api.polyhaven.com/files/" + name
    doc = json.loads(read(api, "api.polyhaven.com"))["gltf"]["1k"]["gltf"]
    files = {}
    if sum(item["size"] for item in doc["include"].values()) > gltf.MAX_TOTAL:
        raise ValueError("Large package " + name)
    for rel, item in doc["include"].items():
        key = str(gltf.safe_relative(rel))
        data = read(item["url"], "dl.polyhaven.org")
        if len(data) != item["size"] or hashlib.md5(data).hexdigest() != item["md5"]:
            raise ValueError("Publisher digest mismatch " + key)
        files[key] = data
    return gltf.pack(json.loads(read(doc["url"], "dl.polyhaven.org")), files)


def prepare(out):
    if out == HERE.parents[1] or HERE.parents[1] in out.parents:
        raise ValueError("Use an external cache")
    inputs = out / "inputs"
    inputs.mkdir(exist_ok=True, parents=True)
    records = checksums("inputs")

    def fetch(name):
        target = inputs / (name + ".glb")
        source, asset = provider(name).split(":")
        if target.exists():
            raw = target.read_bytes()
        elif source == "polyhaven":
            raw = polyhaven(asset)
        elif source == "tevy" and asset.endswith("-v1"):
            raw = read("https://tevy.dev/models/" + asset[:-3] + "/v1/lod0.glb", "tevy.dev")
        else:
            raise ValueError("Unrecognized ID " + asset)
        if gltf.digest(raw) != records[name]:
            raise ValueError("Source drift " + name)
        if not target.exists():
            target.write_bytes(raw)
        print("Verified source", name, flush=True)

    with ThreadPoolExecutor(3) as workers:
        list(workers.map(fetch, records))
    deps = out / "converter"
    deps.mkdir(exist_ok=True)
    for name in ("SHA256SUMS", "convert.mjs", "package.json", "package-lock.json"):
        shutil.copyfile(HERE / name, deps / name)
    subprocess.run(["npm", "ci", "--no-audit", "--no-fund"], cwd=deps, check=True)
    basis = deps / "node_modules/@loaders.gl/textures/src/libs"
    shutil.copyfile(basis / "basis_transcoder.js", deps / "basis.cjs")
    shutil.copyfile(basis / "basis_transcoder.wasm", deps / "basis_transcoder.wasm")
    subprocess.run(["node", "convert.mjs", str(out)], cwd=deps, check=True)


if __name__ == "__main__":
    prepare(Path(sys.argv[1]).resolve())
