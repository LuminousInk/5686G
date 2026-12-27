"""Add the user's exact locally downloaded licensed free model; no web login or credential automation."""
import argparse
import json
import hashlib
import pathlib
import shutil
import struct

ROOT = pathlib.Path(__file__).resolve().parent

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=pathlib.Path, help="Official free Sketchfab GLB downloaded by authorized account")
    args = parser.parse_args()
    receipt = json.loads((ROOT/"sketchfab-oil-tank-receipt.json").read_text())
    f = args.glb.resolve(strict=True)
    if f.stat().st_size != receipt["glb_bytes"]:
        raise ValueError("Unrecognized source byte length; do not replace the verified exact model")
    raw = f.read_bytes()
    if hashlib.sha256(raw).hexdigest() != receipt["glb_sha256"] or raw[:4] != b"glTF":
        raise ValueError("Exact authorized source hash mismatch")
    n, kind = struct.unpack_from("<I4s",raw,12)
    meta = json.loads(raw[20:20+n])
    if kind != b"JSON" or meta.get("asset",{}).get("extras",{}).get("source") != receipt["source_url"]:
        raise ValueError("Unexpected glTF source provenance")
    if any("uri" in item for item in meta.get("buffers",[]) + meta.get("images",[])):
        raise ValueError("Unexpected external dependencies")
    row = receipt["manifest_row"]
    manifest_path = ROOT/"manifest.json"
    manifest = json.loads(manifest_path.read_text())
    target = ROOT/"assets"/row["id"]/"model.glb"
    target.parent.mkdir(parents=True,exist_ok=True)
    if f != target.resolve():
        shutil.copyfile(f,target)
    manifest["assets"] = [x for x in manifest["assets"] if x["id"] != row["id"]] + [row]
    manifest["hold"] = [x for x in manifest["hold"] if "oil tank" not in str(x).lower()]
    manifest_path.write_text(json.dumps(manifest,indent=2)+"\n")
    print("Verified exact CC BY 4.0 source, original inch units -> display scale 0.0254; credit Mouad Hsaine.")

if __name__ == "__main__":
    main()
