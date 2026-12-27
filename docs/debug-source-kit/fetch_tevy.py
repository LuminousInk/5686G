"""Optional, exact CC0 Tevy asset conversion; existing meshes only. Requires KTX 4.4.2 and pinned Node deps."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import sys
import subprocess
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parent
TOOLS = ROOT / "tevy"

def sha(data):
    return hashlib.sha256(data).hexdigest()

def verify_glb(path, expected_bytes, expected_sha):
    b = path.read_bytes()
    if len(b) != expected_bytes or sha(b) != expected_sha or b[:4] != b"glTF":
        raise ValueError(f"GLB hash/format mismatch: {path.name}")
    return b

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ktx", required=True, type=Path, help="Path to official Khronos KTX 4.4.2 executable")
    args = parser.parse_args()
    ktx = args.ktx.resolve(strict=True)
    version = subprocess.check_output([str(ktx), "--version"], text=True)
    if "4.4.2" not in version:
        raise ValueError("Use pinned KTX Software 4.4.2")
    env = {**os.environ, "KTX_BIN": str(ktx)}
    rows = json.loads((TOOLS/"sources.json").read_text())
    manifest_path = ROOT/"manifest.json"
    manifest = json.loads(manifest_path.read_text())
    added = []
    for row in rows:
        ident = row["id"]
        if not re.fullmatch(r"tevy-[a-z0-9-]+", ident) or row["license"] != "CC0-1.0":
            raise ValueError("Unexpected source")
        url = urllib.parse.urlsplit(row["source_file"])
        if url.scheme != "https" or url.netloc != "tevy.dev" or not re.fullmatch(r"/models/[a-z0-9-]+/v[0-9]+/lod0\.glb",url.path) or row["bytes"] > 20_000_000:
            raise ValueError("Unexpected source URL or length")
        cache = ROOT/".source-cache"/"tevy"/ident
        cache.mkdir(parents=True, exist_ok=True)
        src = cache/"source.glb"
        if not src.exists():
            with urllib.request.urlopen(row["source_file"], timeout=45) as response:
                data = response.read(row["bytes"]+1)
            if len(data) != row["bytes"] or sha(data) != row["sha256"]:
                raise ValueError(f"Source hash mismatch: {ident}")
            src.write_bytes(data)
        data = verify_glb(src, row["bytes"], row["sha256"])
        n, kind = struct.unpack_from("<I4s",data,12)
        gltf = json.loads(data[20:20+n])
        if kind != b"JSON" or any("uri" in x for x in gltf.get("buffers",[]) + gltf.get("images",[])):
            raise ValueError("Source is not self-contained")
        (cache/"source-record.json").write_text(json.dumps(row))
        subprocess.run([sys.executable,str(TOOLS/"decode_ktx.py"),str(cache)],env=env,check=True,timeout=150)
        native = cache/"native.glb"
        subprocess.run(["node",str(TOOLS/"decode_meshopt_batch.mjs"),str(cache/"ktx-decoded.glb"),str(native),row["name"],str(row["decoded_triangles"]),str(cache/"meshopt-format-receipt.json")],cwd=TOOLS,check=True,timeout=60)
        verify_glb(native,row["derived_bytes"],row["derived_sha256"])
        target = ROOT / "assets" / ident / "model.glb"
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(native, target)
        added.append(row["manifest_row"])
        print("VERIFIED", ident)
    ids = {x["id"] for x in added}
    manifest["assets"] = [x for x in manifest["assets"] if x["id"] not in ids] + added
    manifest_path.write_text(json.dumps(manifest,indent=2)+"\n")
    print("Verified source and converted hashes:", len(added))

if __name__ == "__main__":
    main()
